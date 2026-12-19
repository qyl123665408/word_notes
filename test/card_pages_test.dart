import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:word_notes/widgets/word_card.dart';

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

  testWidgets('首页纵向空间留给词条，滚动后仍可添加，返回时位置不变', (tester) async {
    screen(tester, const Size(390, 844));
    for (var i = 0; i < 20; i++) {
      await vm.add(tcp.copyWith(
        word: 'protocol $i',
        meaning: '第 $i 条释义\n更多释义' * 5,
        tag: '网络',
      ));
    }
    await openPage(tester, const HomePage());
    final rows = find.byType(WordCard);
    expect(tester.getSize(rows.first).height, lessThanOrEqualTo(68));
    expect(tester.getRect(rows.at(6)).bottom, lessThanOrEqualTo(844));
    expect(find.byType(FloatingActionButton), findsNothing);
    await tester.drag(
        find.byType(CustomScrollView).first, const Offset(0, -510));
    await tester.pumpAndSettle();
    expect(find.text('添加词条').hitTestable(), findsOneWidget);
    final visible = rows.hitTestable().at(1);
    final top = tester.getTopLeft(visible).dy;
    final word = tester.widget<WordCard>(visible).entry.word;
    await tester.tap(visible);
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsOneWidget);
    expect(find.text(word), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(visible).dy, closeTo(top, 0.1));
    expect(tester.widget<WordCard>(visible).entry.word, word);
    await tap(tester, '添加词条');
    expect(find.byType(EditPage), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'gateway');
    await tester.enterText(find.byType(TextField).at(1), '网关');
    await submit(tester, '保存');
    expect(find.text('gateway').hitTestable(), findsOneWidget);
  });

  testWidgets('紧凑摘要只占两行，点开能读完整单词、释义、例句与备注', (tester) async {
    screen(tester, const Size(320, 640));
    final entry = vm.allEntries.single.copyWith(
      word: 'a very long expression with many words',
      meaning: '很长的第一条释义，包含多处解释与说明\n第二条释义不能丢失',
      example: 'A long example with context.',
      note: '完整备注',
      tag: '长分类名称' * 8,
    );
    await vm.updateEntry(entry);
    await openPage(tester, const HomePage());
    final row = find.byType(WordCard);
    expect(tester.getSize(row).height, lessThanOrEqualTo(68));
    expect(find.text(entry.example), findsNothing);
    expect(find.text(entry.note), findsNothing);
    expect(find.textContaining('第二条释义'), findsNothing);
    expect(tester.widget<Text>(find.text(entry.word)).maxLines, 1);
    expect(tester.widget<Text>(find.textContaining('第一条释义')).maxLines, 1);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('词条详情'), findsOneWidget);
    for (final full in [
      entry.word,
      entry.meaning,
      entry.note,
      entry.example,
      entry.tag
    ]) {
      await tester.ensureVisible(find.text(full));
      expect(tester.widget<Text>(find.text(full)).maxLines, isNull);
    }
    expect(find.text('掌握程度 3/5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('学习卡片与首页共用紧凑词条，点移除不会进入详情也不会删词', (tester) async {
    screen(tester, const Size(320, 640));
    await openPage(tester, CardDetailPage(cardId: vm.defaultCard!.id!));
    final row = find.byType(WordCard);
    expect(tester.getSize(row).height, lessThanOrEqualTo(68));
    expect(find.byTooltip('播放美式发音').hitTestable(), findsOneWidget);
    await tester.tap(find.text('TCP'));
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsOneWidget);
    expect(find.text('三次握手'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('从卡片移除'));
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsNothing);
    await tap(tester, '移除');
    expect(vm.allEntries.single.word, 'TCP');
    expect(row, findsNothing);
  });

  testWidgets('平板宽度让单词和释义并排，并保持发音按钮的触控面积', (tester) async {
    screen(tester, const Size(800, 1080));
    await openPage(tester, const HomePage());
    expect(tester.getSize(find.byType(WordCard)).height, lessThanOrEqualTo(56));
    expect(tester.getCenter(find.text('TCP')).dy,
        closeTo(tester.getCenter(find.text(tcp.meaning)).dy, 2));
    final voice = find.ancestor(
      of: find.byTooltip('播放美式发音'),
      matching: find.byType(IconButton),
    );
    expect(tester.getSize(voice).shortestSide, greaterThanOrEqualTo(48));
  });

  testWidgets('点发音按钮边缘也能单独朗读，不跳转到详情', (tester) async {
    screen(tester, const Size(320, 640));
    final spoken = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (call) async {
        if (call.method == 'getVoices') return <dynamic>[];
        if (call.method == 'speak') spoken.add(call.arguments as String);
        return 1;
      },
    );
    await openPage(tester, const HomePage());
    final center = tester.getCenter(find.byTooltip('播放美式发音'));
    await tester.tapAt(center + const Offset(-21, 0));
    await tester.pumpAndSettle();
    expect(spoken, ['TCP']);
    expect(find.byType(DetailPage), findsNothing);
    await tester.tapAt(center + const Offset(-28, 0));
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsOneWidget);
    expect(spoken, ['TCP']);
  });

  testWidgets('按备注找到词条再返回，保留标签和关键词且键盘不重新弹出', (tester) async {
    screen(tester, const Size(360, 740));
    await vm.updateEntry(vm.allEntries.single.copyWith(tag: '协议'));
    await vm
        .add(tcp.copyWith(word: 'DNS', meaning: '域名系统', note: '', tag: '协议'));
    await openPage(tester, const HomePage());
    await tap(tester, '协议');
    await tester.enterText(find.byType(TextField), '三次握手');
    await tester.pumpAndSettle();
    expect(find.text('DNS'), findsNothing);
    await tester.tap(find.byType(WordCard));
    await tester.pumpAndSettle();
    expect(find.text('三次握手'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(vm.selectedTag, '协议');
    expect(vm.keyword, '三次握手');
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('TCP'), findsOneWidget);
    expect(find.text('DNS'), findsNothing);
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

  testWidgets('窄屏弹出键盘后第一条搜索结果完整可见', (tester) async {
    screen(tester, const Size(320, 640));
    tester.view.padding = const FakeViewPadding(top: 24);
    await vm.updateEntry(vm.allEntries.single.copyWith(tag: '网络'));
    await openPage(tester, const HomePage());
    await tester.showKeyboard(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'tcp');
    await tester.pumpAndSettle();
    final first = tester.getRect(find.byType(WordCard));
    expect(first.bottom, lessThanOrEqualTo(340));
    expect(first.top,
        greaterThanOrEqualTo(tester.getRect(find.byType(TextField)).bottom));
    await tester.tap(find.text('TCP'));
    await tester.pumpAndSettle();
    expect(find.byType(DetailPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('手机放大字体时摘要行自适应高度，详情可读完整标签与卡片名', (tester) async {
    screen(tester, const Size(320, 680));
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final entry = vm.allEntries.single.copyWith(tag: '协议分类' * 6);
    final card = await vm.createCard('计算机网络通信' * 4);
    await vm.updateEntry(entry);
    await vm.setCardsForWord(entry.id!, {card.id!});
    await openPage(tester, const HomePage());
    expect(tester.getSize(find.byType(WordCard)).height, greaterThan(60));
    expect(find.text('3/5').hitTestable(), findsOneWidget);
    await tester.tap(find.text('TCP'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(card.name));
    expect(tester.getSize(find.text(card.name)).height, greaterThan(48));
    expect(tester.getSize(find.text(entry.tag)).height, greaterThan(48));
    expect(tester.takeException(), isNull);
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
