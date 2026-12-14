import 'package:flutter/material.dart';
import '../models/word_entry.dart';
import '../data/repository.dart';

class WordProvider extends ChangeNotifier {
  final WordRepository _repo;
  WordProvider(this._repo);

  List<WordEntry> _entries = [];
  List<WordEntry> _allEntries = []; // 不受搜索/标签筛选的全量词条，供复习与统计使用
  List<String> _tags = [];
  String _keyword = '';
  String? _selectedTag;
  bool _loading = false;

  List<WordEntry> get entries => _entries;
  List<WordEntry> get allEntries => _allEntries;
  List<String> get tags => _tags;
  String get keyword => _keyword;
  String? get selectedTag => _selectedTag;
  bool get loading => _loading;

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      _entries = await _repo.queryAll(keyword: _keyword, tag: _selectedTag ?? '');
      _allEntries = await _repo.queryAll(); // 复习/统计要全量数据
      _tags = await _repo.allTags();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> search(String value) async {
    _keyword = value.trim();
    await load();
  }

  Future<void> filterTag(String? tag) async {
    _selectedTag = tag;
    await load();
  }

  Future<void> add(WordEntry e) async {
    await _repo.insert(e);
    await load();
  }

  Future<void> updateEntry(WordEntry e) async {
    await _repo.update(e);
    await load();
  }

  Future<void> remove(int id) async {
    await _repo.delete(id);
    await load();
  }

  // 复习卡片用：更新某个词条的掌握程度（0-5）
  Future<void> updateMastery(int id, int mastery) async {
    final e = _allEntries.firstWhere((x) => x.id == id);
    await _repo.update(e.copyWith(mastery: mastery));
    await load();
  }
}
