import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';
import 'edit_page.dart';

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
    return Scaffold(
      appBar: AppBar(
        title: Text(current.word),
        actions: [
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
          Text(current.word, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text(current.type)),
              if (current.tag.isNotEmpty) Chip(label: Text(current.tag)),
            ],
          ),
          const SizedBox(height: 20),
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
