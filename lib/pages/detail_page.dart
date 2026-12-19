import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';
import 'edit_page.dart';
import '../widgets/card_picker.dart';
import '../widgets/pronunciation_button.dart';
import 'ai_chat_page.dart';

class DetailPage extends StatelessWidget {
  final WordEntry entry;
  const DetailPage({super.key, required this.entry});

  WordEntry _currentEntry(BuildContext context) {
    final entries = context.read<WordProvider>().allEntries;
    for (final item in entries) {
      if (item.id == entry.id) return item;
    }
    return entry;
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final current = _currentEntry(context);
    final id = current.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('删除词条'),
        content: Text('确定要删除「${current.word}」吗？'),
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
      await context.read<WordProvider>().remove(id);
      if (context.mounted) Navigator.pop(context);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('删除失败，请重试')),
        );
      }
    }
  }

  Future<void> _manageCards(BuildContext context, WordEntry current) async {
    final vm = context.read<WordProvider>();
    final id = current.id!;
    final selected = await chooseCards(
      context,
      cards: vm.cards,
      selected: vm.cardsForWord(id).map((card) => card.id!).toSet(),
    );
    if (selected == null || !context.mounted) return;
    try {
      await vm.setCardsForWord(id, selected);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('卡片更新失败，请重试')),
        );
      }
    }
  }

  String _createdDate(WordEntry entry) {
    final date = DateTime.tryParse(entry.createdAt);
    if (date == null) return entry.createdAt;
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final current = context.select<WordProvider, WordEntry>(
      (vm) => vm.allEntries.firstWhere(
        (item) => item.id == entry.id,
        orElse: () => entry,
      ),
    );
    final id = current.id;
    final memberships = context.select<WordProvider, List<String>>(
      (vm) => id == null
          ? const []
          : vm.cardsForWord(id).map((card) => card.name).toList(),
    );
    final theme = Theme.of(context);
    final metadata = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('词条详情'),
        ),
        actions: [
          IconButton(
            tooltip: '问 AI',
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AiChatPage(word: current),
              ),
            ),
          ),
          IconButton(
            tooltip: '编辑',
            icon: const Icon(Icons.edit),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => EditPage(entry: current)),
            ),
          ),
          IconButton(
            tooltip: '删除',
            icon: const Icon(Icons.delete_outline),
            onPressed: id == null ? null : () => _confirmDelete(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SelectionArea(
                        child: Text(
                          current.word,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PronunciationButton(word: current.word),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    if (current.type.isNotEmpty)
                      Text(current.type, style: metadata),
                    Text('掌握程度 ${current.mastery}/5', style: metadata),
                  ],
                ),
                _EntrySection(title: '意思', text: current.meaning),
                if (current.example.isNotEmpty)
                  _EntrySection(title: '例句', text: current.example),
                if (current.note.isNotEmpty)
                  _EntrySection(title: '备注', text: current.note),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                if (current.tag.isNotEmpty) ...[
                  Text('分类标签', style: metadata),
                  const SizedBox(height: 4),
                  Text(current.tag),
                  const SizedBox(height: 16),
                ],
                Text('所属卡片', style: metadata),
                const SizedBox(height: 8),
                if (memberships.isEmpty)
                  const Text('仅存总词库')
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final name in memberships)
                        Container(
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Text(name),
                        ),
                    ],
                  ),
                TextButton.icon(
                  onPressed:
                      id == null ? null : () => _manageCards(context, current),
                  icon: const Icon(Icons.playlist_add_rounded),
                  label: const Text('管理所属卡片'),
                ),
                const SizedBox(height: 12),
                Text('创建于 ${_createdDate(current)}', style: metadata),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EntrySection extends StatelessWidget {
  final String title;
  final String text;

  const _EntrySection({required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          SelectionArea(
            child: Text(text,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
          ),
        ],
      ),
    );
  }
}
