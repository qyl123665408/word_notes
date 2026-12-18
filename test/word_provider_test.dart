import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:word_notes/data/repository.dart';
import 'package:word_notes/models/word_entry.dart';
import 'package:word_notes/providers/word_provider.dart';

WordEntry makeEntry({
  int? id,
  String word = 'LLM',
  String meaning = '大语言模型',
  String tag = 'IT',
  String note = '',
  int mastery = 0,
  String updatedAt = '2026-12-14T00:00:00.000',
}) {
  return WordEntry(
    id: id,
    word: word,
    meaning: meaning,
    tag: tag,
    note: note,
    mastery: mastery,
    createdAt: '2026-12-01T00:00:00.000',
    updatedAt: updatedAt,
  );
}

class FakeWordRepository implements WordRepository {
  FakeWordRepository(this.items);
  List<WordEntry> items;
  int queryCalls = 0;
  int tagCalls = 0;
  int updateCalls = 0;
  int insertCalls = 0;
  int deleteCalls = 0;
  int nextId = 10;
  bool failNextInsert = false;
  bool failNextLoad = false;
  int updateResult = 1;
  Completer<List<WordEntry>>? pendingQuery;

  @override
  Future<List<WordEntry>> queryAll({String keyword = '', tag = ''}) async {
    queryCalls++;
    if (failNextLoad) {
      failNextLoad = false;
      throw StateError('database unavailable');
    }
    final pending = pendingQuery;
    if (pending != null) {
      pendingQuery = null;
      return pending.future;
    }
    return List.of(items);
  }

  @override
  Future<List<String>> allTags() async {
    tagCalls++;
    return items
        .map((item) => item.tag)
        .where((tag) => tag.isNotEmpty)
        .toSet()
        .toList();
  }

  @override
  Future<int> insert(WordEntry entry) async {
    insertCalls++;
    if (failNextInsert) {
      failNextInsert = false;
      throw StateError('insert failed');
    }
    final id = nextId++;
    items = [entry.copyWith(id: id), ...items];
    return id;
  }

  @override
  Future<int> update(WordEntry entry) async {
    updateCalls++;
    if (updateResult == 0) return 0;
    items = items.map((item) => item.id == entry.id ? entry : item).toList();
    return updateResult;
  }

  @override
  Future<int> delete(int id) async {
    deleteCalls++;
    items = items.where((item) => item.id != id).toList();
    return 1;
  }

