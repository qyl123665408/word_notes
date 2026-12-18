import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/study_card.dart';
import '../providers/word_provider.dart';
import '../widgets/word_card.dart';
import 'detail_page.dart';
import 'edit_page.dart';
import 'review_page.dart';

/// 卡片管理页：卡片是总词库的视图，同一单词可以属于多张卡片。
class CardsPage extends StatelessWidget {
  const CardsPage({super.key});

  Future<void> _createCard(BuildContext context) async {
    final name = await _showNameDialog(context);
    if (name == null || !context.mounted) return;
    try {
      await context.read<WordProvider>().createCard(name);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(error))),
        );
      }
    }
  }

  Future<void> _renameCard(BuildContext context, StudyCard card) async {
    final name = await _showNameDialog(context, initial: card.name);
    if (name == null || !context.mounted) return;
    try {
      await context.read<WordProvider>().renameCard(card.id!, name);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(error))),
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
          SnackBar(content: Text(_friendlyError(error))),
        );
      }
    }
  }

  String _friendlyError(Object error) {
    final text = error.toString().replaceFirst('Exception: ', '');
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WordProvider>();
    final theme = Theme.of(context);
    final cards = vm.cards;

    return Scaffold(
      appBar: AppBar(
        title: const Text('学习卡片'),
        actions: [
          IconButton(
            tooltip: '新建卡片',
            icon: const Icon(Icons.add_rounded),
            onPressed: vm.loading ? null : () => _createCard(context),
          ),
        ],
      ),
      body: vm.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                if (vm.error != null)
                  MaterialBanner(
                    content: Text(vm.error!),
                    leading: const Icon(Icons.error_outline),
                    actions: [
                      TextButton(
                        onPressed: vm.clearError,
                        child: const Text('关闭'),
                      ),
                    ],
                  ),
                Text(
                  '把单词放进不同场景，记得更清楚',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth < 620
                        ? constraints.maxWidth
                        : ((constraints.maxWidth - 16) / 2)
                            .clamp(280.0, 420.0)
                            .toDouble();
                    return Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        for (final card in cards)
                          SizedBox(
                            width: width,
                            child: _CardTile(
                              card: card,
                              count: vm.cardWordCount(card.id!),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      CardDetailPage(cardId: card.id!),
                                ),
                              ),
                              onRename: () => _renameCard(context, card),
                              onDelete: card.isDefault
                                  ? null
                                  : () => _deleteCard(context, card),
                            ),
                          ),
                        SizedBox(
                          width: width,
                          child: _NewCardTile(
                            onTap: () => _createCard(context),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
    );
  }
}

class _CardTile extends StatelessWidget {
  final StudyCard card;
  final int count;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback? onDelete;

  const _CardTile({
    required this.card,
    required this.count,
    required this.onTap,
    required this.onRename,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.style_rounded,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  const Spacer(),
                  PopupMenuButton<String>(
                    tooltip: '卡片操作',
                    onSelected: (value) {
                      if (value == 'rename') onRename();
                      if (value == 'delete') onDelete?.call();
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'rename',
                        child: Text('重命名'),
                      ),
                      if (onDelete != null)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('删除卡片'),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                card.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$count 个词条',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (card.isDefault) ...[
                const SizedBox(height: 10),
                Text(
                  '默认卡片',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NewCardTile extends StatelessWidget {
  final VoidCallback onTap;
  const _NewCardTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.surfaceContainerHighest,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 150,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, color: colors.primary, size: 28),
              const SizedBox(height: 8),
              Text(
                '新建卡片',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> _showNameDialog(
  BuildContext context, {
  String initial = '',
}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(initial.isEmpty ? '新建卡片' : '重命名卡片'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 30,
        decoration: const InputDecoration(
          labelText: '卡片名称',
          hintText: '如：计算机网络、雅思核心词',
        ),
        onSubmitted: (value) => Navigator.pop(context, value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: const Text('保存'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

/// 单张卡片详情：添加、移除和复习都只影响当前卡片。
class CardDetailPage extends StatelessWidget {
  final int cardId;
  const CardDetailPage({super.key, required this.cardId});

  Future<void> _addExistingWords(BuildContext context, WordProvider vm) async {
    final available = vm.allEntries
        .where((entry) => !(vm.cardWords[cardId]?.contains(entry.id) ?? false))
        .toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('总词库没有可添加的词条')),
      );
      return;
    }
    final selected = <int>{};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('从总词库添加'),
          content: SizedBox(
            width: 480,
            height: 420,
            child: ListView.builder(
              itemCount: available.length,
              itemBuilder: (context, index) {
                final entry = available[index];
                return CheckboxListTile(
                  value: selected.contains(entry.id),
                  title: Text(entry.word),
                  subtitle: Text(
                    entry.meaning,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onChanged: (checked) => setDialogState(() {
                    if (checked == true) {
                      selected.add(entry.id!);
                    } else {
                      selected.remove(entry.id);
                    }
                  }),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text('添加${selected.isEmpty ? '' : ' ${selected.length}'}'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      for (final wordId in selected) {
        await vm.addWordToCard(cardId, wordId);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('部分词条添加失败，请重试')),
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
              child: Padding(
                padding: const EdgeInsets.all(32),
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
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                return WordCard(
                  key: ValueKey('card-$cardId-word-${entry.id}'),
                  entry: entry,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DetailPage(entry: entry),
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: '从卡片移除',
                    icon: const Icon(Icons.remove_circle_outline),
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
