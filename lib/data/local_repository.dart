import '../models/study_card.dart';
import '../models/word_entry.dart';
import 'card_repository.dart';
import 'database_helper.dart';
import 'repository.dart';

class LocalRepository implements WordRepository, CardRepository {
  final DatabaseHelper _db;
  LocalRepository(this._db);

  @override
  Future<List<WordEntry>> queryAll({String keyword = '', String tag = ''}) =>
      _db.queryAll(keyword: keyword, tag: tag);

  @override
  Future<List<String>> allTags() => _db.allTags();

  @override
  Future<int> insert(WordEntry entry) => _db.insert(entry);

  @override
  Future<int> update(WordEntry entry) => _db.update(entry);

  @override
  Future<int> delete(int id) => _db.delete(id);

  @override
  Future<WordEntry?> findById(int id) => _db.findById(id);

  @override
  Future<WordEntry?> findByKey(String normalizedKey) =>
      _db.findByKey(normalizedKey);

  @override
  Future<List<StudyCard>> cards() => _db.cards();

  @override
  Future<int> createCard(String name) => _db.createCard(name);

  @override
  Future<int> renameCard(int id, String name) => _db.renameCard(id, name);

  @override
  Future<int> deleteCard(int id) => _db.deleteCard(id);

  @override
  Future<Map<int, List<int>>> allCardWords() => _db.allCardWords();

  @override
  Future<SavedWord> saveWordWithCards(WordEntry entry, Set<int> cardIds) =>
      _db.saveWordWithCards(entry, cardIds);

  @override
  Future<void> setCardsForWord(int wordId, Set<int> cardIds) =>
      _db.setCardsForWord(wordId, cardIds);

  @override
  Future<void> addWordsToCard(int cardId, Set<int> wordIds) =>
      _db.addWordsToCard(cardId, wordIds);

  @override
  Future<void> addWordToCard(int cardId, int wordId) =>
      _db.addWordToCard(cardId, wordId);

  @override
  Future<void> removeWordFromCard(int cardId, int wordId) =>
      _db.removeWordFromCard(cardId, wordId);
}
