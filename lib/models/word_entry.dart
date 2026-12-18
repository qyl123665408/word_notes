/// 总词库去重键：忽略大小写、首尾空白和连续空格，保留标点与词形差异。
String normalizeWordKey(String word) =>
    word.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// 新增或编辑时命中总词库已有词条。
class DuplicateWordException implements Exception {
  const DuplicateWordException(this.word);
  final String word;

  @override
  String toString() => '单词已存在：$word';
}

class WordEntry {
  final int? id; // 数据库主键
  final String word; // 单词或缩写，如 LLM
  final String meaning; // 意思/解释
  final String type; // 类型：单词 / 缩写 / 短语 / 其他
  final String tag; // 分类标签，如 IT、日常、考试
  final String note; // 备注

  final String example; // 例句
  final int mastery; // 掌握程度 0-5
  final String createdAt; // 创建时间（云同步冲突判断用）
  final String updatedAt; // 更新时间

  const WordEntry({
    this.id,
    required this.word,
    required this.meaning,
    this.type = '单词',
    this.tag = '',
    this.note = '',
    this.example = '',
    this.mastery = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  String get normalizedWord => normalizeWordKey(word);

  Map<String, dynamic> toMap() => {
        'id': id,
        'word': word,
        'meaning': meaning,
        'type': type,
        'tag': tag,
        'note': note,
        'example': example,
        'mastery': mastery,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory WordEntry.fromMap(Map<String, dynamic> m) => WordEntry(
        id: m['id'] as int?,
        word: m['word'] as String,
        meaning: m['meaning'] as String,
        type: m['type'] as String,
        tag: m['tag'] as String,
        note: m['note'] as String,
        example: m['example'] as String,
        mastery: m['mastery'] as int,
        createdAt: m['createdAt'] as String,
        updatedAt: m['updatedAt'] as String,
      );

  /// 合并重复词条，优先保留原有词形，并合并不同的释义、备注和例句。
  WordEntry mergeWith(WordEntry other) {
    final latest = updatedAt.compareTo(other.updatedAt) >= 0 ? this : other;
    final older = latest == this ? other : this;
    return WordEntry(
      id: id,
      word: word,
      meaning: _mergeText(meaning, other.meaning),
      type: type.isNotEmpty ? type : other.type,
      tag: latest.tag.isNotEmpty ? latest.tag : older.tag,
      note: _mergeText(note, other.note),
      example: _mergeText(example, other.example),
      mastery: mastery > other.mastery ? mastery : other.mastery,
      createdAt: createdAt.compareTo(other.createdAt) <= 0
          ? createdAt
          : other.createdAt,
      updatedAt: latest.updatedAt,
    );
  }

  WordEntry copyWith({
    int? id,
    String? word,
    String? meaning,
    String? type,
    String? tag,
    String? note,
    String? example,
    int? mastery,
  }) {
    final contentChanged = word != null && word != this.word ||
        meaning != null && meaning != this.meaning ||
        type != null && type != this.type ||
        tag != null && tag != this.tag ||
        note != null && note != this.note ||
        example != null && example != this.example ||
        mastery != null && mastery != this.mastery;
    return WordEntry(
      id: id ?? this.id,
      word: word ?? this.word,
      meaning: meaning ?? this.meaning,
      type: type ?? this.type,
      tag: tag ?? this.tag,
      note: note ?? this.note,
      example: example ?? this.example,
      mastery: mastery ?? this.mastery,
      createdAt: createdAt,
      updatedAt: contentChanged ? DateTime.now().toIso8601String() : updatedAt,
    );
  }
}

String _mergeText(String first, String second) {
  final values = <String>[];
  for (final value in '$first\n$second'.split('\n')) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty && !values.contains(trimmed)) {
      values.add(trimmed);
    }
  }
  return values.join('\n');
}
