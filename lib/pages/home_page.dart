import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/word_provider.dart';
import '../services/update_service.dart';
import '../widgets/update_dialog.dart';
import '../widgets/word_card.dart';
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

  Future<void> _addFromSearch(WordProvider vm) async {
    FocusScope.of(context).unfocus();
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => EditPage(prefillWord: vm.keyword)),
    );
    if (!mounted || saved != true) return;
    // 新词可能不满足原分类或关键词，保存后应能直接看到它。
    _searchCtrl.clear();
    vm.search('');
    vm.filterTag(null);
  }

  @override
  void dispose() {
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
    final pending = all.where((entry) => entry.mastery < 5).length;
    final mastered = all.where((entry) => entry.mastery >= 5).length;
    final progress = all.isEmpty ? 0.0 : mastered / all.length;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(UpdateService.isPreview ? '我的词本 · 预览' : '我的词本'),
        actions: [
          IconButton.filledTonal(
            icon: const Icon(Icons.auto_awesome_outlined),
            tooltip: 'AI 学习助手',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AiChatPage()),
            ),
          ),
          IconButton.filledTonal(
            icon: const Icon(Icons.style_rounded),
            tooltip: '学习卡片',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CardsPage()),
            ),
          ),
          IconButton.filledTonal(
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
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: vm.load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverToBoxAdapter(
                child: _ReviewSummary(
                  pending: pending,
                  mastered: mastered,
                  total: all.length,
                  progress: progress,
                  enabled: hasEntries && !vm.loading,
                  onStart: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ReviewPage()),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              sliver: SliverToBoxAdapter(
                child: TextField(
                  controller: _searchCtrl,
                  // 键盘打开时，让搜索结果行的录入按钮也保持可见。
                  scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 128),
                  onChanged: vm.search,
                  decoration: InputDecoration(
                    hintText: '搜索单词、意思或备注',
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
            SliverToBoxAdapter(
              child: SizedBox(
                height: 52,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  itemCount: vm.tags.length + 1,
                  itemBuilder: (_, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: const Text('全部'),
                          avatar: const Icon(Icons.check_rounded, size: 16),
                          selected: vm.selectedTag == null,
                          onSelected: (_) => vm.filterTag(null),
                        ),
                      );
                    }
                    final tag = vm.tags[index - 1];
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: ConstrainedBox(
                          constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .65),
                          child: Text(tag,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        selected: vm.selectedTag == tag,
                        onSelected: (_) => vm.filterTag(
                          vm.selectedTag == tag ? null : tag,
                        ),
                      ),
                    );
                  },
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
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              vm.selectedTag == null
                                  ? '全部词条'
                                  : '# ${vm.selectedTag}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${entries.length}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (addSearch && !vm.loading)
                      FilledButton.tonalIcon(
                        onPressed: () => _addFromSearch(vm),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('把搜索词存为词条'),
                      )
                    else if (entries.isNotEmpty)
                      Text(
                        '最近更新',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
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
                  onAdd: () => _addFromSearch(vm),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, index) {
                      final entry = entries[index];
                      return WordCard(
                        key: ValueKey('word-${entry.id}'),
                        entry: entry,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DetailPage(entry: entry),
                          ),
                        ),
                      );
                    },
                    childCount: entries.length,
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: vm.loading || entries.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EditPage()),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('添加词条'),
            ),
    );
  }
}

class _ReviewSummary extends StatelessWidget {
  final int pending;
  final int mastered;
  final int total;
  final double progress;
  final bool enabled;
  final VoidCallback onStart;

  const _ReviewSummary({
    required this.pending,
    required this.mastered,
    required this.total,
    required this.progress,
    required this.enabled,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_stories_outlined,
                color: colors.onPrimaryContainer,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                '学习概览',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '本地保存',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onPrimaryContainer.withOpacity(0.75),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$pending',
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '个词条待复习',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: enabled ? onStart : null,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('开始复习'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: colors.onPrimaryContainer.withOpacity(0.14),
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '已掌握 $mastered / $total',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onPrimaryContainer,
            ),
          ),
        ],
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
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Icon(
              filtered ? Icons.search_off_rounded : Icons.menu_book_rounded,
              size: 40,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            filtered ? '没有找到匹配的词条' : '从第一个词开始',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            filtered ? '试试其他关键词，或切换到“全部”标签' : '遇到不认识的词，随手记下来',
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
