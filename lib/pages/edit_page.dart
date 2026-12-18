import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';

class EditPage extends StatefulWidget {
  final WordEntry? entry;
  final String? prefillWord; // 浏览器取词时预填的单词
  final int? initialCardId; // 从卡片详情添加时自动归入该卡片
  const EditPage({
    super.key,
    this.entry,
    this.prefillWord,
    this.initialCardId,
  });

  @override
  State<EditPage> createState() => _EditPageState();
}

class _EditPageState extends State<EditPage> {
  final _wordCtrl = TextEditingController();
  final _meaningCtrl = TextEditingController();
  final _tagCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _exampleCtrl = TextEditingController();
  String _type = '单词';
  bool _saving = false;
  static const _types = ['单词', '缩写', '短语', '其他'];

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    if (e != null) {
      _wordCtrl.text = e.word;
      _meaningCtrl.text = e.meaning;
      _tagCtrl.text = e.tag;
      _noteCtrl.text = e.note;
      _exampleCtrl.text = e.example;
      _type = e.type;
    } else if (widget.prefillWord != null && widget.prefillWord!.isNotEmpty) {
      // 从网页取词过来，只填"单词"框，其余留给用户补
      _wordCtrl.text = widget.prefillWord!;
    }
  }

  @override
  void dispose() {
    _wordCtrl.dispose();
    _meaningCtrl.dispose();
    _tagCtrl.dispose();
    _noteCtrl.dispose();
    _exampleCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final word = _wordCtrl.text.trim();
    final meaning = _meaningCtrl.text.trim();
    if (word.isEmpty || meaning.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('词条和意思不能为空')),
      );
      return;
    }

    final now = DateTime.now().toIso8601String();
    final old = widget.entry;
    final entry = WordEntry(
      id: old?.id,
      word: word,
      meaning: meaning,
      type: _type,
      tag: _tagCtrl.text.trim(),
      note: _noteCtrl.text.trim(),
      example: _exampleCtrl.text.trim(),
      mastery: old?.mastery ?? 0,
      createdAt: old?.createdAt ?? now,
      updatedAt: now,
    );
    final vm = context.read<WordProvider>();
    setState(() => _saving = true);
    try {
      if (old == null) {
        final created = await vm.add(entry, cardId: widget.initialCardId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(created ? '词条已保存' : '单词已存在，已复用并加入卡片'),
            ),
          );
        }
      } else {
        await vm.updateEntry(entry);
      }
      if (mounted) Navigator.pop(context);
    } on DuplicateWordException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('该单词已在总词库中，请编辑已有词条')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('保存失败，请检查后重试')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.entry == null ? '添加词条' : '编辑词条')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _wordCtrl,
            decoration: const InputDecoration(
              labelText: '单词 / 缩写',
              hintText: '如：LLM、meticulous',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _meaningCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: '意思 / 解释',
              hintText: '写下你自己的理解，记得更牢',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _type,
            items: [
              for (final t in _types)
                DropdownMenuItem(value: t, child: Text(t)),
            ],
            onChanged: (v) => setState(() => _type = v ?? '单词'),
            decoration: const InputDecoration(labelText: '类型'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _tagCtrl,
            decoration: const InputDecoration(
              labelText: '分类标签（选填）',
              hintText: '如：IT / 日常 / 考试',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: '备注（选填）',
              hintText: '在哪种语境下遇到的？',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _exampleCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: '例句（选填）',
              hintText: '复习卡片翻面时会显示，帮助记忆',
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? '保存中…' : '保存'),
          ),
        ],
      ),
    );
  }
}
