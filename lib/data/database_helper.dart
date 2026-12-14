import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/word_entry.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _db;

  static const _table = 'words';
  static const _version = 1;

  Future<Database> get database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final path = join(dir, 'word_notes.db');
    return openDatabase(
      path,
      version: _version,
      onCreate: (db, v) async {
        // 一次性把所有字段建好：V1 用不到的先留空，避免以后改表结构
        await db.execute('''
          CREATE TABLE $_table (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            word TEXT NOT NULL,
            meaning TEXT NOT NULL,
            type TEXT NOT NULL DEFAULT '单词',
            tag TEXT NOT NULL DEFAULT '',
            note TEXT NOT NULL DEFAULT '',
            example TEXT NOT NULL DEFAULT '',
            mastery INTEGER NOT NULL DEFAULT 0,
            createdAt TEXT NOT NULL,
            updatedAt TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<List<WordEntry>> queryAll({String keyword = '', String tag = ''}) async {
    final db = await database;
    final cond = <String>[];
    final args = <dynamic>[];
    if (keyword.isNotEmpty) {
      cond.add('(word LIKE ? OR meaning LIKE ? OR note LIKE ?)');
      final k = '%$keyword%';
      args.addAll([k, k, k]);
    }
    if (tag.isNotEmpty) {
      cond.add('tag = ?');
      args.add(tag);
    }
    final where = cond.isEmpty ? null : cond.join(' AND ');
    final rows = await db.query(
      _table,
      where: where,
      whereArgs: where == null ? null : args,
      orderBy: 'updatedAt DESC',
    );
    return rows.map((m) => WordEntry.fromMap(Map<String, dynamic>.from(m))).toList();
  }

  Future<List<String>> allTags() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT DISTINCT tag FROM $_table WHERE tag <> ? ORDER BY tag', [''],
    );
    return rows.map((r) => r['tag'] as String).toList();
  }

  Future<int> insert(WordEntry e) async {
    final map = e.toMap();
    if (e.id == null) map.remove('id'); // 新增时交给自增主键
    return (await database).insert(_table, map);
  }

  Future<int> update(WordEntry e) async => (await database).update(
        _table, e.toMap(), where: 'id = ?', whereArgs: [e.id],
      );

  Future<int> delete(int id) async => (await database).delete(
        _table, where: 'id = ?', whereArgs: [id],
      );
}
