import 'dart:collection';

import 'package:flutter/material.dart';

import '../data/card_repository.dart';
import '../data/repository.dart';
import '../models/study_card.dart';
import '../models/word_entry.dart';

/// 应用状态与本地数据源。
///
/// 总词库只在启动/刷新时查询，搜索、标签和卡片筛选均在内存中完成。
/// 增删改成功后直接更新本地集合，避免整表重载和页面闪烁。
class WordProvider extends ChangeNotifier {
  WordProvider(this._repo, [this._cardRepo]);

  final WordRepository _repo;
  final CardRepository? _cardRepo;

  List<WordEntry> _allEntries = [];
  List<String> _tags = [];
  List<StudyCard> _cards = [];
  Map<int, List<int>> _cardWords = {};
  String _keyword = '';
  String? _selectedTag;
  bool _loading = false;
  String? _error;
  bool _disposed = false;
  int _loadVersion = 0;
  int _dataVersion = 0;

  List<WordEntry> get allEntries => UnmodifiableListView(_allEntries);
  List<String> get tags => UnmodifiableListView(_tags);
  List<StudyCard> get cards => UnmodifiableListView(_cards);
  Map<int, List<int>> get cardWords => UnmodifiableMapView(_cardWords);
  String get keyword => _keyword;
  String? get selectedTag => _selectedTag;
  bool get loading => _loading;
  String? get error => _error;

  StudyCard? get defaultCard {
    for (final card in _cards) {
      if (card.isDefault) return card;
    }
    return null;
  }

  /// 当前总词库搜索结果。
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

  int cardWordCount(int cardId) => _cardWords[cardId]?.length ?? 0;

  List<WordEntry> entriesForCard(int cardId) {
    final ids = _cardWords[cardId]?.toSet() ?? <int>{};
    return List.unmodifiable(
        _allEntries.where((entry) => ids.contains(entry.id)));
  }

  List<StudyCard> cardsForWord(int wordId) {
    return List.unmodifiable(
      _cards.where((card) => _cardWords[card.id]?.contains(wordId) ?? false),
    );
  }

