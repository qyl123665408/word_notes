import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderSliver;
import 'package:provider/provider.dart';
import '../providers/word_provider.dart';
import '../services/update_service.dart';
import '../widgets/update_dialog.dart';
import '../widgets/word_card.dart';
import '../widgets/lake_scene.dart';
import '../notebook_theme.dart';
import 'edit_page.dart';
import 'detail_page.dart';
import 'review_page.dart';
import 'stats_page.dart';
import 'browser_page.dart';
import 'settings_page.dart';
import 'cards_page.dart';
import 'ai_chat_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _searchCtrl = TextEditingController();
  final _listCtrl = ScrollController();
  bool _checkingUpdate = false;

  @override
  void initState() {
    super.initState();
    if (!UpdateService.isPreview) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
    }
  }

  Future<void> _checkForUpdate() async {
    if (_checkingUpdate) return;
    _checkingUpdate = true;
    try {
      final info = await UpdateService.fetchLatest();
      final currentCode = await UpdateService.currentVersionCode();
      if (!mounted || !info.isNewerThan(currentCode)) return;
      if (await UpdateService.wasPrompted(info.tag)) return;
      if (!mounted) return;
      await showAppUpdateDialog(context, info);
    } catch (_) {
      // 自动检查更新失败时保持安静，用户仍可在设置页手动重试。
    } finally {
      _checkingUpdate = false;
    }
  }

  Future<void> _addWord(WordProvider vm, {bool fromSearch = false}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditPage(prefillWord: fromSearch ? vm.keyword : null),
      ),
    );
    if (!mounted || saved != true) return;
    // 新词可能不满足原分类或关键词，保存后应能直接看到它。
    _searchCtrl.clear();
    vm.search('');
    vm.filterTag(null);
    if (_listCtrl.hasClients) _listCtrl.jumpTo(0);
  }

  @override
  void dispose() {
    _listCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WordProvider>();
    final entries = vm.entries;
    final all = vm.allEntries;
    final hasEntries = all.isNotEmpty;
    final addSearch = entries.isEmpty && vm.keyword.isNotEmpty;
    final mastered = all.where((entry) => entry.mastery >= 5).length;
    final colors = Theme.of(context).colorScheme;
    final inset = notebookInset(context);
    final stripHeight = 38 + MediaQuery.textScalerOf(context).scale(20);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: inset,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (MediaQuery.sizeOf(context).width >= 360) ...[
                const BookMark(),
                const SizedBox(width: 9),
              ],
              const Text('我的词本',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              if (UpdateService.isPreview) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text('预览',
                      style: TextStyle(
                          color: colors.onSecondaryContainer,
                          fontSize: 11,
                          fontWeight: FontWeight.w600)),
                ),
              ],
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome_outlined),
            tooltip: 'AI 学习助手',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AiChatPage()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.style_outlined),
            tooltip: '学习卡片',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CardsPage()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.bar_chart_rounded),
            tooltip: '学习统计',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StatsPage()),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: '更多功能',
            onSelected: (value) {
              if (value == 'browser') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const BrowserPage()),
                );
              }
              if (value == 'settings') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsPage()),
                );
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'browser',
                child: ListTile(
                  leading: Icon(Icons.public_rounded),
                  title: Text('网页取词'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  leading: Icon(Icons.settings_rounded),
                  title: Text('设置'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
          SizedBox(width: inset - 10),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: vm.load,
        child: CustomScrollView(
          controller: _listCtrl,
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            if (hasEntries)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 6, inset, 0),
                sliver: SliverToBoxAdapter(
                  child: _ReviewSummary(
                    mastered: mastered,
                    total: all.length,
                    enabled: !vm.loading,
                    onStart: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ReviewPage()),
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, 12, inset, 2),
              sliver: SliverToBoxAdapter(
                child: TextField(
                  controller: _searchCtrl,
                  style: const TextStyle(fontSize: 15),
                  // 给标签、列表标题和第一条搜索结果留出键盘上方的空间。
                  scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 152),
                  onChanged: vm.search,
                  decoration: InputDecoration(
                    hintText: '搜索单词、意思或备注',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        vertical: 12, horizontal: 16),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: vm.keyword.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清空搜索',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _searchCtrl.clear();
                              vm.search('');
                            },
                          ),
                  ),
                ),
              ),
            ),
            if (vm.error != null)
              SliverToBoxAdapter(
                child: MaterialBanner(
                  content: Text(vm.error!),
                  leading: const Icon(Icons.error_outline),
                  actions: [
                    TextButton(
                      onPressed: vm.clearError,
                      child: const Text('关闭'),
                    ),
                    TextButton(
                      onPressed: vm.load,
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ),
            if (hasEntries || addSearch)
              SliverAppBar(
                primary: false,
                pinned: true,
                automaticallyImplyLeading: false,
                excludeHeaderSemantics: true,
                toolbarHeight: stripHeight,
                titleSpacing: inset,
                title: Row(
                  children: [
                    Expanded(
                        child: SizedBox(
                            height: stripHeight,
                            child: _TagStrip(vm: vm, count: entries.length))),
                    const SizedBox(width: 6),
                    if (!vm.loading)
                      _AddWordButton(
                        fromSearch: addSearch,
                        onPressed: () => _addWord(vm, fromSearch: addSearch),
                      ),
                  ],
                ),
              ),
            if (vm.loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (entries.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyState(
                  filtered: hasEntries || addSearch,
                  onAdd: () => _addWord(vm),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  inset,
                  0,
                  inset,
                  20 + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, index) {
                      final entry = entries[index];
                      return WordCard(
                        key: ValueKey('word-${entry.id}'),
                        entry: entry,
                        first: index == 0,
                        last: index == entries.length - 1,
                        onTap: () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DetailPage(entry: entry),
                            ),
                          );
                        },
                      );
                    },
                    childCount: entries.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TagStrip extends StatelessWidget {
  final WordProvider vm;
  final int count;
  const _TagStrip({required this.vm, required this.count});

  void _select(BuildContext context, String? tag) {
    // 已滚到列表中部时，切换分类从新结果的第一条开始，保留置顶栏。
    final list = Scrollable.of(context).position;
    final header = context.findAncestorRenderObjectOfType<RenderSliver>()!;
    final start = header.constraints.precedingScrollExtent;
    if (list.pixels > start) list.jumpTo(start);
    vm.filterTag(tag);
  }

  @override
  Widget build(BuildContext context) {
    final tags = vm.tags;
    final selected = vm.selectedTag;
    if (tags.isEmpty) {
      return Text('全部词条  $count',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700));
    }
    return LayoutBuilder(builder: (context, constraints) {
      return ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: tags.length + 1,
        itemBuilder: (_, index) {
          final tag = index == 0 ? null : tags[index - 1];
          final active = tag == selected;
          final next = active ? null : tag;
          final showCount = constraints.maxWidth > 310 ||
              vm.keyword.isNotEmpty ||
              selected != null;
          return _TagButton(
            label: tag ?? '全部',
            active: active,
            count: active && showCount ? count : null,
            maxWidth: constraints.maxWidth,
            reset: next == null,
            onPressed: () => _select(context, next),
          );
        },
      );
    });
  }
}

