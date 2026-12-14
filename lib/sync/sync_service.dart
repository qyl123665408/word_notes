import '../models/word_entry.dart';

/// 【V2/V3 预留】云同步接口，V1 不启用。
/// 接入步骤：1）写一个 CloudSyncService implements SyncService；
/// 2）在 WordProvider 的增删改后调用 push，启动时调用 pull；
/// 3）页面层无需任何改动。
abstract class SyncService {
  Future<void> push(List<WordEntry> changes);
  Future<List<WordEntry>> pull(DateTime since);
}

class NoopSyncService implements SyncService {
  @override
  Future<void> push(List<WordEntry> changes) async {}

  @override
  Future<List<WordEntry>> pull(DateTime since) async => const [];
}
