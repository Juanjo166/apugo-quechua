import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../data/lesson_data.dart';
import '../../services/offline_progress_store.dart';
import '../../widgets/apugo_ui.dart';
import '../../widgets/button_3d.dart';
import '../../widgets/exercise_ui.dart';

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

  static const _slate = Color(0xFF5B7083);

  Widget _header(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final count = progress.completedLessons;
    final lessons = count == 1 ? 'lección completada' : 'lecciones completadas';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _slate,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            boxShadow: [
              BoxShadow(
                  color: AppColors.depth(_slate), offset: const Offset(0, 5)),
            ],
          ),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ÚLTIMO PROGRESO GUARDADO',
                      style: AppFonts.caps.copyWith(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.85))),
                  const SizedBox(height: 6),
                  Text('${progress.totalXp} XP · $count $lessons',
                      style: text.titleLarge?.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(
                      'Practica con el contenido incluido en la app. No se guardan respuestas ni se gana XP.',
                      style: text.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9))),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.cloud_off_rounded,
                  color: Colors.white, size: 36),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Text('El tutor, el ranking y el audio remoto necesitan conexión.',
            style: text.bodySmall),
        const SizedBox(height: 14),
        Button3D(
          text: 'Reintentar conexión',
          color: AppColors.primary,
          icon: Icons.wifi_rounded,
          onPressed: signingOut ? null : onReconnect,
        ),
        const SizedBox(height: 10),
        Button3D.outlined(
          text: 'Cerrar sesión',
          onPressed: signingOut ? null : onSignOut,
        ),
        if (signOutError != null) ...[
          const SizedBox(height: 8),
          Text(signOutError!,
              style: text.bodyMedium?.copyWith(color: AppColors.error)),
        ],
        const SizedBox(height: 24),
        const ApuSectionDivider(label: 'Lecciones disponibles'),
        const SizedBox(height: 14),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.scaffoldBg,
        appBar: AppBar(
          title: const Text('Estudio sin conexión'),
          backgroundColor: context.scaffoldBg,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2),
            child: Container(height: 2, color: context.borderColor),
          ),
        ),
        body: SafeArea(
          child: ResponsiveBody(
            maxWidth: 640,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: LessonData.lessons.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) return _header(context);
                final lesson = LessonData.lessons[index - 1];
                final color = AppColors.unitColor(lesson['unit'] as int? ?? 1);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ApuPressable(
                    padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                    onTap: signingOut
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => _OfflinePracticeScreen(
                                        lessonId: lesson['id'] as int,
                                        title: lesson['title'] as String,
                                      )),
                            ),
                    child: Row(children: [
                      Container(
                        width: 44,
                        height: 44,
                        margin: const EdgeInsets.only(bottom: 3),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                                color: AppColors.depth(color),
                                offset: const Offset(0, 3)),
                          ],
                        ),
                        child: Text('${lesson['id']}',
                            style: AppFonts.button.copyWith(
                                color: Colors.white, letterSpacing: 0)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(lesson['title'] as String,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            Text(lesson['subtitle'] as String,
                                style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded,
                          color: context.textSecondary),
                    ]),
                  ),
                );
              },
            ),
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
    final text = Theme.of(context).textTheme;
    final done = _index == _questions.length;
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: ExerciseTopBar(
        progress: _questions.isEmpty ? 0 : _index / _questions.length,
        onClose: () => Navigator.of(context).pop(),
        trailing: ExerciseCounter(
            icon: Icons.check_circle_rounded,
            value: '$_correct',
            color: AppColors.success),
      ),
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 600,
          child: ListView(padding: const EdgeInsets.all(24), children: [
            if (_questions.isEmpty)
              Text('Esta lección no tiene ejercicios para este modo.',
                  style: text.titleMedium)
            else if (done) ...[
              Text('Práctica terminada: $_correct/${_questions.length}',
                  style: text.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text('Resultado de esta sesión. No se guardó ni se otorgó XP.',
                  style: text.bodyLarge),
              const SizedBox(height: 24),
              Button3D(
                  text: 'Volver al catálogo',
                  color: AppColors.primary,
                  onPressed: () => Navigator.of(context).pop()),
            ] else ...[
              Align(
                alignment: Alignment.centerLeft,
                child: ExerciseTag(
                    icon: Icons.cloud_off_rounded,
                    label: 'Sin conexión · ${widget.title}',
                    color: const Color(0xFF5B7083)),
              ),
              const SizedBox(height: 16),
              ExerciseHeading(
                kicker: 'Pregunta ${_index + 1} de ${_questions.length}',
                question: _questions[_index]['question'] as String,
              ),
              const SizedBox(height: 20),
              for (final (i, option) in (_questions[_index]['options'] as List)
                  .cast<String>()
                  .indexed)
                ExerciseOption(
                  text: option,
                  number: i + 1,
                  state: _selected == null
                      ? OptionState.idle
                      : option == _questions[_index]['correct']
                          ? OptionState.correct
                          : option == _selected
                              ? OptionState.wrong
                              : OptionState.idle,
                  onTap: _selected != null
                      ? null
                      : () => setState(() {
                            _selected = option;
                            if (option == _questions[_index]['correct']) {
                              _correct++;
                            }
                          }),
                ),
              if (_selected != null) ...[
                const SizedBox(height: 8),
                Text(
                    _selected == _questions[_index]['correct']
                        ? '¡Correcto!'
                        : 'Respuesta correcta: ${_questions[_index]['correct']}',
                    style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: _selected == _questions[_index]['correct']
                            ? AppColors.success
                            : AppColors.error)),
                const SizedBox(height: 16),
                Button3D(
                  text: 'Continuar',
                  color: AppColors.success,
                  onPressed: () => setState(() {
                    _index++;
                    _selected = null;
                  }),
                ),
              ],
            ],
          ]),
        ),
      ),
    );
  }
}
