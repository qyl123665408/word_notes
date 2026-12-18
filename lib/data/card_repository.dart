import '../models/study_card.dart';
import '../models/word_entry.dart';

typedef SavedWord = ({WordEntry entry, bool created});

/// 卡片与卡片关联的数据仓库接口。
abstract class CardRepository {
  Future<List<StudyCard>> cards();
  Future<int> createCard(String name);
  Future<int> renameCard(int id, String name);
  Future<int> deleteCard(int id);

  /// cardId -> wordIds，供状态层一次加载全部关联并在内存中筛选。
  Future<Map<int, List<int>>> allCardWords();

  /// 词条和归属一起提交。新增时保留重复词原有的卡片，编辑时以选择为准。
  Future<SavedWord> saveWordWithCards(WordEntry entry, Set<int> cardIds);
  Future<void> setCardsForWord(int wordId, Set<int> cardIds);
  Future<void> addWordsToCard(int cardId, Set<int> wordIds);
  Future<void> addWordToCard(int cardId, int wordId);
  Future<void> removeWordFromCard(int cardId, int wordId);
}