  Future<void> load() async {
    final version = ++_loadVersion;
    final dataVersion = _dataVersion;
    _setLoading(true);
    try {
      final entries = await _repo.queryAll();
      final cardRepo = _cardRepo;
      final cardList =
          cardRepo == null ? <StudyCard>[] : await cardRepo.cards();
      final links =
          cardRepo == null ? <int, List<int>>{} : await cardRepo.allCardWords();
      if (_disposed || version != _loadVersion) return;
      // 查询期间发生的增删改已经写入本地状态，旧快照不能覆盖它们。
      if (dataVersion != _dataVersion) return;
      _allEntries = List.of(entries);
      _cards = List.of(cardList);
      _cardWords = {
        for (final item in links.entries) item.key: List.of(item.value),
      };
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

  /// 返回 true 表示新词条，false 表示复用并补充了总词库已有词条。
  Future<bool> add(WordEntry entry, {int? cardId}) async {
    final existed =
        _allEntries.any((item) => item.normalizedWord == entry.normalizedWord);
    try {
      final id = await _repo.insert(entry);
      final saved = await _repo.findById(id) ?? entry.copyWith(id: id);
      final index = _allEntries.indexWhere((item) => item.id == id);
      if (index == -1) {
        _allEntries = [saved, ..._allEntries];
      } else {
        _allEntries = _allEntries
            .map((item) => item.id == id ? saved : item)
            .toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      }
      _dataVersion++;
      _refreshTags();

      final targetCardId = cardId ?? defaultCard?.id;
      final cardRepo = _cardRepo;
      if (cardRepo != null && targetCardId != null) {
        await cardRepo.addWordToCard(targetCardId, id);
        final ids = List<int>.of(_cardWords[targetCardId] ?? const []);
        if (!ids.contains(id)) ids.add(id);
        _cardWords[targetCardId] = ids;
      }
      _error = null;
      _notifySafely();
      return !existed;
    } catch (error) {
      _setError('保存失败，请重试');
      rethrow;
    }
  }

  Future<void> updateEntry(WordEntry entry) async {
    final id = entry.id;
    if (id == null) throw ArgumentError('编辑词条时必须提供 id');
    try {
      final duplicate = _allEntries.firstWhere(
        (item) => item.id != id && item.normalizedWord == entry.normalizedWord,
        orElse: () => entry,
      );
      if (duplicate.id != id) {
        throw DuplicateWordException(duplicate.word);
      }
      final affected = await _repo.update(entry);
      if (affected == 0) throw StateError('词条不存在：$id');
      _replaceLocal(entry);
      _dataVersion++;
      _error = null;
      _notifySafely();
    } on DuplicateWordException {
      _setError('该单词已在总词库中，请直接将已有词条加入其他卡片');
      rethrow;
    } catch (error) {
      _setError('保存失败，请重试');
      rethrow;
    }
  }

  Future<void> remove(int id) async {
    try {
      await _repo.delete(id);
      _allEntries = _allEntries.where((entry) => entry.id != id).toList();
      _cardWords = {
        for (final item in _cardWords.entries)
          item.key: item.value.where((wordId) => wordId != id).toList(),
      };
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

  Future<StudyCard> createCard(String name) async {
    final repo = _cardRepo;
    if (repo == null) throw StateError('卡片存储不可用');
    try {
      final id = await repo.createCard(name);
      final now = DateTime.now().toIso8601String();
      final card = StudyCard(
        id: id,
        name: name.trim(),
        createdAt: now,
        updatedAt: now,
      );
      _cards = [..._cards, card];
      _cardWords[id] = <int>[];
      _dataVersion++;
      _error = null;
      _notifySafely();
      return card;
    } catch (error) {
      _setError(error.toString());
      rethrow;
    }
  }

  Future<void> renameCard(int id, String name) async {
    final repo = _cardRepo;
    if (repo == null) throw StateError('卡片存储不可用');
    try {
      final affected = await repo.renameCard(id, name);
      if (affected == 0) throw StateError('卡片不存在');
      final now = DateTime.now().toIso8601String();
      _cards = _cards
          .map((card) => card.id == id
              ? card.copyWith(name: name.trim(), updatedAt: now)
              : card)
          .toList();
      _dataVersion++;
      _error = null;
      _notifySafely();
    } catch (error) {
      _setError(error.toString());
      rethrow;
    }
  }

  Future<void> deleteCard(int id) async {
    final repo = _cardRepo;
    if (repo == null) throw StateError('卡片存储不可用');
    final card = _cards.firstWhere((item) => item.id == id,
        orElse: () => throw StateError('卡片不存在'));
    if (card.isDefault) throw StateError('默认卡片不能删除');
    try {
      final affected = await repo.deleteCard(id);
      if (affected == 0) throw StateError('卡片不存在');
      _cards = _cards.where((item) => item.id != id).toList();
      _cardWords = Map.of(_cardWords)..remove(id);
      _dataVersion++;
      _error = null;
      _notifySafely();
    } catch (error) {
      _setError(error.toString());
      rethrow;
    }
  }

  Future<void> addWordToCard(int cardId, int wordId) async {
    final repo = _cardRepo;
    if (repo == null) throw StateError('卡片存储不可用');
    if (!_allEntries.any((entry) => entry.id == wordId)) {
      throw StateError('词条不存在');
    }
    if (!_cards.any((card) => card.id == cardId)) {
      throw StateError('卡片不存在');
    }
    try {
      await repo.addWordToCard(cardId, wordId);
      final ids = List<int>.of(_cardWords[cardId] ?? const []);
      if (!ids.contains(wordId)) {
        ids.add(wordId);
        _cardWords[cardId] = ids;
        _dataVersion++;
        _notifySafely();
      }
      _error = null;
    } catch (error) {
      _setError('加入卡片失败，请重试');
      rethrow;
    }
  }

  Future<void> removeWordFromCard(int cardId, int wordId) async {
    final repo = _cardRepo;
    if (repo == null) throw StateError('卡片存储不可用');
    try {
      await repo.removeWordFromCard(cardId, wordId);
      _cardWords[cardId] = List<int>.of(_cardWords[cardId] ?? const [])
        ..remove(wordId);
      _dataVersion++;
      _error = null;
      _notifySafely();
    } catch (error) {
      _setError('从卡片移除失败，请重试');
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
