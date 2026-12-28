import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/src/services/stock_support.dart';

/// Receive Stock.
class ReceivingWrites with StockSupport {
  /// Receive Stock: adds each line to its store balance and the ledger (`receive` rows sharing one
  /// receipt reference; there is no receipt document or number).
  Future<Map<String, dynamic>> confirmReceipt(Map<String, Object?> data) async {
    final today = todayIST();
    final storeId = data['storeId']! as String;
    final lines = [
      for (final line in (data['lineItems']! as List))
        Map<String, dynamic>.from(line as Map),
    ];
    if (lines.isEmpty) failWith('Add at least one item.');
    final storeRef = await branchDoc('inventoryStores/$storeId');
    final movements = await branchCollection('inventoryMovements');
    final receiptId = movements.doc().id;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final ledger = <String, Object?>{
      'storeId': storeId,
      'transactionDate': dayTimestamp(today),
      'financialYear': currentFinancialYear,
      'createdBy': uid,
    };

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      // All reads first.
      final store = (await transaction.get(storeRef)).data();
      if (store == null) {
        failWith(
          'This store is no longer available. Refresh the page and try again.',
        );
      }
      if (store['status'] != 'active') {
        failWith(
          'This store is inactive. Activate it or choose another store.',
        );
      }

      final prepared = <_ReceiptLine>[];
      final balanceIds = <String>{};
      for (final line in lines) {
        final itemId = line['itemId']! as String;
        final variantId = line['variantId'] as String?;
        final item = await activeStockItem(transaction, itemId, variantId);
        final quantity = (line['quantityAccepted'] as num? ?? 0).toDouble();
        if (quantity <= 0) failWith('Enter a quantity for every item.');

        String? batchNumber;
        String? expiryDate;
        if (item['tracking'] == 'batch') {
          batchNumber = blankToNullText(line['batchNumber']);
          if (batchNumber == null) {
            failWith('Enter a batch number for ${item['name']}.');
          }
          expiryDate = blankToNullText(line['expiryDate']);
          if (expiryDate != null && expiryDate.compareTo(today) < 0) {
            failWith(
              'This batch has already expired, so it cannot be received.',
            );
          }
        }

        final balanceId = [
          storeId,
          itemId,
          variantId ?? '-',
          batchNumber == null ? '-' : Uri.encodeComponent(batchNumber),
        ].join('__');
        if (!balanceIds.add(balanceId)) {
          failWith(
            'The same item and batch is added more than once. Keep one line for each.',
          );
        }
        final balanceRef = await branchDoc('inventoryBalances/$balanceId');
        prepared.add(
          _ReceiptLine(
            itemId: itemId,
            variantId: variantId,
            batchNumber: batchNumber,
            expiryDate: expiryDate,
            accepted: quantity,
            rejected: 0,
            unitCost:
                (line['unitCost'] as num?)?.toDouble() ??
                (item['defaultPrice'] as num?)?.toDouble() ??
                0,
            condition: null,
            reorderLevel: (item['reorderLevel'] as num?)?.toDouble(),
            balanceId: balanceId,
            balanceRef: balanceRef,
            balance: (await transaction.get(balanceRef)).data(),
          ),
        );
      }

      // Then writes.
      for (final (index, line) in prepared.indexed) {
        addStock(
          transaction,
          movements,
          reference: line.balanceRef,
          balance: line.balance,
          storeId: storeId,
          itemId: line.itemId,
          variantId: line.variantId,
          batchNumber: line.batchNumber,
          expiryDate: line.expiryDate,
          quantity: line.accepted,
          unitCost: line.unitCost,
          reorderLevel: line.reorderLevel,
          type: 'receive',
          referenceType: 'receipt',
          referenceId: receiptId,
          sequence: index,
          ledger: ledger,
        );
      }
    });
    return {'id': storeId};
  }
}

class _ReceiptLine {
  _ReceiptLine({
    required this.itemId,
    required this.variantId,
    required this.batchNumber,
    required this.expiryDate,
    required this.accepted,
    required this.rejected,
    required this.unitCost,
    required this.condition,
    required this.reorderLevel,
    required this.balanceId,
    required this.balanceRef,
    required this.balance,
  });

  final String itemId;
  final String? variantId;
  final String? batchNumber;
  final String? expiryDate;
  final double accepted;
  final double rejected;
  final double unitCost;
  final String? condition;
  final double? reorderLevel;
  final String balanceId;
  final DocumentReference<Map<String, dynamic>> balanceRef;
  final Map<String, dynamic>? balance;
}
