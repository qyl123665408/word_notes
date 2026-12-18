import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';
import 'edit_page.dart';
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
    final selected =
        vm.cardsForWord(current.id!).map((card) => card.id!).toSet();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('所属卡片'),
          content: SizedBox(
            width: 420,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final card in vm.cards)
                  CheckboxListTile(
                    value: selected.contains(card.id),
                    title: Text(card.name),
                    onChanged: (checked) => setDialogState(() {
                      if (checked == true) {
                        selected.add(card.id!);
                      } else {
                        selected.remove(card.id);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final before =
          vm.cardsForWord(current.id!).map((card) => card.id!).toSet();
      for (final cardId in before.difference(selected)) {
        await vm.removeWordFromCard(cardId, current.id!);
      }
      for (final cardId in selected.difference(before)) {
        await vm.addWordToCard(cardId, current.id!);
      }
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
      (vm) => vm.cardsForWord(current.id!).map((card) => card.name).toList(),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(current.word),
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
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  current.word,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              PronunciationButton(word: current.word),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text(current.type)),
              if (current.tag.isNotEmpty) Chip(label: Text(current.tag)),
            ],
          ),
          const SizedBox(height: 8),
          if (memberships.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final name in memberships)
                  Chip(
                    avatar: const Icon(Icons.style_rounded, size: 16),
                    label: Text(name),
                  ),
              ],
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed:
                  id == null ? null : () => _manageCards(context, current),
              icon: const Icon(Icons.playlist_add_rounded),
              label: const Text('管理所属卡片'),
            ),
          ),
          const SizedBox(height: 12),
          Text('意思', style: Theme.of(context).textTheme.titleMedium),
          Text(current.meaning),
          if (current.note.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('备注', style: Theme.of(context).textTheme.titleMedium),
            Text(current.note),
          ],
          if (current.example.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('例句', style: Theme.of(context).textTheme.titleMedium),
            Text(current.example),
          ],
          const SizedBox(height: 20),
          Text(
            '掌握程度 ${current.mastery}/5',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 32),
          Text(
            '创建于 ${_createdDate(current)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
