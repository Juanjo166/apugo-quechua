// Auditoría de dimensiones para teléfonos Android: cada pantalla se monta en
// tamaños reales de dispositivo (pequeño, típico y grande), en claro y oscuro,
// y con letra grande del sistema. Lección, contrarreloj y repaso leen
// Firebase al abrir, así que se revisan en el emulador. Un desbordamiento de Flutter hace fallar
// la prueba, así que cubre recortes, filas que no caben y textos cortados.
import 'package:duolingo_clone/core/theme/app_theme.dart';
import 'package:duolingo_clone/models/user_progress.dart';
import 'package:duolingo_clone/screens/dialogue/dialogue_screen.dart';
import 'package:duolingo_clone/screens/dialogue/dialogues_list_screen.dart';
import 'package:duolingo_clone/screens/auth/login_screen.dart';
import 'package:duolingo_clone/screens/chatbot/chatbot_screen.dart';
import 'package:duolingo_clone/screens/home/home_screen.dart';
import 'package:duolingo_clone/screens/lesson/lesson_complete_screen.dart';
import 'package:duolingo_clone/screens/learn/learn_screen.dart';
import 'package:duolingo_clone/screens/offline/offline_study_screen.dart';
import 'package:duolingo_clone/services/lesson_catalog_repository.dart';
import 'package:duolingo_clone/services/offline_progress_store.dart';
import 'package:duolingo_clone/widgets/exercise_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tamaños lógicos de teléfonos Android habituales.
const _phones = {
  'pequeño 320x568': Size(320, 568),
  'típico 360x740': Size(360, 740),
  'grande 412x915': Size(412, 915),
};

final _progress = UserProgress(
  uid: 'android',
  email: 'android@example.invalid',
  totalXp: 340,
  streak: 3,
  hearts: 4,
  lessonsProgress: {
    for (var i = 1; i <= 4; i++) i: LessonProgress(isCompleted: true),
  },
);

/// Ejercicio de práctica completo con las piezas compartidas, en el estado
/// más cargado: respuesta incorrecta con una solución larga.
Widget _exercise() => Scaffold(
      appBar: ExerciseTopBar(
        progress: 0.4,
        onClose: () {},
        trailing: const Row(mainAxisSize: MainAxisSize.min, children: [
          ExerciseCounter(
              icon: Icons.timer_rounded, value: '56s', color: Colors.purple),
          SizedBox(width: 14),
          ExerciseCounter(
              icon: Icons.bolt_rounded, value: '120', color: Colors.amber),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Wrap(spacing: 8, runSpacing: 8, children: [
                  ExerciseTag(
                      icon: Icons.replay_rounded,
                      label: 'Fallada 3 veces',
                      color: Colors.red),
                  ExerciseTag(
                      icon: Icons.menu_book_rounded,
                      label: 'Lección 12 · Partes del cuerpo humano',
                      color: Colors.orange),
                ]),
                const SizedBox(height: 16),
                const ExerciseHeading(
                    kicker: 'Elige la respuesta correcta',
                    question: '¿Cómo se dice "Buenos días, ¿cómo estás?"?',
                    image: '🌄'),
                const SizedBox(height: 24),
                for (final (i, s) in const [
                  'Allin p\'unchaw, imaynallam kachkanki',
                  'Allin tuta',
                  'Tupananchikkama'
                ].indexed)
                  ExerciseOption(
                    text: s,
                    number: i + 1,
                    state: i == 0 ? OptionState.correct : OptionState.wrong,
                  ),
                ExerciseSentenceBuilder(
                  selected: const ['Ñuqa', 'yachachkani'],
                  available: const [
                    'runasimita',
                    'kunan',
                    'punchaw',
                    'allinta'
                  ],
                  locked: false,
                  onAdd: (_) {},
                  onRemove: (_) {},
                ),
              ],
            ),
          ),
        ),
        ExerciseFeedbackPanel(
          showResult: true,
          isCorrect: false,
          correctAnswer: 'Allin p\'unchaw, imaynallam kachkanki',
          canCheck: true,
          onCheck: () {},
          onContinue: () {},
        ),
      ]),
    );

Widget _result() => ExerciseResultView(
      icon: Icons.emoji_events_rounded,
      color: Colors.amber,
      title: '¡Repaso perfecto!',
      subtitle: 'Sin errores. Tu quechua está en forma.',
      stats: const [
        ResultStat(Icons.bolt_rounded, '150', 'XP total', Colors.amber),
        ResultStat(
            Icons.check_circle_rounded, '15/15', 'Correctas', Colors.green),
        ResultStat(
            Icons.track_changes_rounded, '100%', 'Precisión', Colors.blue),
      ],
      primaryText: 'Practicar de nuevo',
      onPrimary: () {},
      secondaryText: 'Volver al menú',
      onSecondary: () {},
    );

final _screens = <String, Widget Function()>{
  'camino de lecciones': () => LearnScreen(
        catalogRepository: const BundledLessonCatalogRepository(),
        progressStream: Stream.value(_progress),
        onOpenLesson: (_, __) async {},
      ),
  'barra inferior': () => const HomeScreen(pages: [
        Center(child: Text('Aprender')),
        Center(child: Text('Practicar')),
        Center(child: Text('Ranking')),
        Center(child: Text('Perfil')),
      ]),
  'ejercicio de práctica': _exercise,
  'resultado de práctica': _result,
  'lista de diálogos': () => const DialoguesListScreen(),
  'conversación': () =>
      const DialogueScreen(dialogueId: 1, dialogueTitle: 'Saludos en la Calle'),
  'lección completada': () => const LessonCompleteScreen(
      xpEarned: 120,
      correctAnswers: 7,
      totalQuestions: 8,
      lessonTitle: 'Saludos y despedidas'),
  'inicio de sesión': () => const LoginScreen(),
  'tutor IA': () => const ChatbotScreen(),
  'estudio sin conexión': () => OfflineStudyScreen(
        progress: const OfflineProgress(totalXp: 340, completedLessons: 4),
        onReconnect: () {},
        onSignOut: () {},
      ),
};

void main() {
  for (final phone in _phones.entries) {
    for (final scale in const [1.0, 1.3]) {
      for (final dark in const [false, true]) {
        for (final screen in _screens.entries) {
          final name = '${screen.key} · ${phone.key} · letra x$scale'
              '${dark ? ' · oscuro' : ''}';
          testWidgets(name, (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = phone.value;
            // Muesca y barra de gestos de un Android de borde a borde.
            tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
            addTearDown(tester.view.reset);

            await tester.pumpWidget(MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: screen.value(),
            ));
            await tester.pump(const Duration(milliseconds: 600));
            await tester.pump(const Duration(seconds: 2));

            // Si algo desborda, Flutter lo reporta y la prueba falla con el
            // widget exacto que no cupo.
            expect(find.byType(MaterialApp), findsOneWidget);
          });
        }
      }
    }
  }
}
