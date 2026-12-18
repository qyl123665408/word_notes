import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:word_notes/data/database_helper.dart';
import 'package:word_notes/data/local_repository.dart';
import 'package:word_notes/models/word_entry.dart';
import 'package:word_notes/providers/word_provider.dart';

const sample = WordEntry(
  word: 'TCP',
  meaning: '传输控制协议',
  type: '缩写',
  tag: '网络',
  createdAt: '2026-12-01T00:00:00.000',
  updatedAt: '2026-12-02T00:00:00.000',
);

void main() {
  late DatabaseHelper db;
  late WordProvider vm;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = DatabaseHelper.forTesting(inMemory: true);
    final repo = LocalRepository(db);
    vm = WordProvider(repo, repo);
    await vm.load();
  });

  tearDown(() async {
    vm.dispose();
    await (await db.database).close();
  });

  test('卡片在录入中失效时，保存失败不会留下孤立词条', () async {
    final card = await vm.createCard('临时');
    await db.deleteCard(card.id!);
    await expectLater(vm.add(sample, cardId: card.id), throwsA(anything));
    expect(await db.queryAll(), isEmpty);
    expect(vm.allEntries, isEmpty);
    expect(vm.tags, isEmpty);
  });

  test('卡片归属写入失败时，重复录入不会更改已有释义与掌握度', () async {
    await vm.add(sample);
    final card = await vm.createCard('临时');
    await db.deleteCard(card.id!);
    await expectLater(
      vm.add(sample.copyWith(word: 'tcp', meaning: '新含义', mastery: 3),
          cardId: card.id),
      throwsA(anything),
    );
    final saved = (await db.queryAll()).single;
    expect(saved.meaning, sample.meaning);
    expect(saved.mastery, 0);
    expect(vm.allEntries.single.meaning, sample.meaning);
  });

  test('删除当前标签下的最后一个单词后恢复全部词条', () async {
    await vm.add(sample);
    final id = vm.allEntries.single.id!;
    await vm.add(sample.copyWith(word: 'apple', tag: '日常', meaning: '苹果'));
    vm.filterTag('网络');
    await vm.remove(id);
    expect(vm.selectedTag, isNull);
    expect(vm.entries.single.word, 'apple');
  });

  test('新增时可以分到多张卡片，重复添加只扩充归属，重新加载后保持一致', () async {
    final a = (await vm.createCard('计算机')).id!;
    final b = (await vm.createCard('期末')).id!;
    final defaultId = vm.defaultCard!.id!;
    expect(await vm.add(sample, cardIds: {a, b}), isTrue);
    expect(vm.cardWordCount(defaultId), 0);
    final id = vm.allEntries.single.id!;
    expect(
        await vm.add(
          sample.copyWith(word: ' tcp ', meaning: '网络协议', mastery: 2),
          cardIds: {b, defaultId},
        ),
        isFalse);
    expect(vm.cardsForWord(id).map((card) => card.id), [defaultId, a, b]);
    expect(vm.entriesForCard(b).single.meaning, '传输控制协议\n网络协议');
    expect(vm.findByWord('  tCp ')!.mastery, 2);
    await vm.load();
    expect(vm.cardsForWord(id).map((card) => card.id), [defaultId, a, b]);
    expect(vm.allEntries.single.id, id);
    expect(vm.cardWordCount(b), 1);
  });

  test('编辑时可以更换归属或只存入总词库，更新查重索引', () async {
    final other = (await vm.createCard('复习')).id!;
    await vm.add(sample);
    final original = vm.allEntries.single;
    final edited = original.copyWith(word: 'IP', meaning: '网际协议');
    await vm.updateEntry(edited, cardIds: {other});
    expect(vm.findByWord('TCP'), isNull);
    expect(vm.findByWord('ip')!.id, original.id);
    expect(vm.cardsForWord(original.id!).single.id, other);
    expect(vm.entriesForCard(vm.defaultCard!.id!), isEmpty);
    await vm.setCardsForWord(original.id!, {});
    expect(vm.cardsForWord(original.id!), isEmpty);
    await vm.load();
    expect(vm.allEntries.single.word, 'IP');
    expect(vm.cardsForWord(original.id!), isEmpty);
  });

  test('更换归属过程中失败会回滚移除操作和编辑内容', () async {
    final card = await vm.createCard('已失效');
    await vm.add(sample);
    final original = vm.allEntries.single;
    await db.deleteCard(card.id!);
    await expectLater(
        vm.updateEntry(original.copyWith(meaning: '修改'), cardIds: {card.id!}),
        throwsA(isA<DatabaseException>()));
    final before = vm.defaultCard!.id!;
    expect(vm.entriesForCard(before).single.meaning, original.meaning);
    expect((await db.queryAll()).single.meaning, original.meaning);
    expect((await db.allCardWords())[before], [original.id]);
    await expectLater(vm.setCardsForWord(original.id!, {card.id!}),
        throwsA(isA<DatabaseException>()));
    expect((await db.allCardWords())[before], [original.id]);
    expect(vm.cardsForWord(original.id!).single.id, before);
  });

  test('批量加入成功只通知一次，失败时整批撤回', () async {
    final card = (await vm.createCard('考试')).id!;
    await vm.add(sample);
    await vm.add(sample.copyWith(word: 'UDP', meaning: '用户数据报协议'));
    final ids = vm.allEntries.map((e) => e.id!).toSet();
    var changes = 0;
    vm.addListener(() => changes++);
    await vm.addWordsToCard(card, ids);
    expect(changes, 1);
    expect(vm.entriesForCard(card), hasLength(2));
    final second = (await vm.createCard('出错')).id!;
    await db.delete(ids.last);
    await expectLater(
        vm.addWordsToCard(second, ids), throwsA(isA<DatabaseException>()));
    expect(vm.entriesForCard(second), isEmpty);
    expect((await db.allCardWords())[second], isEmpty);
  });

  test('页面不能绕过状态层直接修改卡片内的词条列表', () async {
    await vm.add(sample);
    expect(() => vm.cardWords[vm.defaultCard!.id]!.clear(),
        throwsUnsupportedError);
    expect(vm.cardWordCount(vm.defaultCard!.id!), 1);
  });

  test('复习、改名、改标签与删除后，查重结果和筛选都与词库同步', () async {
    await vm.add(sample);
    final id = vm.allEntries.single.id!;
    vm.filterTag('网络');
    await vm.updateMastery(id, 4);
    expect(vm.findByWord(' tcp ')!.mastery, 4);
    expect(vm.selectedTag, '网络');
    await vm
        .updateEntry(vm.allEntries.single.copyWith(word: 'HTTP', tag: '协议'));
    expect(vm.selectedTag, isNull);
    expect(vm.tags, ['协议']);
    expect(vm.findByWord('tcp'), isNull);
    expect(vm.findByWord('http')!.mastery, 4);
    await vm.remove(id);
    expect(vm.findByWord('http'), isNull);
    expect(vm.tags, isEmpty);
  });

  test('卡片名规范化后重复时展示可读提示并保留原名称', () async {
    final original = await vm.createCard('Unit 1');
    await expectLater(vm.createCard('  unit   1 '), throwsStateError);
    expect(vm.error, '卡片名称已存在');
    await expectLater(vm.renameCard(original.id!, '我的词本'), throwsStateError);
    expect(vm.error, '卡片名称已存在');
    expect(vm.cards.last.name, 'Unit 1');
    expect((await db.cards()).last.name, 'Unit 1');
    await vm.renameCard(original.id!, 'Unit 2');
    expect(vm.error, isNull);
  });
}
