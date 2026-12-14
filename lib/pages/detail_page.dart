import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';
import 'edit_page.dart';

class DetailPage extends StatelessWidget {
  final WordEntry entry;
  const DetailPage({super.key, required this.entry});

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('删除词条'),
        content: Text('确定要删除「${entry.word}」吗？'),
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
    if (ok == true && context.mounted) {
      await context.read<WordProvider>().remove(entry.id!);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(entry.word),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => EditPage(entry: entry)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(entry.word, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text(entry.type)),
              if (entry.tag.isNotEmpty) Chip(label: Text(entry.tag)),
            ],
          ),
          const SizedBox(height: 20),
          Text('意思', style: Theme.of(context).textTheme.titleMedium),
          Text(entry.meaning),
          if (entry.note.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('备注', style: Theme.of(context).textTheme.titleMedium),
            Text(entry.note),
          ],
          if (entry.example.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('例句', style: Theme.of(context).textTheme.titleMedium),
            Text(entry.example),
          ],
          const SizedBox(height: 20),
          Text('掌握程度 ${entry.mastery}/5',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 32),
          Text(
            '创建于 ${entry.createdAt.substring(0, 10)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
