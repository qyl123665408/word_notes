import 'package:flutter/material.dart';
import '../models/word_entry.dart';

class WordCard extends StatelessWidget {
  final WordEntry entry;
  final VoidCallback onTap;
  const WordCard({super.key, required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          child: Text(entry.type.isEmpty ? '?' : entry.type.substring(0, 1)),
        ),
        title: Text(
          entry.word,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          entry.meaning,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: entry.tag.isEmpty
            ? const Icon(Icons.chevron_right)
            : Chip(label: Text(entry.tag)),
      ),
    );
  }
}
