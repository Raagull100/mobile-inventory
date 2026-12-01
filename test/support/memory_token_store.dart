import 'package:mobile_inventory/core/storage/token_store.dart';

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.token]);

  String? token;
  bool failClear = false;
  bool failClearIfMatches = false;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> clear() async {
    if (failClear) throw StateError('Secure storage delete failed');
    token = null;
  }

  @override
  Future<bool> clearIfMatches(String value) async {
    if (failClearIfMatches) {
      throw StateError('Secure storage conditional delete failed');
    }
    if (token != value) return false;
    token = null;
    return true;
  }
}
