import 'package:inventory/src/models/inventory_stock.g.dart';

export 'inventory_stock.g.dart';

/// Stock models (Inv-2). Parse and display only; every rule lives in Cloud Functions.

/// Quantities have at most 3 decimals. Sums and differences go through this, since `0.3 - 0.1` is otherwise
/// `0.19999999999999998` and compares wrongly. Same as `roundQuantity` in `firebase/functions/src/inventory/stock.ts`.
double roundQuantity(num value) => (value * 1000).round() / 1000;

extension InventoryIssueRequestMembers on InventoryIssueRequest {
  bool get isPending => status == 'pending';
  bool get isIssuable => status == 'approved' || status == 'partially_issued';
}

extension RequestLineMembers on RequestLine {
  /// Approved but not yet issued.
  double get remaining => roundQuantity((approved ?? 0) - issued);
}

extension IssueLineMembers on IssueLine {
  double get outstanding => roundQuantity(quantity - returned);
}

extension InventoryUnavailableMembers on InventoryUnavailable {
  bool get isOpen => status != 'resolved';
}
