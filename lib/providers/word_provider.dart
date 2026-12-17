import 'dart:collection';

import 'package:flutter/material.dart';
import '../models/word_entry.dart';
import '../data/repository.dart';

/// 应用状态与本地数据源。
///
/// 全量词条只在启动时从仓库加载一次，搜索和标签筛选均基于内存计算。
/// 增删改成功后直接更新本地集合，避免每次操作都重新查询整张表。
class WordProvider extends ChangeNotifier {
  final WordRepository _repo;
  WordProvider(this._repo);

  List<WordEntry> _allEntries = [];
  List<String> _tags = [];
  String _keyword = '';
  String? _selectedTag;
  bool _loading = false;
  String? _error;
  bool _disposed = false;
  int _loadVersion = 0;
  int _dataVersion = 0;

  List<WordEntry> get allEntries => UnmodifiableListView(_allEntries);
  List<String> get tags => UnmodifiableListView(_tags);
  String get keyword => _keyword;
  String? get selectedTag => _selectedTag;
  bool get loading => _loading;
  String? get error => _error;

  /// 当前搜索结果。个人词本规模下，内存筛选比每次输入都查询 SQLite 更快。
  List<WordEntry> get entries {
    final keyword = _keyword.toLowerCase();
    final tag = _selectedTag;
    if (keyword.isEmpty && tag == null) return allEntries;

    return List.unmodifiable(
      _allEntries.where((entry) {
        if (tag != null && entry.tag != tag) return false;
        if (keyword.isEmpty) return true;
        return entry.word.toLowerCase().contains(keyword) ||
            entry.meaning.toLowerCase().contains(keyword) ||
            entry.note.toLowerCase().contains(keyword);
      }),
    );
  }

  Future<void> load() async {
    final version = ++_loadVersion;
    final dataVersion = _dataVersion;
    _setLoading(true);
    try {
      final entries = await _repo.queryAll();
      if (_disposed || version != _loadVersion) return;
      // 查询期间发生的增删改已经写入本地状态，旧快照不能覆盖它们。
      if (dataVersion != _dataVersion) return;
      _allEntries = List.of(entries);
      _refreshTags();
      _error = null;
    } catch (error) {
      if (_disposed || version != _loadVersion) return;
      _error = '词条加载失败，请下拉或重新打开应用重试';
    } finally {
      if (!_disposed && version == _loadVersion) {
        _setLoading(false);
      }
    }
  }

  void search(String value) {
    final keyword = value.trim();
    if (_keyword == keyword) return;
    _keyword = keyword;
    _notifySafely();
  }

  void filterTag(String? tag) {
    if (_selectedTag == tag) return;
    _selectedTag = tag;
    _notifySafely();
  }

  Future<void> add(WordEntry entry) async {
    try {
      final id = await _repo.insert(entry);
      final saved = entry.copyWith(id: id);
      _allEntries = [saved, ..._allEntries];
      _dataVersion++;
      _refreshTags();
      _error = null;
      _notifySafely();
    } catch (error) {
      _setError('保存失败，请重试');
      rethrow;
    }
  }

  Future<void> updateEntry(WordEntry entry) async {
    final id = entry.id;
    if (id == null) throw ArgumentError('编辑词条时必须提供 id');
    try {
      final affected = await _repo.update(entry);
      if (affected == 0) throw StateError('词条不存在：$id');
      _replaceLocal(entry);
      _dataVersion++;
      _error = null;
      _notifySafely();
    } catch (error) {
      _setError('保存失败，请重试');
      rethrow;
    }
  }

  Future<void> remove(int id) async {
    try {
      await _repo.delete(id);
      _allEntries = _allEntries.where((entry) => entry.id != id).toList();
      _dataVersion++;
      _refreshTags();
      _error = null;
      _notifySafely();
    } catch (error) {
      _setError('删除失败，请重试');
      rethrow;
    }
  }

  /// 更新掌握程度，并直接同步本地状态，避免复习时整页加载闪烁。
  Future<void> updateMastery(int id, int mastery) async {
    if (mastery < 0 || mastery > 5) {
      throw ArgumentError.value(mastery, 'mastery', '必须在 0 到 5 之间');
    }
    final index = _allEntries.indexWhere((entry) => entry.id == id);
    if (index == -1) throw StateError('词条不存在：$id');
    if (_allEntries[index].mastery == mastery) return;

    try {
      final updated = _allEntries[index].copyWith(mastery: mastery);
      final affected = await _repo.update(updated);
      if (affected == 0) throw StateError('词条不存在：$id');
      _replaceLocal(updated);
      _dataVersion++;
      _notifySafely();
    } catch (error) {
      _setError('更新掌握程度失败，请重试');
      rethrow;
    }
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    _notifySafely();
  }

  void _replaceLocal(WordEntry entry) {
    _allEntries = _allEntries
        .map((item) => item.id == entry.id ? entry : item)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _refreshTags();
  }

  void _refreshTags() {
    _tags = _allEntries
        .map((entry) => entry.tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  void _setError(String message) {
    _error = message;
    _notifySafely();
  }

  void _setLoading(bool value) {
    _loading = value;
    _notifySafely();
  }

  void _notifySafely() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
