import 'package:flutter/material.dart';
import '../models/word_entry.dart';
import '../data/repository.dart';

class WordProvider extends ChangeNotifier {
  final WordRepository _repo;
  WordProvider(this._repo);

  List<WordEntry> _entries = [];
  List<String> _tags = [];
  String _keyword = '';
  String? _selectedTag;
  bool _loading = false;

  List<WordEntry> get entries => _entries;
  List<String> get tags => _tags;
  String get keyword => _keyword;
  String? get selectedTag => _selectedTag;
  bool get loading => _loading;

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      _entries = await _repo.queryAll(keyword: _keyword, tag: _selectedTag ?? '');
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
}
