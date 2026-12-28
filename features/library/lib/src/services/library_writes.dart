import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:injectable/injectable.dart';
import 'package:school_library/src/models/library_copies.dart';
import 'package:school_library/src/services/title_identity.dart';
import 'package:school_library/src/services/write_support.dart';

/// Starter borrowing rule for everyone in a library; add `libraryId`.
const defaultPolicy = <String, Object?>{
  'memberType': 'all',
  'name': 'Default policy',
  'maxBooks': 3,
  'loanDays': 14,
  'maxRenewals': 1,
  'fineType': 'per_day',
  'fineAmount': 1,
  'graceDays': 1,
  'maxFine': 100,
  'categoryIds': <String>[],
};

/// The barcode the system issues as its [number]th copy: `LB000123`.
String systemBarcode(int number) => 'LB${'$number'.padLeft(6, '0')}';

/// Library writes that need no Cloud Function: title create / edit / status, adding copies, copy edit / move,
/// manual member block and borrowing policy create / edit / status. `firestore.rules` checks the shape; each write stamps `lastWrite` and the audit
/// triggers in `firebase/functions/src/library/audit.ts` log it. No retry idempotency.
@lazySingleton
class LibraryWrites {
  /// Most copies [addCopies] creates at once: 200 copies, the record and the counter stay under
  /// Firestore's 500 writes per transaction.
  static const maxCopies = 200;
  static const _conditions = ['good', 'fair', 'poor'];

  /// Barcodes the system issues; scanned ones may not use this shape, so they never take a future number.
  static final _generatedBarcode = RegExp(r'^LB\d{6,}$', caseSensitive: false);
  static const _fineTypes = ['none', 'per_day', 'flat'];
  static const _policyMemberTypes = ['STUDENT', 'EMPLOYEE', 'all'];

  /// `uniqueKeys` document ID of a title key.
  /// Up to 200 copies (or a title with its key) in one transaction can take longer than the SDK's
  /// default 30 seconds on a slow network or the emulator.
  static const _transactionTimeout = Duration(minutes: 2);

  String _titleKeyId(String key) =>
      'libraryTitle_${Uri.encodeComponent(key.trim().toLowerCase())}';

  /// ID of the title that already has these bibliographic details, if any.
  Future<String?> findTitleId(Map<String, Object?> book) async {
    final authors = book['authors'] as List<Object?>?;
    if (authors == null || authors.isEmpty) return null;
    final document = await (await branchCollection('uniqueKeys'))
        .doc(_titleKeyId(titleIdentityKey(book)))
        .get();
    return (document.data()?['documentPath'] as String?)?.split('/').last;
  }

