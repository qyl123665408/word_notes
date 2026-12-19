import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:word_notes/data/database_helper.dart';
import 'package:word_notes/data/local_repository.dart';
import 'package:word_notes/models/word_entry.dart';
import 'package:word_notes/notebook_theme.dart';
import 'package:word_notes/pages/cards_page.dart';
import 'package:word_notes/pages/edit_page.dart';
import 'package:word_notes/pages/home_page.dart';
import 'package:word_notes/pages/review_page.dart';
import 'package:word_notes/pages/stats_page.dart';
import 'package:word_notes/providers/word_provider.dart';
import 'package:word_notes/widgets/lake_scene.dart';
import 'package:word_notes/widgets/word_card.dart';

void main() {
  late DatabaseHelper db;
  late WordProvider vm;
  const tablet = Size(640, 1024);
  const phone = Size(320, 680);

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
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

  Future<void> show(
    WidgetTester tester,
    Widget page, {
    Size size = tablet,
    Brightness brightness = Brightness.light,
    double scale = 1,
    FakeViewPadding padding = const FakeViewPadding(top: 39, bottom: 48),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = padding;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: vm,
      child: MaterialApp(
        theme: notebookTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: page,
      ),
    ));
    await tester.pumpAndSettle();
  }

  WordEntry entry(String word, {int mastery = 0, String tag = ''}) => WordEntry(
        word: word,
        meaning: '不期而遇的好运',
        example: 'A chance encounter.',
        tag: tag,
        mastery: mastery,
        createdAt: '2026-12-01T00:00:00.000',
        updatedAt: '2026-12-02T00:00:00.000',
      );

  testWidgets('平板首屏保留十二条完整记录，置顶栏切换分类后从首条结果开始', (tester) async {
    for (int i = 0; i < 60; i++) {
      await vm.add(entry('word-$i', tag: i.isEven ? '日常' : '旅行'));
    }
    await show(tester, const HomePage());
    final rows = find.byType(WordCard);
    expect(tester.getSize(rows.first).height, lessThanOrEqualTo(52));
    expect(tester.getRect(rows.at(11)).bottom,
        lessThanOrEqualTo(tablet.height - 48));
    await tester.drag(rows.at(9), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('添加词条').hitTestable(), findsOneWidget);
    expect(find.text('日常').hitTestable(), findsOneWidget);
    expect(find.text('开始复习').hitTestable(), findsNothing);

    await tester.tap(find.text('日常'));
    await tester.pumpAndSettle();
    expect(vm.entries.length, 30);
    expect(find.text('word-58').hitTestable(), findsOneWidget);
    expect(tester.getRect(rows.first).top,
        greaterThanOrEqualTo(tester.getRect(find.text('日常')).bottom));
    expect(find.text('开始复习').hitTestable(), findsNothing);
    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    expect(find.text('word-59').hitTestable(), findsOneWidget);
  });

  testWidgets('横向分类栏点边缘标签后能看到完整标签，取消筛选后回到全部', (tester) async {
    for (int i = 0; i < 9; i++) {
      await vm.add(entry('word-$i', tag: '分类$i'));
    }
    await show(tester, const HomePage(), size: phone);
    final strip = find.byType(ListView);
    await tester.drag(strip, const Offset(-220, 0));
    await tester.pumpAndSettle();
    final bounds = tester.getRect(strip);
    // 点最右侧可见标签，筛选后它还需容纳结果数量。
    final visible = find.textContaining('分类').hitTestable();
    final label = tester.widget<Text>(visible.last).data!;
    await tester.tap(visible.last);
    await tester.pumpAndSettle();
    expect(vm.selectedTag, label);
    expect(vm.entries.length, 1);
    expect(tester.getRect(find.text(label)).left,
        greaterThanOrEqualTo(bounds.left));
    expect(tester.getRect(find.text(label)).right,
        lessThanOrEqualTo(bounds.right));
    expect(find.text('1').hitTestable(), findsOneWidget);
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    expect(vm.selectedTag, isNull);
    expect(find.text('全部').hitTestable(), findsOneWidget);
  });

  testWidgets('横屏将复习入口和进度并排，竖屏恢复到进度下方', (tester) async {
    await vm.add(entry('one'));
    await show(tester, const HomePage(), size: const Size(1024, 640));
    final start = find.text('开始复习');
    final pending = find.text('待复习 1');
    expect(
        tester.getRect(start).left, greaterThan(tester.getRect(pending).right));
    final landscapeY = tester.getTopLeft(find.byType(WordCard)).dy;
    tester.view.physicalSize = tablet;
    await tester.pumpAndSettle();
    expect(
        tester.getRect(start).top, greaterThan(tester.getRect(pending).bottom));
    expect(
        tester.getTopLeft(find.byType(WordCard)).dy, greaterThan(landscapeY));
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.byType(ReviewPage), findsOneWidget);
  });

  testWidgets('空词本只有一个添加入口，窄屏大字也能进入编辑页', (tester) async {
    await show(tester, const HomePage(), size: phone, scale: 1.8);
    expect(find.text('开始复习'), findsNothing);
    final add = find.text('添加词条');
    expect(add, findsOneWidget);
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.byType(EditPage), findsOneWidget);
  });

  testWidgets('学习卡片在平板上并排，缩到手机宽度后改为单列并保留菜单', (tester) async {
    await vm.createCard('旅行英语');
    await show(tester, const CardsPage());
    final first = find.text(vm.defaultCard!.name);
    final second = find.text('旅行英语');
    expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
    expect(
        tester.getTopRight(first).dx, lessThan(tester.getTopLeft(second).dx));
    tester.view.physicalSize = phone;
    await tester.pumpAndSettle();
    expect(
        tester.getBottomLeft(first).dy, lessThan(tester.getTopLeft(second).dy));
    expect(tester.getTopLeft(first).dx, tester.getTopLeft(second).dx);
    await tester.tap(find.byTooltip('卡片操作').at(1));
    await tester.pumpAndSettle();
    expect(find.text('重命名'), findsOneWidget);
    expect(find.text('删除卡片'), findsOneWidget);
  });

  testWidgets('紧凑卡片首屏在手机显示十张，平板竖屏显示二十四张，横屏分三列', (tester) async {
    const title = '雅思核心词汇';
    await vm.createCard(title);
    for (int i = 3; i <= 32; i++) {
      await vm.createCard('卡片$i');
    }
    const mobile = Size(390, 844);
    await show(tester, const CardsPage(),
        size: mobile, padding: const FakeViewPadding(top: 24, bottom: 20));
    final tiles = find.byType(Card);
    expect(tester.getSize(tiles.first).height, lessThanOrEqualTo(64));
    expect(tester.getRect(tiles.at(9)).bottom,
        lessThanOrEqualTo(mobile.height - 20));
    expect(find.text('卡片10').hitTestable(), findsOneWidget);
    expect(
        tester.getSize(find.byType(PopupMenuButton<String>).first).shortestSide,
        greaterThanOrEqualTo(48));

    tester.view.physicalSize = const Size(540, 760);
    await tester.pumpAndSettle();
    expect(tester.getRect(tiles.at(1)).top, tester.getRect(tiles.first).top);
    expect(
        tester
            .renderObject<RenderParagraph>(find.text(title))
            .didExceedMaxLines,
        isFalse);

    tester.view.physicalSize = tablet;
    tester.view.padding = const FakeViewPadding(top: 39, bottom: 48);
    await tester.pumpAndSettle();
    expect(tester.getRect(tiles.at(23)).bottom,
        lessThanOrEqualTo(tablet.height - 48));
    expect(find.text('卡片24').hitTestable(), findsOneWidget);
    expect(tester.getRect(tiles.at(2)).top,
        greaterThan(tester.getRect(tiles.first).bottom));

    tester.view.physicalSize = const Size(1024, 640);
    await tester.pumpAndSettle();
    expect(tester.getRect(tiles.at(2)).top, tester.getRect(tiles.first).top);
    expect(tester.getRect(tiles.at(3)).top,
        greaterThan(tester.getRect(tiles.first).bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('新建入口固定在顶栏，保存后显示末尾新卡并可直接进入', (tester) async {
    for (int i = 0; i < 32; i++) {
      await vm.createCard('卡片$i');
    }
    await show(tester, const CardsPage(), size: phone);
    final add = find.byTooltip('新建卡片');
    expect(find.descendant(of: find.byType(AppBar), matching: add),
        findsOneWidget);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '新建的旅行卡');
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(vm.cards.last.name, '新建的旅行卡');
    final created = find.text('新建的旅行卡');
    expect(created.hitTestable(), findsOneWidget);
    expect(find.text('新建卡片'), findsNothing);
    expect(add.hitTestable(), findsOneWidget);
    expect(tester.getRect(find.byType(Card).last).bottom,
        lessThanOrEqualTo(phone.height - 48));
    await tester.tap(created);
    await tester.pumpAndSettle();
    expect(tester.widget<CardDetailPage>(find.byType(CardDetailPage)).cardId,
        vm.cards.last.id);
    expect(find.text('这张卡片还没有词条'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(created.hitTestable(), findsOneWidget);
  });

  testWidgets('窄屏两倍字号收起封面，长按看全名，默认卡片不可删除', (tester) async {
    const name = '长卡名用于测试极窄屏幕上的文字省略和长按查看功能';
    await vm.createCard(name);
    await show(tester, const CardsPage(),
        size: phone, scale: 2, brightness: Brightness.dark);
    expect(find.byType(Card), findsNWidgets(2));
    expect(find.byType(LakeScene), findsNothing);
    expect(find.byTooltip('新建卡片').hitTestable(), findsOneWidget);
    expect(find.text('默认'), findsOneWidget);
    expect(tester.getSize(find.byType(Card).first).height, greaterThan(64));
    expect(
        tester.widget<Text>(find.text(name)).overflow, TextOverflow.ellipsis);
    await tester.longPress(find.text(name));
    await tester.pumpAndSettle();
    expect(find.text(name, findRichText: true), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    // 在图标外沿点击也应打开菜单，不能误入卡片详情。
    await tester.tapAt(
        tester.getCenter(find.byTooltip('卡片操作').first) + const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(find.text('重命名'), findsOneWidget);
    expect(find.text('删除卡片'), findsNothing);
    expect(find.byType(CardDetailPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('缩略图打开对应卡片，返回后更新词条数，删除卡片保留词条', (tester) async {
    final card = await vm.createCard('旅行');
    await vm.add(entry('lake'), cardIds: {card.id!});
    await show(tester, const CardsPage());
    expect(find.text('1 个词条'), findsOneWidget);
    await tester.tap(find.byType(LakeScene).last);
    await tester.pumpAndSettle();
    expect(find.text('lake'), findsOneWidget);
    await vm.add(entry('mountain'), cardIds: {card.id!});
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('2 个词条'), findsOneWidget);
    await tester.tap(find.byTooltip('卡片操作').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除卡片'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('旅行'), findsNothing);
    expect(find.byType(Card), findsOneWidget);
    expect(vm.allEntries, hasLength(2));
  });

  testWidgets('深色大字复习支持长词滚动、翻面、评分和完成状态', (tester) async {
    const word = 'antidisestablishmentarianism';
    await vm.add(entry(word, mastery: 4));
    await show(tester, const ReviewPage(),
        size: phone, scale: 1.8, brightness: Brightness.dark);
    final hint = find.text('点卡片看意思');
    await tester.ensureVisible(hint);
    await tester.pumpAndSettle();
    await tester.tap(hint);
    await tester.pumpAndSettle();
    expect(find.text('不期而遇的好运'), findsOneWidget);
    expect(find.text('A chance encounter.'), findsOneWidget);
    final again = find.text('再学一遍');
    final done = find.text('已掌握');
    expect(tester.getCenter(again).dy, closeTo(tester.getCenter(done).dy, 1));
    expect(again.hitTestable(), findsOneWidget);
    await tester.tap(done);
    await tester.pumpAndSettle();
    expect(vm.findByWord(word)!.mastery, 5);
    expect(find.text('全部掌握啦！'), findsOneWidget);
  });

  testWidgets('统计页在窄屏大字下根据总词库更新，不受首页筛选影响', (tester) async {
    await show(tester, const StatsPage(), size: phone, scale: 1.8);
    expect(find.text('还没有学习数据'), findsOneWidget);
    await vm.add(entry('learn', tag: '日常'));
    await vm.add(entry('journey', mastery: 5, tag: '旅行'));
    vm.filterTag('日常');
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('2.5'), findsOneWidget);
    expect(find.text('待复习'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('旅行'), 200);
    await tester.pumpAndSettle();
    expect(find.text('旅行').hitTestable(), findsOneWidget);
  });
}
