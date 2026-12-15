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