class _TagButton extends StatelessWidget {
  final String label;
  final bool active;
  final int? count;
  final double maxWidth;
  final bool reset;
  final VoidCallback onPressed;

  const _TagButton({
    required this.label,
    required this.active,
    required this.count,
    required this.maxWidth,
    required this.reset,
    required this.onPressed,
  });

  void _tap(BuildContext context) {
    onPressed();
    // 在加入结果数后定位这个标签，避免边缘标签被横向视口截断。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final position = Scrollable.of(context).position;
      if (reset) {
        position.jumpTo(position.minScrollExtent);
        return;
      }
      final target = context.findRenderObject()!;
      position.ensureVisible(target,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
      position.ensureVisible(target,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: active,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _tap(context),
        child: Container(
          constraints: BoxConstraints(
              minWidth: 48, maxWidth: maxWidth.clamp(48.0, 300.0)),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 7),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                      child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      color: active ? colors.primary : colors.onSurfaceVariant,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  )),
                  if (count != null) ...[
                    const SizedBox(width: 5),
                    Text('$count',
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        )),
                  ],
                ],
              ),
              const SizedBox(height: 5),
              AnimatedContainer(
                duration: const Duration(milliseconds: 170),
                curve: Curves.easeOut,
                width: active ? 18 : 0,
                height: 3,
                decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(4)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddWordButton extends StatelessWidget {
  final bool fromSearch;
  final VoidCallback onPressed;

  const _AddWordButton({required this.fromSearch, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final label = fromSearch ? '把搜索词存为词条' : '添加词条';
    final scale = MediaQuery.textScalerOf(context);
    final buttonWidth = scale.scale(15) * label.length + 62;
    if (MediaQuery.sizeOf(context).width - buttonWidth <
        (fromSearch ? 128 : 212)) {
      return IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: const Icon(Icons.add_rounded),
      );
    }
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 34),
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
        textStyle: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      icon: const Icon(Icons.add_rounded, size: 20),
      label: Text(label),
    );
  }
}

