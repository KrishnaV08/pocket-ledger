import 'package:pocket_ledger/llm/llm_settings.dart';

class MemorySecretStore implements SecretStore {
  MemorySecretStore({this.failReads = false});
  final Map<String, String> data = {};
  bool failReads;

  @override
  Future<String?> read(String key) async {
    if (failReads) throw StateError('keystore unreadable');
    return data[key];
  }

  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
  @override
  Future<void> deleteAll() async => data.clear();
}