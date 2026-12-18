import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';
import '../widgets/card_picker.dart';

class EditPage extends StatefulWidget {
  final WordEntry? entry;
  final String? prefillWord; // 来自网页取词或首页搜索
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
  Set<int>? _selectedCards;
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

  Set<int> _cardIds(WordProvider vm) {
    if (_selectedCards != null) return _selectedCards!;
    final id = widget.entry?.id;
    if (id != null) {
      return vm.cardsForWord(id).map((card) => card.id!).toSet();
    }
    final target = widget.initialCardId ?? vm.defaultCard?.id;
    return {if (target != null) target};
  }

  Future<void> _chooseCards(WordProvider vm) async {
    FocusScope.of(context).unfocus();
    final existingId =
        widget.entry == null ? vm.findByWord(_wordCtrl.text)?.id : null;
    final selected = await chooseCards(
      context,
      cards: vm.cards,
      selected: _cardIds(vm),
      retained: existingId == null
          ? const {}
          : vm.cardsForWord(existingId).map((card) => card.id!).toSet(),
    );
    if (mounted && selected != null) {
      setState(() => _selectedCards = selected);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final word = _wordCtrl.text.trim();
    final meaning = _meaningCtrl.text.trim();
    final vm = context.read<WordProvider>();
    final selected = _cardIds(vm);
    final old = widget.entry;
    final existing = old == null ? vm.findByWord(word) : null;
    final linkOnly = existing != null &&
        meaning.isEmpty &&
        _tagCtrl.text.trim().isEmpty &&
        _noteCtrl.text.trim().isEmpty &&
        _exampleCtrl.text.trim().isEmpty;
    if (word.isEmpty || (meaning.isEmpty && existing == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('词条和意思不能为空')),
      );
      return;
    }

    final now = DateTime.now().toIso8601String();
    final entry = WordEntry(
      id: old?.id,
      word: word,
      meaning: meaning,
      type: existing?.type ?? _type,
      tag: _tagCtrl.text.trim(),
      note: _noteCtrl.text.trim(),
      example: _exampleCtrl.text.trim(),
      mastery: old?.mastery ?? 0,
      createdAt: old?.createdAt ?? now,
      updatedAt: now,
    );
    setState(() => _saving = true);
    try {
      if (linkOnly) {
        final id = existing.id!;
        final before = vm.cardsForWord(id).map((card) => card.id!).toSet();
        final extra = selected.difference(before);
        if (extra.isNotEmpty) {
          await vm.setCardsForWord(id, {...before, ...extra});
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    extra.isEmpty ? '已收录，无需重复添加' : '已加入 ${extra.length} 张卡片')),
          );
        }
      } else if (old == null) {
        final created = await vm.add(entry, cardIds: selected);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(created ? '词条已保存' : '已合并到原词条，保留已有卡片'),
            ),
          );
        }
      } else {
        await vm.updateEntry(entry,
            cardIds: vm.cards.isEmpty ? null : selected);
      }
      if (mounted) Navigator.pop(context, true);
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
    final vm = context.watch<WordProvider>();
    final ids = _cardIds(vm);
    final names = vm.cards
        .where((card) => ids.contains(card.id))
        .map((card) => card.name)
        .toList();
    final match = vm.findByWord(_wordCtrl.text);
    final duplicate = match != null && match.id != widget.entry?.id;
    final editing = widget.entry != null;
    final type = duplicate && !editing ? match.type : _type;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? '编辑词条' : '添加词条'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _saving || vm.loading || (editing && duplicate)
                  ? null
                  : _save,
              child: Text(_saving ? '保存中…' : '保存'),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              TextField(
                controller: _wordCtrl,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: '单词 / 缩写',
                  hintText: '如：LLM、meticulous',
                ),
              ),
              if (duplicate) ...[
                const SizedBox(height: 12),
                Card(
                  color: editing
                      ? colors.errorContainer
                      : colors.secondaryContainer,
                  child: ListTile(
                    leading: Icon(editing
                        ? Icons.info_outline
                        : Icons.library_books_outlined),
                    title: Text('已收录 ${match.word} · ${match.meaning}',
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(editing
                        ? '这个词已存在，请换一个词或编辑原词条'
                        : '其余内容可留空。补充的释义、备注和例句会合并到原词条，原有卡片和掌握度会保留。'),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _meaningCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: '意思 / 解释',
                  hintText: '写下你自己的理解，记得更牢',
                ),
              ),
              if (vm.cards.isNotEmpty) ...[
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: Icon(Icons.style_outlined, color: colors.primary),
                    title: Text(duplicate && !editing ? '同时加入卡片' : '所属卡片'),
                    subtitle: Text(
                      names.isEmpty
                          ? (duplicate && !editing ? '保留原有卡片' : '仅存总词库')
                          : names.join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _saving ? null : () => _chooseCards(vm),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: type,
                items: [
                  for (final t in {..._types, type})
                    DropdownMenuItem(value: t, child: Text(t)),
                ],
                onChanged: duplicate && !editing
                    ? null
                    : (v) => setState(() => _type = v ?? '单词'),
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
            ],
          ),
        ),
      ),
    );
  }
}
