/// 学习卡片。单词与卡片通过 card_words 关联表建立多对多关系。
class StudyCard {
  final int? id;
  final String name;
  final bool isDefault;
  final String createdAt;
  final String updatedAt;

  const StudyCard({
    this.id,
    required this.name,
    this.isDefault = false,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'isDefault': isDefault ? 1 : 0,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory StudyCard.fromMap(Map<String, dynamic> map) => StudyCard(
        id: map['id'] as int?,
        name: map['name'] as String,
        isDefault: (map['isDefault'] as int? ?? 0) == 1,
        createdAt: map['createdAt'] as String,
        updatedAt: map['updatedAt'] as String,
      );

  StudyCard copyWith({
    int? id,
    String? name,
    bool? isDefault,
    String? createdAt,
    String? updatedAt,
  }) =>
      StudyCard(
        id: id ?? this.id,
        name: name ?? this.name,
        isDefault: isDefault ?? this.isDefault,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