  /// Creates a title, or edits it when `data['id']` names an existing one. A caller-chosen new `id`
  /// creates it, so retrying after a later step failed edits it instead of hitting the duplicate check.
  /// Returns the title's ID.
  Future<String> saveBook(Map<String, Object?> data) async {
    final fields = {...data};
    final id = fields.remove('id') as String?;
    final title = '${fields['title'] ?? ''}'.trim();
    if (title.isEmpty || title.length > 200) {
      fieldFail('title', 'Enter a title of up to 200 characters.');
    }
    final authors = fields['authors'] as List?;
    if (authors == null || authors.isEmpty || authors.length > 10) {
      fieldFail('authors', 'Enter at least one author, and no more than 10.');
    }
    final key = titleIdentityKey(fields);
    final ddc = fields['ddc'] as String?;
    if (ddc != null && !isValidDdc(ddc)) {
      fieldFail(
        'ddc',
        'Check the Dewey Decimal number. It should look like 823 or 823.91.',
      );
    }
    final catalogue = await branchCollection('libraryCatalogue');
    final reference = catalogue.doc(id);
    final keys = await branchCollection('uniqueKeys');
    final classIds = {...(fields['classIds']! as List).cast<int>()}.toList()
      ..sort();
    final categoryReference = await schoolDocument(
      'libraryCategories',
      fields['categoryId']! as String,
    );
    final keyReference = keys.doc(_titleKeyId(key));
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      // All reads at once: one round trip instead of three.
      final [categorySnapshot, keySnapshot, ...current] = await Future.wait([
        transaction.get(categoryReference),
        transaction.get(keyReference),
        if (id != null) transaction.get(reference),
      ]);
      final before = current.firstOrNull?.data();
      final category = categorySnapshot.data();
      if (category == null) {
        fieldFail(
          'categoryId',
          'This category is no longer available. Choose another one.',
        );
      }
      if (category['status'] != 'active' &&
          before?['categoryId'] != fields['categoryId']) {
        fieldFail(
          'categoryId',
          'This category is inactive. Choose another one.',
        );
      }
      if (before == null || before['identityKey'] != key) {
        if (keySnapshot.exists) {
          fieldFail('title', 'This book is already in the catalogue.');
        }
        transaction.set(keyReference, {
          'keyType': 'libraryTitle',
          'value': key.trim().toLowerCase(),
          'documentPath': reference.path.split('/').skip(2).join('/'),
        });
        if (before != null) {
          transaction.delete(
            keys.doc(_titleKeyId(before['identityKey'] as String)),
          );
        }
      }
      final book = {
        ...fields,
        'classIds': classIds,
        'identityKey': key,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (before == null) {
        transaction.set(reference, {
          ...book,
          'coverPath': null,
          'status': 'active',
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': FirebaseAuth.instance.currentUser!.uid,
          'lastWrite': writeStamp('libraryCatalogue.create'),
        });
      } else {
        transaction.update(reference, {
          ...book,
          'lastWrite': writeStamp('libraryCatalogue.update'),
        });
      }
    }, timeout: _transactionTimeout);
    return reference.id;
  }

  Future<void> setBookActive(String id, {required bool active}) async {
    await (await schoolDocument('libraryCatalogue', id)).update({
      'status': active ? 'active' : 'inactive',
      'updatedAt': FieldValue.serverTimestamp(),
      'lastWrite': writeStamp('libraryCatalogue.status'),
    });
  }

  /// Records books entering a library and creates one copy per unit, keyed by its barcode, in one
  /// transaction. `data`: `catalogueId`, `libraryId`, `quantity`, optional `barcodes` (scanned, in copy
  /// order; omitted: `LB000123` codes from `counters/libraryCopy`, or `reservedBarcodes` taken
  /// beforehand with [reserveImportNumbers]), `shelf`, `condition`, `price`, optional `accessionNumbers` (per copy,
  /// empty: none; they only track the book and must be different on every copy),
  /// `date` (`yyyy-MM-dd`), `reference`, `remarks`, per-copy `details` overriding them, and `importId`
  /// when a bulk import writes them ([startImport]).
  /// Once a branch has plain-number accession numbers, copies given none continue from the highest one
  /// (`counters/libraryAccession`), which is also their barcode. A scanned barcode that is a plain
  /// number is the accession number of a copy given none ([accessionsFor]).
  /// The acquisition record's ID is [requestId], so a retry returns the copies it already made.
  /// Returns the barcodes.
  Future<List<String>> addCopies(
    Map<String, Object?> data,
    String requestId,
  ) async {
    final quantity = data['quantity']! as int;
    final scanned = (data['barcodes'] as List?)?.cast<String>();
    final reserved = (data['reservedBarcodes'] as List?)?.cast<String>();
    final accessions = accessionsFor(
      scanned,
      (data['accessionNumbers'] as List?)?.cast<String>(),
    );
    if (reserved != null && reserved.length != quantity) {
      writeFail('Enter a barcode for every copy.');
    }
    final details = (data['details'] as List?)?.cast<Map<String, Object?>>();
    if (quantity < 1 || quantity > maxCopies) {
      fieldFail('copies', 'Enter 1 to $maxCopies copies');
    }
    if (scanned != null) {
      if (scanned.length != quantity) {
        writeFail('Enter a barcode for every copy.');
      }
      if (scanned.map((code) => code.toLowerCase()).toSet().length !=
          quantity) {
        writeFail('Each copy needs a different barcode.');
      }
      for (final (index, code) in scanned.indexed) {
        if (code.isEmpty || code.length > 64 || code.contains('/')) {
          fieldFail(
            'barcode-$index',
            'Barcode "$code" cannot be used. Scan or type it again.',
          );
        }
        // shortcut: only checked here, not in firestore.rules; enforce there if LB codes ever collide.
        if (_generatedBarcode.hasMatch(code)) {
          fieldFail(
            'barcode-$index',
            'Barcodes starting with LB are created automatically. Use a different barcode.',
          );
        }
      }
    }
    if (details != null && details.length != quantity) {
      writeFail('Fill in the details for every copy.');
    }
    final accessionNumbers = [
      ...?accessions?.where((value) => value.isNotEmpty),
    ];
    if (accessions != null) {
      if (accessions.length != quantity) {
        writeFail('Enter an accession number for every copy.');
      }
      final tooLong = accessions.indexWhere((value) => value.length > 64);
      if (tooLong >= 0) {
        fieldFail(
          'accession-$tooLong',
          'This accession number is too long. Use up to 64 characters.',
        );
      }
      if (accessionNumbers.map((value) => value.toLowerCase()).toSet().length !=
          accessionNumbers.length) {
        writeFail('Each copy needs a different accession number.');
      }
      await _requireNewAccessionNumbers(accessionNumbers, accessions);
    }
    final condition = data['condition'] as String? ?? 'good';
    final price = (data['price'] as num?) ?? 0;
    for (final detail in [data, ...?details]) {
      final value = detail['condition'];
      if (value != null && !_conditions.contains(value)) {
        writeFail('Choose the condition of the book from the list.');
      }
      final cost = detail['price'] as num?;
      if (cost != null && (cost < 0 || cost > 10000000)) {
        writeFail('Enter a price between 0 and 1,00,00,000.');
      }
    }
    final libraryId = data['libraryId']! as String;
    final catalogueId = data['catalogueId']! as String;
    final importId = data['importId'] as String?;
    final book = await schoolDocument('libraryBooks', requestId);
    final counter = await schoolDocument('counters', 'libraryCopy');
    final accessionCounter = await schoolDocument(
      'counters',
      'libraryAccession',
    );
    final library = await schoolDocument('libraries', libraryId);
    final title = await schoolDocument('libraryCatalogue', catalogueId);
    final copies = await branchCollection('libraryCopies');
    final date = dayTimestamp(data['date'] as String? ?? todayIST());
    return FirebaseFirestore.instance.runTransaction((transaction) async {
      // All reads at once: one round trip instead of three.
      final [
        done,
        librarySnapshot,
        titleSnapshot,
        accessionSnapshot,
      ] = await Future.wait([
        transaction.get(book),
        transaction.get(library),
        transaction.get(title),
        transaction.get(accessionCounter),
      ]);
      if (done.exists) {
        return (done.data()!['barcodes']! as List).cast<String>();
      }
      for (final (snapshot, what) in [
        (librarySnapshot, 'Library'),
        (titleSnapshot, 'Title'),
      ]) {
        if (!snapshot.exists) {
          writeFail(
            '$what is no longer available. Refresh the page and try again.',
          );
        }
        if (snapshot.data()!['status'] != 'active') {
          writeFail('$what is inactive. Activate it or choose another one.');
        }
      }
      // A bulk import takes its numbers once up front ([reserveImportNumbers]), not per book.
      final last = (accessionSnapshot.data()?['last'] as num?)?.toInt();
      var issued = accessionNumbers;
      var highest = highestAccession(accessionNumbers);
      if (importId == null &&
          scanned == null &&
          accessionNumbers.isEmpty &&
          last != null) {
        issued = [
          for (var number = last + 1; number <= last + quantity; number++)
            '$number',
        ];
        highest = last + quantity;
      }
      final isContinued = issued != accessionNumbers;
      final List<String> barcodes;
      final numbered = reserved ?? (isContinued ? issued : null);
      if (numbered != null) {
        // A scanned barcode may already be this plain number; never write over that copy.
        final existing = await Future.wait([
          for (final code in numbered) transaction.get(copies.doc(code)),
        ]);
        for (final snapshot in existing) {
          if (snapshot.exists) {
            writeFail(
              'Number ${snapshot.id} is already a barcode. Enter the accession numbers yourself.',
            );
          }
        }
        barcodes = numbered;
      } else if (scanned != null) {
        barcodes = scanned;
        final existing = await Future.wait([
          for (final code in scanned) transaction.get(copies.doc(code)),
        ]);
        for (final snapshot in existing) {
          if (snapshot.exists) {
            fieldFail(
              'barcode-${scanned.indexOf(snapshot.id)}',
              'Barcode "${snapshot.id}" is already used by another copy.',
            );
          }
        }
      } else {
        final next =
            ((await transaction.get(counter)).data()?['next'] as num?)
                ?.toInt() ??
            0;
        barcodes = [
          for (var number = next + 1; number <= next + quantity; number++)
            systemBarcode(number),
        ];
        transaction.set(counter, {
          'next': next + quantity,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      if (importId == null && highest > (last ?? 0)) {
        transaction.set(accessionCounter, {
          'last': highest,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      final uid = FirebaseAuth.instance.currentUser!.uid;
      num totalPrice = 0;
      for (var index = 0; index < quantity; index++) {
        final detail = details?[index];
        final copyPrice = (detail?['price'] as num?) ?? price;
        totalPrice += copyPrice;
        final copyDate = detail?['date'] as String?;
        transaction.set(copies.doc(barcodes[index]), {
          'catalogueId': catalogueId,
          'libraryId': libraryId,
          'shelf': detail?['shelf'] ?? data['shelf'],
          'barcode': barcodes[index],
          if (isContinued)
            'accessionNumber': issued[index]
          else if (accessions != null && accessions[index].isNotEmpty)
            'accessionNumber': accessions[index],
          'bookId': book.id,
          'importId': ?importId,
          'acquiredDate': copyDate == null ? date : dayTimestamp(copyDate),
          'price': copyPrice,
          'condition': detail?['condition'] ?? condition,
          'status': 'available',
          'remarks': data['remarks'],
          'activeLoanId': null,
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': uid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      transaction.set(book, {
        'importId': ?importId,
        'catalogueId': catalogueId,
        'libraryId': libraryId,
        'quantity': quantity,
        'date': date,
        'price': price,
        'totalPrice': totalPrice,
        'reference': data['reference'],
        'remarks': data['remarks'],
        'barcodes': barcodes,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': uid,
        'lastWrite': writeStamp('libraryBook.create'),
      });
      return barcodes;
    }, timeout: _transactionTimeout);
  }

  /// Fails when a copy already has one of [values] as its accession number. Checked before the transaction
  /// (a transaction cannot query), so two clerks adding the same number at the same moment could both pass.
  Future<void> _requireNewAccessionNumbers(
    List<String> values,
    List<String> all,
  ) async {
    final copies = await branchCollection('libraryCopies');
    final used = await Future.wait([
      for (var start = 0; start < values.length; start += 30)
        copies
            .where(
              'accessionNumber',
              whereIn: values.skip(start).take(30).toList(),
            )
            .limit(1)
            .get(),
    ]);
    for (final snapshot in used) {
      if (snapshot.docs.firstOrNull case final document?) {
        final number = '${document.data()['accessionNumber']}';
        fieldFail(
          'accession-${all.indexOf(number)}',
          'Accession number "$number" is already used by another copy.',
        );
      }
    }
  }

  /// Takes the numbers for [count] copies of a bulk import at once, so its parallel transactions never
  /// contend on a counter: accession numbers after the branch's highest and the sheet's [highest], else
  /// system `LB` barcodes. Numbers of copies that then fail are skipped, never reused.
  Future<({List<String> codes, bool areAccessionNumbers})> reserveImportNumbers(
    int count, {
    required int highest,
  }) async {
    final accession = await schoolDocument('counters', 'libraryAccession');
    final barcode = await schoolDocument('counters', 'libraryCopy');
    return FirebaseFirestore.instance.runTransaction((transaction) async {
      final last =
          ((await transaction.get(accession)).data()?['last'] as num?)
              ?.toInt() ??
          0;
      final from = last > highest ? last : highest;
      if (from > 0) {
        if (from + count > last) {
          transaction.set(accession, {
            'last': from + count,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        return (
          codes: [
            for (var number = from + 1; number <= from + count; number++)
              '$number',
          ],
          areAccessionNumbers: true,
        );
      }
      if (count == 0) {
        return (codes: <String>[], areAccessionNumbers: false);
      }
      final next =
          ((await transaction.get(barcode)).data()?['next'] as num?)?.toInt() ??
          0;
      transaction.set(barcode, {
        'next': next + count,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return (
        codes: [
          for (var number = next + 1; number <= next + count; number++)
            systemBarcode(number),
        ],
        areAccessionNumbers: false,
      );
    });
  }

  /// The number last given to a copy: the accession number, else the system barcode, else null.
  Future<({String number, bool isAccession})?> lastCopyNumber() async {
    final accession = await (await schoolDocument(
      'counters',
      'libraryAccession',
    )).get();
    if (accession.data()?['last'] case final int last) {
      return (number: '$last', isAccession: true);
    }
    final barcode = await (await schoolDocument(
      'counters',
      'libraryCopy',
    )).get();
    if (barcode.data()?['next'] case final int next when next > 0) {
      return (number: systemBarcode(next), isAccession: false);
    }
    return null;
  }

  /// Starts a bulk import of [fileName] into [libraryId]; returns its ID. The titles, copies and
  /// acquisition records it writes carry it as `importId`, so their triggers skip them until
  /// `library.import.finish` counts them all at once.
  Future<String> startImport({
    required String fileName,
    required String libraryId,
  }) async {
    final reference = (await branchCollection(Collections.libraryImports))
        .doc();
    await reference.set({
      'fileName': fileName,
      'libraryId': libraryId,
      'status': LibraryImportStatus.running,
      'createdBy': FirebaseAuth.instance.currentUser!.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return reference.id;
  }

  /// Shelf, condition and remarks of copy `data['id']`.
  Future<void> updateCopy(Map<String, Object?> data) async {
    if (!_conditions.contains(data['condition'])) {
      writeFail('Choose the condition of the book from the list.');
    }
    await (await schoolDocument('libraryCopies', data['id']! as String)).update(
      {
        'shelf': data['shelf'],
        'condition': data['condition'],
        'remarks': data['remarks'],
        'updatedAt': FieldValue.serverTimestamp(),
        'lastWrite': writeStamp('libraryCopy.update'),
      },
    );
  }

  /// Hand-set block (or lift); never lifted by paying fines.
  Future<void> setMemberBlocked(
    String id, {
    required bool blocked,
    String? reason,
  }) async {
    if (blocked && (reason == null || reason.trim().isEmpty)) {
      writeFail('Enter why you are blocking this member.');
    }
    await (await schoolDocument('libraryMembers', id)).update({
      'blocked': blocked,
      'blockedBy': blocked ? 'manual' : null,
      'blockReason': blocked ? reason!.trim() : null,
      'updatedAt': FieldValue.serverTimestamp(),
      'lastWrite': writeStamp('libraryMember.block', reason),
    });
  }

  /// Refuses [categoryIds] (empty: the catch-all) when another active policy of the library and person
  /// type already covers them. ponytail: checked before the write, not atomic (client transactions
  /// cannot query); two librarians saving at the same instant could overlap.
  Future<void> _assertNoOverlap(
    String libraryId,
    String memberType,
    List<String> categoryIds,
    String? selfId,
  ) async {
    final others = await (await branchCollection('libraryBorrowingPolicies'))
        .where('libraryId', isEqualTo: libraryId)
        .where('memberType', isEqualTo: memberType)
        .where('status', isEqualTo: 'active')
        .get();
    for (final other in others.docs) {
      if (other.id == selfId) continue;
      final taken = (other['categoryIds'] as List).cast<String>();
      if (categoryIds.isEmpty && taken.isEmpty) {
        writeFail(
          'The rule "${other['name']}" already covers all other categories.',
        );
      }
      if (categoryIds.any(taken.contains)) {
        writeFail(
          'One of these categories is already in the rule "${other['name']}".',
        );
      }
    }
  }

  /// Creates a borrowing policy, or edits `data['id']`. Returns its ID.
  Future<String> savePolicy(Map<String, Object?> data) async {
    final id = data['id'] as String?;
    final libraryId = data['libraryId']! as String;
    final memberType = data['memberType']! as String;
    final fineType = data['fineType']! as String;
    final fineAmount = (data['fineAmount']! as num).toDouble();
    final maxFine = (data['maxFine'] as num?)?.toDouble();
    final categoryIds = {...(data['categoryIds']! as List).cast<String>()}
        .toList();
    final name = '${data['name'] ?? ''}'.trim();
    if (name.isEmpty || name.length > 200) {
      writeFail('Enter a name of up to 200 characters.');
    }
    if (!_policyMemberTypes.contains(memberType)) {
      writeFail('Choose student or teacher.');
    }
    if (!_fineTypes.contains(fineType)) {
      writeFail('Choose a fine type from the list.');
    }
    if (fineType != 'none' && fineAmount <= 0) {
      writeFail('Enter the fine amount.');
    }
    if (categoryIds.length > 50) {
      writeFail('You can choose up to 50 categories.');
    }
    final reference = (await branchCollection('libraryBorrowingPolicies'))
        .doc(id);
    final before = id == null ? null : (await reference.get()).data();
    if (id != null && before == null) {
      writeFail(
        'This borrowing rule is no longer available. Refresh the page and try again.',
        'not-found',
      );
    }
    if (before != null &&
        (before['libraryId'] != libraryId ||
            before['memberType'] != memberType)) {
      writeFail(
        'The library and member type cannot be changed. Create a new borrowing rule instead.',
      );
    }
    final library = (await (await schoolDocument(
      'libraries',
      libraryId,
    )).get()).data();
    if (library == null) {
      writeFail(
        'This library is no longer available. Refresh the page and try again.',
        'not-found',
      );
    }
    if (before == null && library['status'] != 'active') {
      writeFail(
        'This library is inactive. Activate it or choose another library.',
      );
    }
    for (final categoryId in categoryIds) {
      if (!(await (await schoolDocument(
        'libraryCategories',
        categoryId,
      )).get()).exists) {
        writeFail('This category is no longer available. Choose another one.');
      }
    }
    await _assertNoOverlap(libraryId, memberType, categoryIds, id);
    final policy = {
      'name': name,
      'libraryId': libraryId,
      'memberType': memberType,
      'maxBooks': data['maxBooks'],
      'loanDays': data['loanDays'],
      'maxRenewals': data['maxRenewals'],
      'fineType': fineType,
      'fineAmount': fineType == 'none' ? 0 : fineAmount,
      'graceDays': data['graceDays'],
      'maxFine': fineType == 'none' ? null : maxFine,
      'categoryIds': categoryIds,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (before == null) {
      await reference.set({
        ...policy,
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': FirebaseAuth.instance.currentUser!.uid,
        'lastWrite': writeStamp('libraryPolicy.create'),
      });
    } else {
      await reference.update({
        ...policy,
        'lastWrite': writeStamp('libraryPolicy.update'),
      });
    }
    return reference.id;
  }

  Future<void> setPolicyActive(String id, {required bool active}) async {
    final reference = await schoolDocument('libraryBorrowingPolicies', id);
    final policy = (await reference.get()).data();
    if (policy == null) {
      writeFail(
        'This borrowing rule is no longer available. Refresh the page and try again.',
        'not-found',
      );
    }
    if (active && policy['status'] != 'active') {
      await _assertNoOverlap(
        policy['libraryId'] as String,
        policy['memberType'] as String,
        (policy['categoryIds'] as List).cast<String>(),
        id,
      );
    }
    await reference.update({
      'status': active ? 'active' : 'inactive',
      'updatedAt': FieldValue.serverTimestamp(),
      'lastWrite': writeStamp('libraryPolicy.status'),
    });
  }
}
