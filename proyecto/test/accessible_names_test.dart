// Nombres que anuncian los lectores de pantalla (y que usa la E2E web).
// El diseño muestra textos en mayúsculas, pero se anuncian en su forma normal.
import 'package:duolingo_clone/screens/lesson/lesson_complete_screen.dart';
import 'package:duolingo_clone/widgets/button_3d.dart';
import 'package:duolingo_clone/widgets/exercise_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('el botón 3D se anuncia sin mayúsculas', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Button3D(
            text: 'Crear cuenta', color: Colors.blue, onPressed: () {}),
      ),
    ));
    expect(find.text('CREAR CUENTA'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Crear cuenta$')), findsOneWidget);
  });

  testWidgets('la opción numerada se anuncia solo con su texto',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ExerciseOption(
            text: 'Napaykullayki',
            number: 1,
            state: OptionState.idle,
            onTap: () {}),
      ),
    ));
    expect(find.bySemanticsLabel(RegExp(r'^Napaykullayki$')), findsOneWidget);
  });

  testWidgets('el resultado de la lección se resume en una frase',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: LessonCompleteScreen(
          xpEarned: 160,
          correctAnswers: 8,
          totalQuestions: 8,
          lessonTitle: 'Saludos'),
    ));
    await tester.pump(const Duration(seconds: 2));
    expect(find.bySemanticsLabel(RegExp(r'Saludos.*\+160.*8/8.*100%')),
        findsOneWidget);
  });
}
