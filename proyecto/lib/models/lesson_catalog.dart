class CatalogLesson {
  final int id;
  final int unit;
  final String title;
  final String subtitle;

  const CatalogLesson({
    required this.id,
    required this.unit,
    required this.title,
    required this.subtitle,
  });
}

class LessonCatalog {
  static const lessonCount = 30;
  static const _fields = {'id', 'unit', 'title', 'subtitle'};
  final List<CatalogLesson> lessons;

  LessonCatalog._(List<CatalogLesson> lessons)
      : lessons = List.unmodifiable(lessons);

  factory LessonCatalog.fromRows(Object? rows) {
    const invalid = FormatException('Catalogo incompatible.');
    if (rows is! List || rows.length != lessonCount) throw invalid;

    final lessons = <CatalogLesson>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row is! Map<String, dynamic> ||
          row.length != _fields.length ||
          !row.keys.every(_fields.contains)) {
        throw invalid;
      }
      final id = row['id'];
      final unit = row['unit'];
      final title = row['title'];
      final subtitle = row['subtitle'];
      if (id is! int ||
          id != i + 1 ||
          unit is! int ||
          unit != _expectedUnit(id) ||
          title is! String ||
          title.trim().isEmpty ||
          subtitle is! String ||
          subtitle.trim().isEmpty) {
        throw invalid;
      }
      lessons.add(CatalogLesson(
        id: id,
        unit: unit,
        title: title,
        subtitle: subtitle,
      ));
    }
    return LessonCatalog._(lessons);
  }

  static int _expectedUnit(int id) {
    if (id <= 12) return 1;
    if (id <= 20) return 2;
    if (id <= 28) return 3;
    return 4;
  }
}
