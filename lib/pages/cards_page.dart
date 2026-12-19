import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/study_card.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';
import '../widgets/card_picker.dart';
import '../widgets/word_card.dart';
import '../widgets/lake_scene.dart';
import '../notebook_theme.dart';
import 'detail_page.dart';
import 'edit_page.dart';
import 'review_page.dart';

/// 卡片管理页：卡片是总词库的视图，同一单词可以属于多张卡片。
class CardsPage extends StatefulWidget {
  const CardsPage({super.key});

  @override
  State<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends State<CardsPage> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _createCard() async {
    final name = await _showNameDialog(context);
    if (name == null || !mounted) return;
    try {
      await context.read<WordProvider>().createCard(name);
      // 新卡片排在末尾，等网格重新布局后再滚动到它的位置。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        final position = _scrollController.position;
        if (position.extentAfter > 0) {
          _scrollController.animateTo(position.maxScrollExtent,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOut);
        }
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(WordProvider.cardErrorMessage(error))),
        );
      }
    }
  }

  Future<void> _renameCard(BuildContext context, StudyCard card) async {
    final name = await _showNameDialog(context, card: card);
    if (name == null || !context.mounted) return;
    try {
      await context.read<WordProvider>().renameCard(card.id!, name);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(WordProvider.cardErrorMessage(error))),
        );
      }
    }
  }

  Future<void> _deleteCard(BuildContext context, StudyCard card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除卡片'),
        content: Text(
          '确定删除「${card.name}」吗？卡片会删除，但其中的单词仍保留在总词库。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<WordProvider>().deleteCard(card.id!);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(WordProvider.cardErrorMessage(error))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WordProvider>();
    final cards = vm.cards;
    final inset = notebookInset(context);
    final padding = MediaQuery.paddingOf(context);
    final left = math.max(inset, padding.left);
    final right = math.max(inset, padding.right);
    final width = MediaQuery.sizeOf(context).width - left - right;
    final scale = MediaQuery.textScalerOf(context);
    const gap = 12.0;
    final minWidth = _CardTile.minWidth(scale);
    final columns = ((width + gap) / (minWidth + gap)).floor().clamp(1, 3);
    final tileWidth = (width - (columns - 1) * gap) / columns;
    final colors = Theme.of(context).colorScheme;
    final create = vm.loading ? null : _createCard;

    return Scaffold(
      appBar: AppBar(
        title: const Text('学习卡片'),
        actions: [
          if (width < 120 + scale.scale(20) * 6)
            IconButton(
              tooltip: '新建卡片',
              icon: const Icon(Icons.add_rounded),
              onPressed: create,
            )
          else
            Padding(
              padding: EdgeInsets.only(right: inset),
              child: Tooltip(
                message: '新建卡片',
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: colors.onPrimaryContainer,
                    backgroundColor: colors.primaryContainer,
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: create,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('新建'),
                ),
              ),
            ),
        ],
      ),
      body: vm.loading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              controller: _scrollController,
              slivers: [
                if (vm.error != null)
                  SliverToBoxAdapter(
                    child: MaterialBanner(
                      content: Text(vm.error!),
                      leading: const Icon(Icons.error_outline),
                      actions: [
                        TextButton(
                            onPressed: vm.clearError, child: const Text('关闭')),
                      ],
                    ),
                  ),
                SliverPadding(
                  padding:
                      EdgeInsets.fromLTRB(left, 12, right, 20 + padding.bottom),
                  sliver: SliverGrid.builder(
                    // 屏幕外增删卡片时也需重新计算网格的滚动范围。
                    key: ValueKey(cards.length),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: gap,
                      mainAxisSpacing: 8,
                      mainAxisExtent: _CardTile.height(scale),
                    ),
                    itemCount: cards.length,
                    itemBuilder: (context, index) {
                      final card = cards[index];
                      return _CardTile(
                        card: card,
                        showCover: tileWidth >= minWidth,
                        count: vm.cardWordCount(card.id!),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    CardDetailPage(cardId: card.id!))),
                        onRename: () => _renameCard(context, card),
                        onDelete: card.isDefault
                            ? null
                            : () => _deleteCard(context, card),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _CardTile extends StatelessWidget {
  final StudyCard card;
  final int count;
  final bool showCover;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback? onDelete;

  const _CardTile({
    required this.card,
    required this.count,
    required this.showCover,
    required this.onTap,
    required this.onRename,
    this.onDelete,
  });

  static const _titleSize = 16.0;
  static const _countSize = 13.0;
  static const _titleHeight = 1.3;
  static const _countHeight = 1.35;

  // 封面、边距和菜单之外，至少留出六个汉字的宽度。空间不足时先收起封面。
  static double minWidth(TextScaler scale) => 152 + scale.scale(_titleSize) * 6;

  static double height(TextScaler scale) => math.max(
      64.0,
      20 +
          scale.scale(_titleSize) * _titleHeight +
          scale.scale(_countSize) * _countHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final subtitle = theme.textTheme.bodySmall?.copyWith(
        fontSize: _countSize,
        height: _countHeight,
        color: colors.onSurfaceVariant);
    return Card(
      semanticContainer: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant, width: .7),
      ),
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            if (showCover) ...[
              const SizedBox(width: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: LakeScene(
                  coverIndex: card.isDefault ? 0 : card.id! - 1,
                  child: const SizedBox(width: 80, height: 44),
                ),
              ),
            ],
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Tooltip(
                    message: card.name,
                    excludeFromSemantics: true,
                    child: Text(card.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: _titleSize,
                            letterSpacing: 0,
                            height: _titleHeight)),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text('$count 个词条',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: subtitle),
                      ),
                      if (card.isDefault) ...[
                        const SizedBox(width: 8),
                        Text('默认',
                            style: subtitle?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colors.primary)),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: '卡片操作',
              icon: Icon(Icons.more_horiz_rounded,
                  color: colors.onSurfaceVariant),
              onSelected: (value) {
                if (value == 'rename') onRename();
                if (value == 'delete') onDelete?.call();
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'rename', child: Text('重命名')),
                if (onDelete != null)
                  const PopupMenuItem(value: 'delete', child: Text('删除卡片')),
              ],
            ),
            const SizedBox(width: 2),
          ],
        ),
      ),
    );
  }
}

