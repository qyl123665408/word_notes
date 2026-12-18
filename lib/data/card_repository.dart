import '../models/study_card.dart';

/// 卡片与卡片关联的数据仓库接口。
abstract class CardRepository {
  Future<List<StudyCard>> cards();
  Future<int> createCard(String name);
  Future<int> renameCard(int id, String name);
  Future<int> deleteCard(int id);

  /// cardId -> wordIds，供状态层一次加载全部关联并在内存中筛选。
  Future<Map<int, List<int>>> allCardWords();
  Future<void> addWordToCard(int cardId, int wordId);
  Future<void> removeWordFromCard(int cardId, int wordId);
}
