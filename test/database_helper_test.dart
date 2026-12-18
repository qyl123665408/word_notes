import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:word_notes/data/database_helper.dart';
import 'package:word_notes/models/word_entry.dart';

WordEntry word({
  String value = 'TCP',
  String meaning = '传输控制协议',
  int mastery = 0,
  String updatedAt = '2026-12-02T00:00:00.000',
}) =>
    WordEntry(
      word: value,
      meaning: meaning,
      mastery: mastery,
      createdAt: '2026-12-01T00:00:00.000',
      updatedAt: updatedAt,
    );

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  DatabaseHelper memoryDatabase() {
    final helper = DatabaseHelper.forTesting(inMemory: true);
    addTearDown(() async => (await helper.database).close());
    return helper;
  }

  test('同时打开的两个测试内存库互相隔离', () async {
    final first = memoryDatabase();
    final second = memoryDatabase();
    await first.insert(word());
    await first.createCard('第一个库');
    expect(await second.queryAll(), isEmpty);
    expect((await second.cards()).single.isDefault, isTrue);
    expect((await first.queryAll()).single.word, 'TCP');
  });

  test('新库自动创建默认卡片，重复插入复用词条并合并内容', () async {
    final helper = memoryDatabase();
    final firstId = await helper.insert(word());
    final secondId = await helper.insert(word(
      value: ' tcp ',
      meaning: 'TCP 协议',
      mastery: 3,
    ));

    expect(secondId, firstId);
    final entries = await helper.queryAll();
    expect(entries, hasLength(1));
    expect(entries.single.meaning, contains('TCP 协议'));
    expect(entries.single.mastery, 3);
    final cards = await helper.cards();
    expect(cards, hasLength(1));
    expect(cards.single.isDefault, isTrue);
    await helper.addWordToCard(cards.single.id!, firstId);
    expect((await helper.allCardWords())[cards.single.id], [firstId]);
  });

  test('同一单词可加入多张卡片，移除关联不删除总词库', () async {
    final helper = memoryDatabase();
    final wordId = await helper.insert(word());
    final firstCard = (await helper.cards()).single;
    final secondCardId = await helper.createCard('计算机网络');
    await helper.addWordToCard(firstCard.id!, wordId);
    await helper.addWordToCard(secondCardId, wordId);
    await helper.addWordToCard(secondCardId, wordId);

    expect((await helper.allCardWords())[secondCardId], [wordId]);
    await helper.removeWordFromCard(secondCardId, wordId);
    expect((await helper.allCardWords())[secondCardId], isEmpty);
    expect(await helper.findById(wordId), isNotNull);
  });

  test('编辑为已有单词时阻止产生重复词条', () async {
    final helper = memoryDatabase();
    final tcpId = await helper.insert(word());
    final apiId = await helper.insert(word(value: 'API', meaning: '接口'));
    final api = (await helper.findById(apiId))!;

    await expectLater(
      helper.update(api.copyWith(word: 'tcp')),
      throwsA(isA<DuplicateWordException>()),
    );
    expect(await helper.queryAll(), hasLength(2));
    expect((await helper.findById(tcpId))!.word, 'TCP');
  });

  test('v2 数据库升级后合并重复词条并归入默认卡片', () async {
    final dir = await Directory.systemTemp.createTemp('word_notes_migration_');
    addTearDown(() => dir.delete(recursive: true));
    final path = join(dir.path, 'word_notes.db');
    final oldDb = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE words (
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
    await oldDb.insert('words', {
      'word': ' TCP ',
      'meaning': '传输控制协议',
      'type': '缩写',
      'tag': '网络',
      'note': '旧记录',
      'example': '',
      'mastery': 2,
      'createdAt': '2026-12-01T00:00:00.000',
      'updatedAt': '2026-12-02T00:00:00.000',
    });
    await oldDb.insert('words', {
      'word': 'tcp',
      'meaning': 'TCP 协议',
      'type': '缩写',
      'tag': '计算机',
      'note': '新记录',
      'example': 'TCP is reliable.',
      'mastery': 4,
      'createdAt': '2026-11-30T00:00:00.000',
      'updatedAt': '2026-12-03T00:00:00.000',
    });
    await oldDb.insert('words', {
      'word': 'apple',
      'meaning': '苹果',
      'type': '单词',
      'tag': '日常',
      'note': '',
      'example': '',
      'mastery': 0,
      'createdAt': '2026-12-01T00:00:00.000',
      'updatedAt': '2026-12-02T00:00:00.000',
    });
    await oldDb.close();

    final helper = DatabaseHelper.forTesting(path: path);
    addTearDown(() async => (await helper.database).close());
    final entries = await helper.queryAll();
    expect(entries, hasLength(2));
    final tcp = entries.firstWhere((item) => item.normalizedWord == 'tcp');
    expect(tcp.meaning, contains('传输控制协议'));
    expect(tcp.meaning, contains('TCP 协议'));
    expect(tcp.mastery, 4);
    expect(tcp.tag, '计算机');
    final cards = await helper.cards();
    expect(cards, hasLength(1));
    expect(cards.single.name, '我的词本');
    expect((await helper.allCardWords())[cards.single.id], hasLength(2));
  });
}