Future<String?> _showNameDialog(BuildContext context, {StudyCard? card}) {
  final names = context
      .read<WordProvider>()
      .cards
      .where((item) => item.id != card?.id)
      .map((item) => normalizeWordKey(item.name))
      .toSet();
  final initial = card?.name ?? '';
  var name = initial;
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(builder: (context, setState) {
      final trimmed = name.trim();
      final duplicate = names.contains(normalizeWordKey(trimmed));
      final canSave = trimmed.isNotEmpty && !duplicate && trimmed != initial;
      return AlertDialog(
        scrollable: true,
        title: Text(card == null ? '新建卡片' : '重命名卡片'),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          maxLength: 30,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: '卡片名称',
            hintText: '如计算机网络、雅思核心词',
            errorText: duplicate ? '卡片名称已存在' : null,
          ),
          onChanged: (value) => setState(() => name = value),
          onFieldSubmitted: (value) {
            final text = value.trim();
            if (text.isNotEmpty &&
                text != initial &&
                !names.contains(normalizeWordKey(text))) {
              Navigator.pop(context, text);
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: canSave ? () => Navigator.pop(context, trimmed) : null,
            child: const Text('保存'),
          ),
        ],
      );
    }),
  );
}

/// 单张卡片详情：添加、移除和复习都只影响当前卡片。
class CardDetailPage extends StatelessWidget {
  final int cardId;
  const CardDetailPage({super.key, required this.cardId});

  Future<void> _addExistingWords(BuildContext context, WordProvider vm) async {
    final linked = vm.cardWords[cardId]?.toSet() ?? const <int>{};
    final available =
        vm.allEntries.where((entry) => !linked.contains(entry.id)).toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(vm.allEntries.isEmpty
                ? '总词库还没有词条，可以先添加新词'
                : '总词库中的词条都已加入这张卡片')),
      );
      return;
    }
    final selected = await chooseExistingWords(context, available);
    if (selected == null || selected.isEmpty || !context.mounted) return;
    try {
      await vm.addWordsToCard(cardId, selected);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已添加 ${selected.length} 个词条')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('添加失败，本次选择没有保存，请重试')),
        );
      }
    }
  }

  Future<void> _removeWord(
    BuildContext context,
    WordProvider vm,
    int wordId,
    String word,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('从卡片移除'),
        content: Text('确定把「$word」从这张卡片移除吗？总词库中的词条会保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await vm.removeWordFromCard(cardId, wordId);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('移除失败，请重试')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WordProvider>();
    StudyCard? card;
    for (final item in vm.cards) {
      if (item.id == cardId) card = item;
    }
    if (card == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('卡片详情')),
        body: const Center(child: Text('卡片已被删除')),
      );
    }
    final entries = vm.entriesForCard(cardId);
    final inset = notebookInset(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(card.name),
        actions: [
          IconButton(
            tooltip: '从总词库添加',
            icon: const Icon(Icons.library_add_outlined),
            onPressed: () => _addExistingWords(context, vm),
          ),
          IconButton(
            tooltip: '复习这张卡片',
            icon: const Icon(Icons.play_arrow_rounded),
            onPressed: entries.isEmpty
                ? null
                : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ReviewPage(cardId: cardId),
                      ),
                    ),
          ),
          IconButton(
            tooltip: '添加词条',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => EditPage(initialCardId: cardId),
              ),
            ),
          ),
        ],
      ),
      body: entries.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.style_outlined,
                      size: 56,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '这张卡片还没有词条',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '添加新词，或从总词库已有词条中选择',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EditPage(initialCardId: cardId),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('添加词条'),
                    ),
                    if (vm.allEntries.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => _addExistingWords(context, vm),
                        icon: const Icon(Icons.library_add_outlined),
                        label: const Text('从总词库添加'),
                      ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(
                  inset, 12, inset, 20 + MediaQuery.paddingOf(context).bottom),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                return WordCard(
                  key: ValueKey('card-$cardId-word-${entry.id}'),
                  entry: entry,
                  first: index == 0,
                  last: index == entries.length - 1,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DetailPage(entry: entry),
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: '从卡片移除',
                    icon: Icon(Icons.remove_circle_outline_rounded,
                        size: 20, color: theme.colorScheme.outline),
                    onPressed: () => _removeWord(
                      context,
                      vm,
                      entry.id!,
                      entry.word,
                    ),
                  ),
                );
              },
            ),
    );
  }
}
