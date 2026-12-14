import '../models/word_entry.dart';
import 'database_helper.dart';
import 'repository.dart';

class LocalRepository implements WordRepository {
  final DatabaseHelper _db;
  LocalRepository(this._db);

  @override
  Future<List<WordEntry>> queryAll({String keyword = '', String tag = ''}) =>
      _db.queryAll(keyword: keyword, tag: tag);

  @override
  Future<List<String>> allTags() => _db.allTags();

  @override
  Future<int> insert(WordEntry entry) => _db.insert(entry);

  @override
  Future<int> update(WordEntry entry) => _db.update(entry);

  @override
  Future<int> delete(int id) => _db.delete(id);
}
