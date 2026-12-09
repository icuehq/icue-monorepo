import 'package:icue_payments/src/models/payment_outcome.dart';
import 'package:injectable/injectable.dart';
import 'package:local_storage/local_storage.dart';

/// The last order per [orderKey] whose payment is not yet settled, kept on disk
/// so it survives the app being killed during payment.
@lazySingleton
class PendingOrderStore {
  const PendingOrderStore(this._storage);

  final StorageService _storage;

  // shortcut: kept messPendingOrder-v1 box name to avoid losing in-flight orders.
  static const _box = 'messPendingOrder-v1';

  // ponytail: an order the server never settles stops warning after a day.
  static const _lifetime = Duration(hours: 24);

  Future<void> save(String orderKey, String orderId) => _storage.put<String>(
    _box,
    orderKey,
    '${DateTime.now().millisecondsSinceEpoch}|$orderId',
  );

  Future<String?> read(String orderKey) async {
    final box = await _storage.openBox<String>(_box);
    final value = box.get(orderKey);
    if (value == null) return null;
    final split = value.indexOf('|');
    final savedAt = int.tryParse(value.substring(0, split < 0 ? 0 : split));
    if (savedAt == null ||
        DateTime.now().millisecondsSinceEpoch - savedAt >
            _lifetime.inMilliseconds) {
      await box.delete(orderKey);
      return null;
    }
    return value.substring(split + 1);
  }

  Future<void> clear(String orderKey) async {
    final box = await _storage.openBox<String>(_box);
    await box.delete(orderKey);
  }
}

/// Kept outside the class so test fakes of the store get it too.
extension SettledOrders on PendingOrderStore {
  /// Forgets [orderId] once [outcome] is settled, unless a newer order for
  /// [orderKey] has replaced it.
  Future<void> forgetIfSettled(
    String orderKey,
    String orderId,
    PaymentOutcome outcome,
  ) async {
    if (outcome.isSettled && await read(orderKey) == orderId) {
      await clear(orderKey);
    }
  }
}
