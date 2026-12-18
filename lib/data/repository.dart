import '../models/word_entry.dart';

/// 数据仓库接口：页面和状态层只认这个接口，不关心数据来自本地还是云端。
/// 以后接云同步时，只需换掉它的实现类，页面和 Provider 一行都不用改。
abstract class WordRepository {
  Future<List<WordEntry>> queryAll({String keyword = '', String tag = ''});
  Future<List<String>> allTags();
  Future<int> insert(WordEntry entry);
  Future<int> update(WordEntry entry);
  Future<int> delete(int id);
  Future<WordEntry?> findById(int id);
  Future<WordEntry?> findByKey(String normalizedKey);
}
