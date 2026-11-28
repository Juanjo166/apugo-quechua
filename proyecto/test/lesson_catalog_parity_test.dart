import 'dart:convert';
import 'dart:io';

import 'package:duolingo_clone/data/lesson_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('los metadatos empaquetados coinciden con el contrato de la semilla SQL',
      () {
    final fixture = jsonDecode(
      File('backend/test/fixtures/lesson-catalog.json').readAsStringSync(),
    );
    final bundled = [
      for (final lesson in LessonData.lessons)
        {
          for (final field in ['id', 'unit', 'title', 'subtitle'])
            field: lesson[field],
        },
    ];
    expect(bundled, hasLength(30));
    expect(bundled, equals(fixture));
  });
}
