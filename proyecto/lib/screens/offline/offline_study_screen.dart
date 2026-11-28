import 'package:flutter/material.dart';

import '../../data/lesson_data.dart';
import '../../services/offline_progress_store.dart';

class OfflineStudyScreen extends StatelessWidget {
  const OfflineStudyScreen({
    super.key,
    required this.progress,
    required this.onReconnect,
    required this.onSignOut,
    this.signingOut = false,
    this.signOutError,
  });

  final OfflineProgress progress;
  final VoidCallback onReconnect;
  final VoidCallback onSignOut;
  final bool signingOut;
  final String? signOutError;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Estudio sin conexión')),
        body: SafeArea(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: LessonData.lessons.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                final count = progress.completedLessons;
                final lessons =
                    count == 1 ? 'lección completada' : 'lecciones completadas';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Último progreso guardado',
                        style: Theme.of(context).textTheme.titleMedium),
                    Text('${progress.totalXp} XP · $count $lessons'),
                    const SizedBox(height: 8),
                    const Text(
                        'Practica con el contenido incluido en la app. No se guardan respuestas ni se gana XP.'),
                    const Text(
                        'El tutor, el ranking y el audio remoto necesitan conexión.'),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                            onPressed: signingOut ? null : onReconnect,
                            child: const Text('Reintentar conexión')),
                        TextButton(
                            onPressed: signingOut ? null : onSignOut,
                            child: const Text('Cerrar sesión')),
                      ],
                    ),
                    if (signOutError != null) Text(signOutError!),
                    const Divider(),
                  ],
                );
              }
              final lesson = LessonData.lessons[index - 1];
              return ListTile(
                title: Text(lesson['title'] as String),
                subtitle: Text(lesson['subtitle'] as String),
                trailing: const Icon(Icons.chevron_right),
                onTap: signingOut
                    ? null
                    : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => _OfflinePracticeScreen(
                                    lessonId: lesson['id'] as int,
                                    title: lesson['title'] as String,
                                  )),
                        ),
              );
            },
          ),
        ),
      );
}

class _OfflinePracticeScreen extends StatefulWidget {
  const _OfflinePracticeScreen({required this.lessonId, required this.title});

  final int lessonId;
  final String title;

  @override
  State<_OfflinePracticeScreen> createState() => _OfflinePracticeScreenState();
}

class _OfflinePracticeScreenState extends State<_OfflinePracticeScreen> {
  late final _questions = LessonData.getQuestions(widget.lessonId)
      .where((question) =>
          question['type'] == 'multiple' || question['type'] == 'fill')
      .where((question) =>
          question['options'] is List &&
          (question['options'] as List).contains(question['correct']))
      .toList();
  int _index = 0;
  int _correct = 0;
  String? _selected;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          if (_questions.isEmpty)
            const Text('Esta lección no tiene ejercicios para este modo.')
          else if (_index == _questions.length) ...[
            Text('Práctica terminada: $_correct/${_questions.length}',
                style: Theme.of(context).textTheme.titleLarge),
            const Text(
                'Resultado de esta sesión. No se guardó ni se otorgó XP.'),
            FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Volver al catálogo')),
          ] else ...[
            Text('Pregunta ${_index + 1} de ${_questions.length}'),
            Text(_questions[_index]['question'] as String,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            for (final option
                in (_questions[_index]['options'] as List).cast<String>())
              OutlinedButton(
                onPressed: _selected != null
                    ? null
                    : () => setState(() {
                          _selected = option;
                          if (option == _questions[_index]['correct']) {
                            _correct++;
                          }
                        }),
                child: Text(option),
              ),
            if (_selected != null) ...[
              Text(_selected == _questions[_index]['correct']
                  ? '¡Correcto!'
                  : 'Respuesta correcta: ${_questions[_index]['correct']}'),
              FilledButton(
                onPressed: () => setState(() {
                  _index++;
                  _selected = null;
                }),
                child: const Text('Continuar'),
              ),
            ],
          ],
        ]),
      ),
    );
  }
}
