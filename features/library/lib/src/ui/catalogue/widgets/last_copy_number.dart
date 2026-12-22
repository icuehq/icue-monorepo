import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_library/school_library.dart';

/// Where the branch's copy numbering stands. With [newCopies], says what numbers that many copies
/// will get; without, the last one given (nothing until there is one).
class LastCopyNumber extends StatefulWidget {
  const LastCopyNumber({this.newCopies, super.key});

  final int? newCopies;

  @override
  State<LastCopyNumber> createState() => _LastCopyNumberState();
}

class _LastCopyNumberState extends State<LastCopyNumber> {
  late final _last = context.read<LibraryProvider>().lastCopyNumber();

  String? _text(({String number, bool isAccession})? last) {
    final count = widget.newCopies;
    if (last != null && last.isAccession) {
      final number = int.parse(last.number);
      if (count == null) return 'Last accession number: $number';
      return count == 1
          ? 'This copy will be number ${number + 1}.'
          : 'These copies will be numbers ${number + 1} to ${number + count}.';
    }
    if (count != null) return 'Barcodes are given when you save.';
    return last == null ? null : 'Last barcode issued: ${last.number}';
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _last,
    builder: (context, snapshot) {
      final text = snapshot.connectionState == ConnectionState.done
          ? _text(snapshot.data)
          : null;
      if (text == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );
    },
  );
}
