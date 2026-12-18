import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:word_notes/data/repository.dart';
import 'package:word_notes/models/word_entry.dart';
import 'package:word_notes/pages/review_page.dart';
import 'package:word_notes/providers/word_provider.dart';

class ReviewRepository implements WordRepository {
  final List<WordEntry> entries;

  ReviewRepository(this.entries);

  int updateCalls = 0;

  @override
  Future<List<WordEntry>> queryAll({String keyword = '', tag = ''}) async =>
      List.of(entries);

  @override
  Future<List<String>> allTags() async => const [];

  @override
  Future<int> insert(WordEntry entry) async => throw UnimplementedError();

  @override
  Future<int> update(WordEntry entry) async {
    updateCalls++;
    final index = entries.indexWhere((item) => item.id == entry.id);
    entries[index] = entry;
    return 1;
  }

  @override
  Future<int> delete(int id) async => throw UnimplementedError();

  @override
  Future<WordEntry?> findById(int id) async {
    for (final entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  @override
  Future<WordEntry?> findByKey(String normalizedKey) async {
    for (final entry in entries) {
      if (entry.normalizedWord == normalizedKey) return entry;
    }
    return null;
  }
}

WordEntry reviewEntry(int id, String word, int mastery, String updatedAt) {
  return WordEntry(
    id: id,
    word: word,
    meaning: '$word 的中文意思',
    mastery: mastery,
    createdAt: '2026-12-01T00:00:00.000',
    updatedAt: updatedAt,
  );
}

void main() {
  testWidgets('掌握度为 0 时点击再学一遍也会轮到下一个词', (tester) async {
    final repo = ReviewRepository([
      reviewEntry(1, 'alpha', 0, '2026-12-14T01:00:00.000'),
      reviewEntry(2, 'beta', 0, '2026-12-14T02:00:00.000'),
    ]);
    final vm = WordProvider(repo);
    await vm.load();

    await tester.pumpWidget(
      ChangeNotifierProvider<WordProvider>.value(
        value: vm,
        child: const MaterialApp(home: ReviewPage()),
      ),
    );

    expect(find.text('beta'), findsOneWidget);
    expect(find.text('alpha'), findsNothing);

    await tester.tap(find.text('再学一遍'));
    await tester.pumpAndSettle();

    expect(find.text('alpha'), findsOneWidget);
    expect(find.text('beta'), findsNothing);
    expect(repo.entries.firstWhere((entry) => entry.id == 1).mastery, 0);
    expect(repo.updateCalls, 0);

    await tester.tap(find.text('alpha'));
    await tester.pumpAndSettle();
    expect(find.text('alpha 的中文意思'), findsOneWidget);
  });

  testWidgets('连续记住到 5 级后词条移出本轮队列', (tester) async {
    final repo = ReviewRepository([
      reviewEntry(1, 'only', 4, '2026-12-14T02:00:00.000'),
    ]);
    final vm = WordProvider(repo);
    await vm.load();

    await tester.pumpWidget(
      ChangeNotifierProvider<WordProvider>.value(
        value: vm,
        child: const MaterialApp(home: ReviewPage()),
      ),
    );
    await tester.tap(find.text('已掌握'));
    await tester.pumpAndSettle();

    expect(find.text('全部掌握啦！'), findsOneWidget);
    expect(find.text('没有待复习的词条'), findsOneWidget);
  });
}