class _ReviewSummary extends StatelessWidget {
  final int mastered;
  final int total;
  final bool enabled;
  final VoidCallback onStart;

  const _ReviewSummary({
    required this.mastered,
    required this.total,
    required this.enabled,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final scale = MediaQuery.textScalerOf(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 560 && scale.scale(16) < 24;
    final horizontal = wide && size.height < 720 && size.width > size.height;
    final compact = size.width < scale.scale(16) * 16;
    final figures = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '待复习 ${total - mastered}',
          style: TextStyle(
            color: colors.onSurface,
            fontSize: wide && !horizontal ? 24 : 21,
            height: 1.3,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '已掌握 $mastered / $total',
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (wide && (!horizontal || size.width >= 840))
              SizedBox(
                width: 88,
                child: LinearProgressIndicator(
                  value: mastered / total,
                  minHeight: 5,
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(6),
                  backgroundColor: colors.primary.withOpacity(.14),
                ),
              ),
          ],
        ),
      ],
    );
    return Semantics(
      container: true,
      label: '学习概览',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: LakeScene(
          textWidth: (horizontal ? 200 : 20) +
              scale.scale(21) *
                  (4.8 + (total.toString().length - 2).clamp(0, 6) * .7),
          child: Container(
            width: double.infinity,
            padding: horizontal
                ? const EdgeInsets.symmetric(horizontal: 22, vertical: 11)
                : EdgeInsets.fromLTRB(
                    wide ? 24 : 18, wide ? 16 : 12, 16, wide ? 10 : 6),
            child: Flex(
              direction: horizontal ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: horizontal
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (horizontal) Flexible(child: figures) else figures,
                if (horizontal)
                  const SizedBox(width: 24)
                else
                  const SizedBox(height: 6),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: const StadiumBorder(),
                    textStyle: theme.textTheme.labelLarge
                        ?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  iconAlignment: IconAlignment.end,
                  onPressed: enabled ? onStart : null,
                  icon: Icon(Icons.arrow_forward_rounded,
                      size: compact ? 16 : 18),
                  label: const Text('开始复习'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool filtered;
  final VoidCallback onAdd;

  const _EmptyState({
    required this.filtered,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 100),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (filtered)
            Icon(Icons.search_off_rounded, size: 48, color: colors.primary)
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(24)),
                child: LakeScene(
                  coverIndex: 0,
                  child: AspectRatio(aspectRatio: 2.6),
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            filtered ? '未找到词条' : '记下第一个词',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            filtered ? '试试其他关键词或分类' : '遇到不认识的词，随手记下来',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          if (!filtered) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('添加词条'),
            ),
          ],
        ],
      ),
    );
  }
}