  @override
  Future<WordEntry?> findById(int id) async {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<WordEntry?> findByKey(String normalizedKey) async {
    for (final item in items) {
      if (item.normalizedWord == normalizedKey) return item;
    }
    return null;
  }
}

void main() {
  group('WordProvider', () {
    test('启动时只查询一次全量数据，标签从内存生成', () async {
      final repo = FakeWordRepository([
        makeEntry(id: 1, tag: 'IT'),
        makeEntry(id: 2, word: 'apple', meaning: '苹果', tag: '日常'),
        makeEntry(id: 3, word: 'empty', meaning: '空', tag: ''),
      ]);
      final vm = WordProvider(repo);

      await vm.load();

      expect(repo.queryCalls, 1);
      expect(repo.tagCalls, 0);
      expect(vm.allEntries, hasLength(3));
      expect(vm.tags, ['IT', '日常']);
      expect(vm.error, isNull);
    });

    test('搜索忽略大小写并覆盖词、意思和备注，不查询数据库', () async {
      final repo = FakeWordRepository([
        makeEntry(id: 1),
        makeEntry(id: 2, word: 'meticulous', meaning: '一丝不苟的', note: '来自阅读'),
        makeEntry(id: 3, word: 'other', meaning: '其他', tag: '日常'),
      ]);
      final vm = WordProvider(repo)..search('');
      await vm.load();

      vm.search('  llm  ');
      expect(vm.entries.map((entry) => entry.id), [1]);
      vm.search('META');
      expect(vm.entries, isEmpty);
      vm.search('一丝');
      expect(vm.entries.map((entry) => entry.id), [2]);
      vm.search('阅读');
      expect(vm.entries.map((entry) => entry.id), [2]);
      expect(repo.queryCalls, 1);
    });

    test('关键词与标签组合筛选，清空后恢复全量列表', () async {
      final repo = FakeWordRepository([
        makeEntry(id: 1, tag: 'IT'),
        makeEntry(id: 2, word: 'apple', meaning: '苹果', tag: '日常'),
      ]);
      final vm = WordProvider(repo);
      await vm.load();

      vm.search('a');
      vm.filterTag('日常');
      expect(vm.entries.map((entry) => entry.id), [2]);

      vm.filterTag(null);
      vm.search('');
      expect(vm.entries.map((entry) => entry.id), [1, 2]);
      expect(repo.queryCalls, 1);
    });

    test('新增后分配 id 并更新标签，无需重新加载', () async {
      final repo = FakeWordRepository([]);
      final vm = WordProvider(repo);
      await vm.load();

      await vm.add(makeEntry(word: 'API', tag: '计算机'));

      expect(repo.insertCalls, 1);
      expect(repo.queryCalls, 1);
      expect(vm.entries.single.id, 10);
      expect(vm.entries.single.word, 'API');
      expect(vm.entries.single.updatedAt, '2026-12-14T00:00:00.000');
      expect(vm.tags, ['计算机']);
    });

    test('更新掌握程度会写库并同步本地列表', () async {
      final repo = FakeWordRepository([makeEntry(id: 1)]);
      final vm = WordProvider(repo);
      await vm.load();

      await vm.updateMastery(1, 3);

      expect(repo.updateCalls, 1);
      expect(repo.queryCalls, 1);
      expect(repo.items.single.mastery, 3);
      expect(vm.entries.single.mastery, 3);
      await expectLater(vm.updateMastery(1, 6), throwsArgumentError);
      await expectLater(vm.updateMastery(99, 1), throwsStateError);
    });

    test('掌握程度未变化时不写库、不刷新时间戳', () async {
      final repo = FakeWordRepository([makeEntry(id: 1)]);
      final vm = WordProvider(repo);
      await vm.load();
      final before = vm.entries.single;

      await vm.updateMastery(1, 0);

      expect(repo.updateCalls, 0);
      expect(vm.entries.single, same(before));
      expect(vm.entries.single.updatedAt, '2026-12-14T00:00:00.000');
    });

    test('更新影响行数为 0 时报告失败且不修改内存', () async {
      final repo = FakeWordRepository([makeEntry(id: 1)])..updateResult = 0;
      final vm = WordProvider(repo);
      await vm.load();

      await expectLater(
        vm.updateEntry(makeEntry(id: 1, meaning: '新含义')),
        throwsStateError,
      );

      expect(vm.entries.single.meaning, '大语言模型');
      expect(vm.error, isNotNull);
    });

    test('加载中的旧快照不会覆盖期间完成的更新', () async {
      final repo = FakeWordRepository([makeEntry(id: 1)]);
      final vm = WordProvider(repo);
      await vm.load();
      final pending = Completer<List<WordEntry>>();
      repo.pendingQuery = pending;

      final reload = vm.load();
      await vm.updateMastery(1, 3);
      pending.complete([makeEntry(id: 1)]);
      await reload;

      expect(vm.entries.single.mastery, 3);
      expect(vm.loading, isFalse);
    });

    test('删除后列表和标签同步更新', () async {
      final repo = FakeWordRepository([makeEntry(id: 1, tag: '临时')]);
      final vm = WordProvider(repo);
      await vm.load();

      await vm.remove(1);

      expect(repo.deleteCalls, 1);
      expect(repo.queryCalls, 1);
      expect(vm.entries, isEmpty);
      expect(vm.tags, isEmpty);
    });

    test('加载失败时提供可恢复错误状态', () async {
      final repo = FakeWordRepository([])..failNextLoad = true;
      final vm = WordProvider(repo);

      await vm.load();

      expect(vm.loading, isFalse);
      expect(vm.error, isNotNull);
      vm.clearError();
      expect(vm.error, isNull);
    });

    test('刷新失败时保留已有词条并提供错误状态', () async {
      final repo = FakeWordRepository([makeEntry(id: 1)]);
      final vm = WordProvider(repo);
      await vm.load();
      repo.failNextLoad = true;

      await vm.load();

      expect(vm.entries.single.id, 1);
      expect(vm.error, isNotNull);
      expect(vm.loading, isFalse);
    });

    test('写库失败不会修改内存列表', () async {
      final repo = FakeWordRepository([])..failNextInsert = true;
      final vm = WordProvider(repo);
      await vm.load();

      await expectLater(vm.add(makeEntry()), throwsStateError);

      expect(vm.entries, isEmpty);
      expect(vm.error, isNotNull);
    });

    test('对外列表不可修改，避免页面绕过 Provider 改变状态', () async {
      final vm = WordProvider(FakeWordRepository([makeEntry(id: 1)]));
      await vm.load();

      expect(() => vm.allEntries.clear(), throwsUnsupportedError);
      expect(() => vm.entries.clear(), throwsUnsupportedError);
    });
  });
}
