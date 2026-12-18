import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:word_notes/data/database_helper.dart';
import 'package:word_notes/data/local_repository.dart';
import 'package:word_notes/models/word_entry.dart';
import 'package:word_notes/pages/cards_page.dart';
import 'package:word_notes/pages/detail_page.dart';
import 'package:word_notes/pages/edit_page.dart';
import 'package:word_notes/pages/home_page.dart';
import 'package:word_notes/providers/word_provider.dart';

const tcp = WordEntry(
  word: 'TCP',
  meaning: '传输控制协议',
  type: '缩写',
  mastery: 3,
  note: '三次握手',
  createdAt: '2026-12-01T00:00:00.000',
  updatedAt: '2026-12-02T00:00:00.000',
);

void main() {
  late DatabaseHelper db;
  late WordProvider vm;
  late int network;

  setUpAll(() {
    sqfliteFfiInit();
    // 使用真实的内存 SQLite，让数据库回调也由 WidgetTester 推进。
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    db = DatabaseHelper.forTesting(inMemory: true);
    final repo = LocalRepository(db);
    vm = WordProvider(repo, repo);
    await vm.load();
    network = (await vm.createCard('计算机网络')).id!;
    await vm.add(tcp);
  });

  tearDown(() async {
    vm.dispose();
    await (await db.database).close();
  });

  Future<void> openPage(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                      onPressed: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => page)),
                      child: const Text('打开'),
                    )),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final button = find.text(label);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, String label) async {
    final button = find.text(label);
    if (button.evaluate().isEmpty) {
      await tester.scrollUntilVisible(button, 250,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(vm.error, isNull);
  }

  void screen(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
  }

  testWidgets('新建和重命名卡片时直接校验空白和重复名称，修改后可保存', (tester) async {
    await vm.createCard('Chapter 1');
    await openPage(tester, const CardsPage());
    await tester.tap(find.byTooltip('新建卡片'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, '保存');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextField), '  cHapter   1 ');
    await tester.pumpAndSettle();
    expect(find.text('卡片名称已存在'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(vm.cards, hasLength(3));
    await tester.enterText(find.byType(TextField), '  Chapter 2  ');
    await tester.pumpAndSettle();
    await submit(tester, '保存');
    expect(vm.cards.last.name, 'Chapter 2');
    await tester.tap(find.byTooltip('卡片操作').last);
    await tester.pumpAndSettle();
    await tap(tester, '重命名');
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Chapter 2');
    await tester.enterText(find.byType(TextField), '我的词本');
    await tester.pumpAndSettle();
    expect(find.text('卡片名称已存在'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  ');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'Chapter 3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(vm.cards.last.name, 'Chapter 3');
    expect(vm.error, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('横屏窄高度或弹出键盘时仍可搜索并选词', (tester) async {
    screen(tester, const Size(640, 320));
    await openPage(tester, CardDetailPage(cardId: network));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('从总词库添加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'tcp');
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tap(tester, 'TCP');
    await submit(tester, '添加');
    expect(vm.entriesForCard(network).single.word, 'TCP');
  });

  testWidgets('手机窄屏显示长分类标签时仍能看见掌握度', (tester) async {
    screen(tester, const Size(320, 700));
    final tag = 'Long-category-name-' * 8;
    await vm.updateEntry(vm.allEntries.single.copyWith(tag: tag));
    vm.filterTag(tag);
    await openPage(tester, const HomePage());
    expect(tester.takeException(), isNull);
    expect(find.text('3/5'), findsOneWidget);
    expect(tester.getRect(find.text('3/5')).right, lessThan(320));
  });

  testWidgets('搜索无结果时可直接录入，取消时保留筛选，保存后显示新词', (tester) async {
    screen(tester, const Size(320, 720));
    await vm.updateEntry(vm.allEntries.single.copyWith(tag: '网络'));
    vm.filterTag('网络');
    await openPage(tester, const HomePage());
    await tester.enterText(find.byType(TextField), '  apple  ');
    await tester.pumpAndSettle();
    final add = find.text('把搜索词存为词条');
    expect(tester.getCenter(add).dy,
        lessThan(tester.getCenter(find.byType(TextField)).dy + 160));
    expect(find.byType(FloatingActionButton), findsNothing);
    await tap(tester, '把搜索词存为词条');
    expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'apple');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(vm.keyword, 'apple');
    expect(vm.selectedTag, '网络');
    await tap(tester, '把搜索词存为词条');
    await tester.enterText(find.byType(TextField).at(1), '苹果');
    await submit(tester, '保存');
    expect(vm.keyword, isEmpty);
    expect(vm.selectedTag, isNull);
    expect(vm.entries.first.word, 'apple');
    expect(vm.entriesForCard(vm.defaultCard!.id!), hasLength(2));
    expect(find.text('apple'), findsOneWidget);
  });

  testWidgets('卡片较多时可以筛选并跨搜索多选', (tester) async {
    for (var i = 1; i <= 6; i++) {
      await vm.createCard('Unit $i');
    }
    await openPage(tester, EditPage(entry: vm.allEntries.single));
    await tap(tester, '所属卡片');
    final search = find.descendant(
        of: find.byType(Dialog), matching: find.byType(TextField));
    await tester.enterText(search, 'unit    4');
    await tester.pumpAndSettle();
    await tap(tester, 'Unit 4');
    await tester.enterText(search, '网络');
    await tester.pumpAndSettle();
    await tap(tester, '计算机网络');
    expect(find.text('已选 3'), findsOneWidget);
    await tap(tester, '确定');
    await submit(tester, '保存');
    expect(vm.cardsForWord(vm.allEntries.single.id!).map((card) => card.name),
        ['我的词本', '计算机网络', 'Unit 4']);
  });

  testWidgets('已有词条的原卡片在新增时保留，可只补充例句', (tester) async {
    await openPage(
        tester, EditPage(initialCardId: network, prefillWord: 'TCP'));
    await tap(tester, '同时加入卡片');
    final original = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, '我的词本'));
    expect(original.value, isTrue);
    expect(original.onChanged, isNull);
    await tap(tester, '确定');
    await tester.scrollUntilVisible(find.text('例句（选填）'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.byType(TextField).last, 'TCP is reliable.');
    await submit(tester, '保存');
    final updated = vm.allEntries.single;
    expect(updated.example, 'TCP is reliable.');
    expect(updated.meaning, tcp.meaning);
    expect(updated.type, tcp.type);
    expect(vm.cardsForWord(updated.id!), hasLength(2));
  });

  testWidgets('从首页新增时默认勾选我的词本，可同时加入自建卡片', (tester) async {
    await openPage(tester, const EditPage());
    expect(find.text('我的词本'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'UDP');
    await tester.enterText(find.byType(TextField).at(1), '用户数据报协议');
    await tap(tester, '所属卡片');
    expect(find.text('已选 1'), findsOneWidget);
    await tap(tester, '计算机网络');
    await tap(tester, '确定');
    expect(find.text('我的词本 · 计算机网络'), findsOneWidget);
    await submit(tester, '保存');
    expect(vm.entriesForCard(network).single.word, 'UDP');
    expect(vm.cardWordCount(vm.defaultCard!.id!), 2);
    expect(find.text('打开'), findsOneWidget);
  });

  testWidgets('从卡片新增已收录的词，留空释义仅增加归属，原进度和时间不变', (tester) async {
    await openPage(
        tester, EditPage(initialCardId: network, prefillWord: ' tcp '));
    expect(find.textContaining('已收录 TCP'), findsOneWidget);
    expect(find.text('计算机网络'), findsOneWidget);
    await submit(tester, '保存');
    expect(vm.entriesForCard(network).single.meaning, tcp.meaning);
    expect(vm.allEntries.single.mastery, 3);
    expect(vm.allEntries.single.updatedAt, tcp.updatedAt);
    expect(vm.cardsForWord(vm.allEntries.single.id!), hasLength(2));
  });

  testWidgets('编辑时取消不会修改归属，确认后可以只保留总词库', (tester) async {
    await openPage(tester, EditPage(entry: vm.allEntries.single));
    await tap(tester, '所属卡片');
    await tester.tap(find.widgetWithText(CheckboxListTile, '计算机网络'));
    await tap(tester, '取消');
    expect(find.text('计算机网络'), findsNothing);
    await tap(tester, '所属卡片');
    await tester.tap(find.widgetWithText(CheckboxListTile, '我的词本'));
    await tap(tester, '确定');
    expect(find.text('仅存总词库'), findsOneWidget);
    await submit(tester, '保存');
    expect(vm.allEntries.single.word, 'TCP');
    expect(vm.cardsForWord(vm.allEntries.single.id!), isEmpty);
  });

  testWidgets('详情页能一次保存多个归属', (tester) async {
    await openPage(tester, DetailPage(entry: vm.allEntries.single));
    await tap(tester, '管理所属卡片');
    await tap(tester, '计算机网络');
    await submit(tester, '确定');
    expect(vm.cardWordCount(network), 1);
    expect(find.text('计算机网络'), findsOneWidget);
  });

  testWidgets('编辑时禁止改成已有单词，纠正后可保留原进度并保存', (tester) async {
    await vm.add(tcp.copyWith(word: 'UDP', meaning: '用户数据报协议'));
    final original = vm.findByWord('TCP')!;
    await openPage(tester, EditPage(entry: original));
    await tester.enterText(find.byType(TextField).first, '  uDp ');
    await tester.pumpAndSettle();
    expect(find.textContaining('已收录 UDP'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, '保存');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextField).first, 'TCP/IP');
    await tester.pumpAndSettle();
    await submit(tester, '保存');
    expect(vm.findByWord('TCP'), isNull);
    expect(vm.findByWord('TCP/IP')!.mastery, 3);
    expect(vm.findByWord('UDP')!.meaning, '用户数据报协议');
    expect(vm.allEntries, hasLength(2));
  });

  testWidgets('从总词库按备注和单词搜索，保留跨搜索勾选，批量提交', (tester) async {
    await vm.add(tcp.copyWith(word: 'UDP', note: '', meaning: '数据报'));
    await openPage(tester, CardDetailPage(cardId: network));
    await tester.tap(find.byTooltip('从总词库添加'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '添加'))
            .onPressed,
        isNull);
    await tester.enterText(find.byType(TextField), '握手');
    await tester.pumpAndSettle();
    expect(find.text('UDP'), findsNothing);
    await tap(tester, 'TCP');
    await tester.enterText(find.byType(TextField), 'uDp');
    await tester.pumpAndSettle();
    await tap(tester, 'UDP');
    await tester.enterText(find.byType(TextField), 'nomatch');
    await tester.pumpAndSettle();
    expect(find.text('没有匹配结果'), findsOneWidget);
    expect(find.text('已选 2'), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsNWidgets(2));
    await submit(tester, '添加');
    expect(vm.cardWordCount(network), 2);
    expect(find.text('已添加 2 个词条'), findsOneWidget);
  });
}
