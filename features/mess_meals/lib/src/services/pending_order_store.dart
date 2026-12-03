import 'package:injectable/injectable.dart';
import 'package:local_storage/local_storage.dart';

/// The last order per student whose payment is not yet settled, kept on disk so
/// it survives the app being killed during payment.
@lazySingleton
class PendingOrderStore {
  const PendingOrderStore(this._storage);

  final StorageService _storage;

  static const _box = 'messPendingOrder-v1';

  // ponytail: an order the server never settles stops warning after a day.
  static const _lifetime = Duration(hours: 24);

  Future<void> save(int studentId, String orderId) => _storage.put<String>(
    _box,
    '$studentId',
    '${DateTime.now().millisecondsSinceEpoch}|$orderId',
  );

  Future<String?> read(int studentId) async {
    final box = await _storage.openBox<String>(_box);
    final value = box.get('$studentId');
    if (value == null) return null;
    final split = value.indexOf('|');
    final savedAt = int.tryParse(value.substring(0, split < 0 ? 0 : split));
    if (savedAt == null ||
        DateTime.now().millisecondsSinceEpoch - savedAt >
            _lifetime.inMilliseconds) {
      await box.delete('$studentId');
      return null;
    }
    return value.substring(split + 1);
  }

  Future<void> clear(int studentId) async {
    final box = await _storage.openBox<String>(_box);
    await box.delete('$studentId');
  }
}
