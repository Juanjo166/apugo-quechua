import 'dart:convert';

import 'package:duolingo_clone/models/user_progress.dart';
import 'package:duolingo_clone/screens/learn/learn_screen.dart';
import 'package:duolingo_clone/services/chatbot_service.dart';
import 'package:duolingo_clone/services/lesson_catalog_repository.dart';
import 'package:duolingo_clone/widgets/chatbot_fab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('un 504 del tutor no interrumpe el curso ni altera su avance',
      (tester) async {
    final chatbot = ChatbotService()..clear();
    addTearDown(chatbot.clear);
    final progress = UserProgress(
      uid: 'test-user',
      email: 'test@example.invalid',
      totalXp: 320,
      lessonsProgress: {1: LessonProgress(isCompleted: true)},
    );
    final opened = <int>[];
    final requests = <http.Request>[];
    const failure = 'El tutor tardo demasiado en responder.';
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(jsonEncode({'error': failure}), 504);
    });
    addTearDown(client.close);

    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: LearnScreen(
            catalogRepository: const BundledLessonCatalogRepository(),
            progressStream: Stream.value(progress),
            onOpenLesson: (id, _) async => opened.add(id),
          ),
          floatingActionButton: ChatbotFab(loadProgress: () async => progress),
        ),
      ));
      await tester.pumpAndSettle();

      void expectProgress() {
        expect(find.text('1 de 30 lecciones completadas'), findsOneWidget);
        expect(find.text('320'), findsOneWidget);
        expect(find.text('Familia'), findsOneWidget);
      }

      expectProgress();
      expect(requests, isEmpty);
      await tester.tap(find.byType(ChatbotFab));
      await tester.pumpAndSettle();
      expect(find.text('Tutor de quechua'), findsOneWidget);
      expect(requests, isEmpty);

      await tester.tap(find.text('¿Cómo se saluda en quechua?'));
      await tester.pumpAndSettle();
      expect(find.text(failure, findRichText: true), findsOneWidget);
      expect(requests, hasLength(1));
      expect(requests.single.url.path, '/api/chatbot');
      final payload = jsonDecode(requests.single.body) as Map<String, dynamic>;
      final context = payload['context'] as Map<String, dynamic>;
      expect(context['lessonNumber'], 2);
      expect(context['totalXp'], 320);
      expect(context.keys, isNot(contains('uid')));
      expect(context.keys, isNot(contains('email')));
      expect(requests.single.body, isNot(contains(progress.uid)));
      expect(requests.single.body, isNot(contains(progress.email)));

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text('Tutor de quechua'), findsNothing);
      expectProgress();
      await tester.tap(find.text('Continuar'));
      expect(opened, [2]);
      expect(requests, hasLength(1));
    }, () => client);
  });
}
