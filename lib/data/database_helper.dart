import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/study_card.dart';
import '../models/word_entry.dart';
import 'card_repository.dart';
import 'repository.dart';

class DatabaseHelper implements WordRepository, CardRepository {
  DatabaseHelper._({String? path, bool inMemory = false})
      : _path = path,
        _inMemory = inMemory;

  static final DatabaseHelper instance = DatabaseHelper._();

  /// 测试可用独立文件或内存数据库，不触碰应用真实数据。
  DatabaseHelper.forTesting({String? path, bool inMemory = false})
      : _path = path,
        _inMemory = inMemory;

  final String? _path;
  final bool _inMemory;
  Database? _db;
  Future<Database>? _opening;

  static const _table = 'words';
  static const _cardTable = 'cards';
  static const _linkTable = 'card_words';
  static const _version = 3;
  static const _defaultCardName = '我的词本';

  Future<Database> get database {
    final db = _db;
    if (db != null) return Future.value(db);
    return _opening ??= _open().then((opened) {
      _db = opened;
      return opened;
    }).whenComplete(() {
      _opening = null;
    });
  }

  Future<Database> _open() async {
    final path = _inMemory
        ? inMemoryDatabasePath
        : _path ?? join(await getDatabasesPath(), 'word_notes.db');
    return openDatabase(
      path,
      version: _version,
      // 内存测试库都使用同一路径，不能复用其他测试的连接。
      singleInstance: !_inMemory,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await db.transaction((txn) async {
          if (oldVersion < 3) await _upgradeToV3(txn);
        });
      },
    );
  }

  Future<void> _createSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE $_table (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        word TEXT NOT NULL,
        normalizedKey TEXT NOT NULL,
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
    await _createCardTables(db);
    await _createIndexes(db);
    final now = DateTime.now().toIso8601String();
    await db.insert(_cardTable, {
      'name': _defaultCardName,
      'normalizedName': normalizeWordKey(_defaultCardName),
      'isDefault': 1,
      'createdAt': now,
      'updatedAt': now,
    });
  }

  Future<void> _createCardTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_cardTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        normalizedName TEXT NOT NULL UNIQUE,
        isDefault INTEGER NOT NULL DEFAULT 0,
        createdAt TEXT NOT NULL,
        updatedAt TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_linkTable (
        cardId INTEGER NOT NULL,
        wordId INTEGER NOT NULL,
        createdAt TEXT NOT NULL,
        PRIMARY KEY (cardId, wordId),
        FOREIGN KEY (cardId) REFERENCES $_cardTable(id) ON DELETE CASCADE,
        FOREIGN KEY (wordId) REFERENCES $_table(id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _createIndexes(DatabaseExecutor db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_words_updatedAt ON $_table(updatedAt DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_words_word ON $_table(word)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_words_tag ON $_table(tag)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_words_normalizedKey ON $_table(normalizedKey)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_card_words_word ON $_linkTable(wordId)',
    );
  }

  /// v2 -> v3：补卡片表、去重键，合并旧重复词条并自动归入默认卡片。
  Future<void> _upgradeToV3(DatabaseExecutor db) async {
    await _createCardTables(db);
    await db.execute('ALTER TABLE $_table ADD COLUMN normalizedKey TEXT');

    final rows = await db.query(_table, orderBy: 'id ASC');
    final canonicalByKey = <String, WordEntry>{};
    for (final row in rows) {
      final current = WordEntry.fromMap(Map<String, dynamic>.from(row));
      final key = current.normalizedWord;
      final canonical = canonicalByKey[key];
      if (canonical == null) {
        await db.update(
          _table,
          {'normalizedKey': key},
          where: 'id = ?',
          whereArgs: [current.id],
        );
        canonicalByKey[key] = current;
        continue;
      }

      final merged = canonical.mergeWith(current);
      await db.update(
        _table,
        {...merged.toMap(), 'normalizedKey': key},
        where: 'id = ?',
        whereArgs: [canonical.id],
      );
      await db.delete(_table, where: 'id = ?', whereArgs: [current.id]);
      canonicalByKey[key] = merged;
    }

    await _createIndexes(db);
    final now = DateTime.now().toIso8601String();
    final defaults = await db.query(
      _cardTable,
      where: 'isDefault = 1',
      limit: 1,
    );
    var defaultId = defaults.isEmpty ? null : defaults.first['id'] as int;
    defaultId ??= await db.insert(_cardTable, {
      'name': _defaultCardName,
      'normalizedName': normalizeWordKey(_defaultCardName),
      'isDefault': 1,
      'createdAt': now,
      'updatedAt': now,
    });
    await db.rawInsert(
      'INSERT OR IGNORE INTO $_linkTable (cardId, wordId, createdAt) '
      'SELECT ?, id, ? FROM $_table',
      [defaultId, now],
    );
  }

  @override
  Future<List<WordEntry>> queryAll({
    String keyword = '',
    String tag = '',
  }) async {
    final db = await database;
    final conditions = <String>[];
    final args = <dynamic>[];
    if (keyword.isNotEmpty) {
      conditions.add('(word LIKE ? OR meaning LIKE ? OR note LIKE ?)');
      final value = '%$keyword%';
      args.addAll([value, value, value]);
    }
    if (tag.isNotEmpty) {
      conditions.add('tag = ?');
      args.add(tag);
    }
    final where = conditions.isEmpty ? null : conditions.join(' AND ');
    final rows = await db.query(
      _table,
      where: where,
      whereArgs: where == null ? null : args,
      orderBy: 'updatedAt DESC',
    );
    return rows
        .map((map) => WordEntry.fromMap(Map<String, dynamic>.from(map)))
        .toList();
  }

  @override
  Future<List<String>> allTags() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT DISTINCT tag FROM $_table WHERE tag <> ? ORDER BY tag',
      [''],
    );
    return rows.map((row) => row['tag'] as String).toList();
  }

  @override
  Future<WordEntry?> findById(int id) async {
    final rows = await (await database).query(
      _table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return WordEntry.fromMap(Map<String, dynamic>.from(rows.first));
  }

  @override
  Future<WordEntry?> findByKey(String normalizedKey) async {
    final rows = await (await database).query(
      _table,
      where: 'normalizedKey = ?',
      whereArgs: [normalizedKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return WordEntry.fromMap(Map<String, dynamic>.from(rows.first));
  }

  @override
  Future<int> insert(WordEntry entry) async {
    final db = await database;
    final result = await db.transaction((txn) => _insertOrMerge(txn, entry));
    return result.entry.id!;
  }

  Future<SavedWord> _insertOrMerge(
      DatabaseExecutor txn, WordEntry entry) async {
    final key = entry.normalizedWord;
    final existingRows = await txn.query(
      _table,
      where: 'normalizedKey = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (existingRows.isNotEmpty) {
      final existing =
          WordEntry.fromMap(Map<String, dynamic>.from(existingRows.first));
      final merged = existing.mergeWith(entry);
      await txn.update(
        _table,
        {...merged.toMap(), 'normalizedKey': key},
        where: 'id = ?',
        whereArgs: [existing.id],
      );
      return (entry: merged, created: false);
    }

    final map = entry.toMap()..remove('id');
    map['normalizedKey'] = key;
    final id = await txn.insert(_table, map);
    return (entry: entry.copyWith(id: id), created: true);
  }

  @override
  Future<int> update(WordEntry entry) async {
    final db = await database;
    return db.transaction((txn) => _updateWord(txn, entry));
  }

  Future<int> _updateWord(DatabaseExecutor txn, WordEntry entry) async {
    final id = entry.id;
    if (id == null) throw ArgumentError('编辑词条时必须提供 id');
    final key = entry.normalizedWord;
    final duplicates = await txn.query(
      _table,
      where: 'normalizedKey = ? AND id <> ?',
      whereArgs: [key, id],
      limit: 1,
    );
    if (duplicates.isNotEmpty) {
      throw DuplicateWordException(duplicates.first['word'] as String);
    }
    return txn.update(
      _table,
      {...entry.toMap(), 'normalizedKey': key},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<SavedWord> saveWordWithCards(WordEntry entry, Set<int> cardIds) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = entry.id;
      if (id == null) {
        final result = await _insertOrMerge(txn, entry);
        await _linkWords(txn, cardIds, {result.entry.id!});
        return result;
      }
      if (await _updateWord(txn, entry) != 1) throw StateError('词条不存在');
      await _replaceCards(txn, id, cardIds);
      return (entry: entry, created: false);
    });
  }

  @override
  Future<int> delete(int id) async {
    final db = await database;
    return db.transaction((txn) async {
      await txn.delete(_linkTable, where: 'wordId = ?', whereArgs: [id]);
      return txn.delete(_table, where: 'id = ?', whereArgs: [id]);
    });
  }

  @override
  Future<List<StudyCard>> cards() async {
    final rows = await (await database).query(
      _cardTable,
      orderBy: 'isDefault DESC, id ASC',
    );
    return rows
        .map((map) => StudyCard.fromMap(Map<String, dynamic>.from(map)))
        .toList();
  }

  @override
  Future<int> createCard(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 30) {
      throw ArgumentError('卡片名称需为 1 到 30 个字符');
    }
    final db = await database;
    return db.transaction((txn) async {
      final normalized = normalizeWordKey(trimmed);
      final existing = await txn.query(
        _cardTable,
        where: 'normalizedName = ?',
        whereArgs: [normalized],
        limit: 1,
      );
      if (existing.isNotEmpty) throw StateError('卡片名称已存在');
      final now = DateTime.now().toIso8601String();
      return txn.insert(_cardTable, {
        'name': trimmed,
        'normalizedName': normalized,
        'isDefault': 0,
        'createdAt': now,
        'updatedAt': now,
      });
    });
  }

  @override
  Future<int> renameCard(int id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 30) {
      throw ArgumentError('卡片名称需为 1 到 30 个字符');
    }
    final db = await database;
    return db.transaction((txn) async {
      final normalized = normalizeWordKey(trimmed);
      final existing = await txn.query(
        _cardTable,
        where: 'normalizedName = ? AND id <> ?',
        whereArgs: [normalized, id],
        limit: 1,
      );
      if (existing.isNotEmpty) throw StateError('卡片名称已存在');
      return txn.update(
        _cardTable,
        {
          'name': trimmed,
          'normalizedName': normalized,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  @override
  Future<int> deleteCard(int id) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        _cardTable,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      if ((rows.first['isDefault'] as int) == 1) {
        throw StateError('默认卡片不能删除');
      }
      return txn.delete(_cardTable, where: 'id = ?', whereArgs: [id]);
    });
  }

  @override
  Future<Map<int, List<int>>> allCardWords() async {
    final db = await database;
    final cards = await db.query(_cardTable);
    final rows = await db.rawQuery(
      'SELECT cardId, wordId FROM $_linkTable ORDER BY cardId, wordId',
    );
    final result = <int, List<int>>{
      for (final card in cards) card['id'] as int: <int>[],
    };
    for (final row in rows) {
      final cardId = row['cardId'] as int;
      final wordId = row['wordId'] as int;
      (result[cardId] ??= <int>[]).add(wordId);
    }
    return result;
  }

  @override
  Future<void> setCardsForWord(int wordId, Set<int> cardIds) async {
    final db = await database;
    await db.transaction((txn) => _replaceCards(txn, wordId, cardIds));
  }

  Future<void> _replaceCards(
      Transaction txn, int wordId, Set<int> cardIds) async {
    final rows = await txn.query(
      _linkTable,
      columns: ['cardId'],
      where: 'wordId = ?',
      whereArgs: [wordId],
    );
    final before = rows.map((row) => row['cardId'] as int).toSet();
    for (final id in before.difference(cardIds)) {
      await txn.delete(_linkTable,
          where: 'cardId = ? AND wordId = ?', whereArgs: [id, wordId]);
    }
    await _linkWords(txn, cardIds.difference(before), {wordId});
  }

  @override
  Future<void> addWordToCard(int cardId, int wordId) =>
      addWordsToCard(cardId, {wordId});

  @override
  Future<void> addWordsToCard(int cardId, Set<int> wordIds) async {
    final db = await database;
    await db.transaction((txn) => _linkWords(txn, {cardId}, wordIds));
  }

  Future<void> _linkWords(
      Transaction txn, Set<int> cardIds, Set<int> wordIds) async {
    if (cardIds.isEmpty || wordIds.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    final batch = txn.batch();
    for (final cardId in cardIds) {
      for (final wordId in wordIds) {
        batch.insert(
          _linkTable,
          {'cardId': cardId, 'wordId': wordId, 'createdAt': now},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> removeWordFromCard(int cardId, int wordId) async {
    await (await database).delete(
      _linkTable,
      where: 'cardId = ? AND wordId = ?',
      whereArgs: [cardId, wordId],
    );
  }
}
