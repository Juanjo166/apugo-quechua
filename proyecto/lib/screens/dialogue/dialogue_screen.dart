import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../data/dialogue_data.dart';
import '../../services/audio_service.dart';
import '../../services/firestore_service.dart';
import '../../services/pronunciation_service.dart';
import '../../widgets/button_3d.dart';
import '../../widgets/exercise_ui.dart';

class DialogueScreen extends StatefulWidget {
  final int dialogueId;
  final String dialogueTitle;

  const DialogueScreen({
    super.key,
    required this.dialogueId,
    required this.dialogueTitle,
  });

  @override
  State<DialogueScreen> createState() => _DialogueScreenState();
}

class _DialogueScreenState extends State<DialogueScreen>
    with SingleTickerProviderStateMixin {
  late List<Map<String, dynamic>> _steps;
  int _currentStepIndex = 0;
  int _correctAnswers = 0;
  int _totalChoices = 0;
  bool _showFeedback = false;
  bool _isCorrect = false;
  bool _isFinishing = false;
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, dynamic>> _conversationHistory = [];
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _steps = DialogueData.getDialogueSteps(widget.dialogueId);
    _countTotalChoices();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _addCurrentStepToHistory();
    _animationController.forward();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _countTotalChoices() {
    _totalChoices =
        _steps.where((step) => step['type'] == 'user_choice').length;
  }

  void _addCurrentStepToHistory() {
    if (_currentStepIndex < _steps.length) {
      final step = _steps[_currentStepIndex];
      if (step['type'] != 'user_choice' || _showFeedback) {
        _conversationHistory.add(step);
      }
    }
  }

  void _handleOptionSelected(Map<String, dynamic> option) {
    AudioService().playTap();

    setState(() {
      _isCorrect = option['correct'] == true;
      _showFeedback = true;

      if (_isCorrect) {
        _correctAnswers++;
        AudioService().playCorrect();
      } else {
        AudioService().playWrong();
      }

      // Agregar la respuesta del usuario a la conversación
      _conversationHistory.add({
        'type': 'user_response',
        'quechua': option['quechua'],
        'spanish': option['spanish'],
        'correct': _isCorrect,
      });
    });

    // Scroll al final
    _scrollToBottom();
  }

  void _continueDialogue() {
    setState(() {
      _showFeedback = false;
      _currentStepIndex++;

      if (_currentStepIndex < _steps.length) {
        _animationController.reset();
        _addCurrentStepToHistory();
        _animationController.forward();
      }
    });

    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _finishDialogue() async {
    if (_isFinishing) return;
    setState(() => _isFinishing = true);

    // Calcular XP basado en respuestas correctas
    final dialogue = DialogueData.dialogues.firstWhere(
      (d) => d['id'] == widget.dialogueId,
      orElse: () => {'xpReward': 20},
    );

    final baseXp = dialogue['xpReward'] as int;
    // _totalChoices es 0 si el diálogo no tiene pasos de elección (p. ej. el
    // caso `default` de getDialogueSteps): 0/0 da NaN y .round() lanza.
    final earnedXp = _totalChoices == 0
        ? 0
        : (_correctAnswers / _totalChoices * baseXp).round();

    // Guardar XP. completeDialogue reduce la recompensa si ya se había hecho.
    final firestoreService = FirestoreService();
    late final int grantedXp;
    try {
      grantedXp = await firestoreService.completeDialogue(
        dialogueId: widget.dialogueId,
        xpEarned: earnedXp,
      );
    } catch (e) {
      debugPrint('Error guardando diálogo: $e');
      if (!mounted) return;
      setState(() => _isFinishing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No pudimos guardar el diálogo. Revisa tu conexión e inténtalo de nuevo.',
          ),
        ),
      );
      return;
    }

    if (!mounted) return;

    // Mostrar diálogo de finalización
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _buildCompletionDialog(grantedXp),
    );

    AudioService().playLessonComplete();
  }

  static const _green = Color(0xFF2E9E57);
  static const _gold = Color(0xFFE8A317);

  Widget _buildCompletionDialog(int earnedXp) {
    final percentage = _totalChoices == 0
        ? 0
        : (_correctAnswers / _totalChoices * 100).round();
    final good = percentage >= 70;
    final color = good ? _green : const Color(0xFFE8892B);
    final text = Theme.of(context).textTheme;

    return Dialog(
      backgroundColor: context.scaffoldBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        side: BorderSide(color: context.borderColor, width: 2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 104,
                height: 104,
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color.lerp(color, Colors.white, 0.25)!, color],
                  ),
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: [
                    BoxShadow(
                        color: AppColors.depth(color),
                        offset: const Offset(0, 6)),
                  ],
                ),
                child: Icon(
                    good ? Icons.forum_rounded : Icons.thumb_up_alt_rounded,
                    color: Colors.white,
                    size: 50),
              ),
              const SizedBox(height: 18),
              Text(good ? '¡Conversación lograda!' : '¡Buen intento!',
                  textAlign: TextAlign.center,
                  style: text.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: context.isDark
                          ? Color.lerp(color, Colors.white, 0.3)
                          : AppColors.depth(color))),
              const SizedBox(height: 4),
              Text('Completaste «${widget.dialogueTitle}»',
                  textAlign: TextAlign.center, style: text.bodyLarge),
              const SizedBox(height: 22),
              Row(children: [
                Expanded(
                  child: ResultStatCard(
                      stat: ResultStat(
                          Icons.bolt_rounded, '+$earnedXp', 'XP', _gold)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ResultStatCard(
                      stat: ResultStat(
                          Icons.check_circle_rounded,
                          '$_correctAnswers/$_totalChoices',
                          'Correctas',
                          _green)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ResultStatCard(
                      stat: ResultStat(Icons.track_changes_rounded,
                          '$percentage%', 'Precisión', AppColors.primary)),
                ),
              ]),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: Button3D(
                  text: 'Continuar',
                  color: _green,
                  onPressed: () {
                    Navigator.of(context).pop(); // Cerrar diálogo
                    Navigator.of(context).pop(); // Volver a lista de diálogos
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentStep =
        _currentStepIndex < _steps.length ? _steps[_currentStepIndex] : null;
    final progress = (_currentStepIndex + 1) / _steps.length;

    return ExerciseExitGuard(
        enabled: !_isFinishing,
        title: '¿Salir del diálogo?',
        message: 'Perderás tu progreso en esta conversación.',
        child: Scaffold(
          backgroundColor: context.scaffoldBg,
          appBar: ExerciseTopBar(
            progress: progress,
            color: _green,
            onClose: _showExitConfirmation,
            trailing: ExerciseCounter(
                icon: Icons.check_circle_rounded,
                value: '$_correctAnswers',
                color: _green),
          ),
          body: Column(
            children: [
              Expanded(
                child: ResponsiveBody(
                  maxWidth: 640,
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    itemCount: _conversationHistory.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ExerciseTag(
                                icon: Icons.forum_rounded,
                                label: 'Diálogo · ${widget.dialogueTitle}',
                                color: _green),
                          ),
                        );
                      }
                      return _buildConversationItem(
                          _conversationHistory[index - 1]);
                    },
                  ),
                ),
              ),
              if (currentStep != null) _buildInteractionArea(currentStep),
            ],
          ),
        ));
  }

  Widget _buildConversationItem(Map<String, dynamic> item) {
    switch (item['type']) {
      case 'narration':
        return _buildNarration(item);
      case 'npc_speaks':
        return _buildNpcMessage(item);
      case 'user_response':
        return _buildUserMessage(item);
      default:
        return const SizedBox.shrink();
    }
  }

  /// Color estable por personaje, a partir de su nombre.
  Color _speakerColor(String name) {
    const palette = [
      Color(0xFF7A5AC8),
      Color(0xFFE8892B),
      AppColors.primary,
      Color(0xFFD9608C),
    ];
    return palette[name.hashCode.abs() % palette.length];
  }

  Widget _avatar(String letter, Color color, {IconData? icon}) => Container(
        width: 44,
        height: 44,
        margin: const EdgeInsets.only(bottom: 3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.white, 0.2)!, color],
          ),
          boxShadow: [
            BoxShadow(
                color: AppColors.depth(color), offset: const Offset(0, 3)),
          ],
        ),
        alignment: Alignment.center,
        child: icon != null
            ? Icon(icon, color: Colors.white, size: 24)
            : Text(letter,
                style: const TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
      );

  Widget _buildNarration(Map<String, dynamic> item) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: context.borderColor, width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.auto_stories_rounded,
                color: context.primaryAction, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              item['text'],
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge
                  ?.copyWith(fontStyle: FontStyle.italic),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNpcMessage(Map<String, dynamic> item) {
    final name = '${item['speaker'] ?? 'Personaje'}';
    final color = _speakerColor(name);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, right: 48),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _avatar(name.characters.first.toUpperCase(), color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name.toUpperCase(),
                    semanticsLabel: name,
                    style: AppFonts.caps.copyWith(
                        fontSize: 11,
                        color: context.isDark
                            ? Color.lerp(color, Colors.white, 0.35)
                            : color)),
                const SizedBox(height: 4),
                // Globo con borde de 2 px y esquina inferior izquierda recta.
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomRight: Radius.circular(18),
                      bottomLeft: Radius.circular(4),
                    ),
                    border: Border.all(color: context.borderColor, width: 2),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item['quechua'],
                                style: text.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(item['spanish'], style: text.bodyMedium),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Escuchar',
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            PronunciationService().speak(item['quechua']),
                        icon: Icon(Icons.volume_up_rounded,
                            color: context.primaryAction, size: 22),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserMessage(Map<String, dynamic> item) {
    final isCorrect = item['correct'] == true;
    final color = isCorrect ? _green : AppColors.error;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14, left: 48),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('TÚ',
                    style: AppFonts.caps
                        .copyWith(fontSize: 11, color: context.textSecondary)),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(4),
                    ),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.depth(color),
                          offset: const Offset(0, 3)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        item['quechua'],
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item['spanish'],
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _avatar('', color,
              icon: isCorrect ? Icons.check_rounded : Icons.close_rounded),
        ],
      ),
    );
  }

  Widget _buildInteractionArea(Map<String, dynamic> step) {
    if (step['type'] == 'user_choice' && !_showFeedback) {
      return _buildChoiceArea(step);
    } else if (_showFeedback) {
      return _buildFeedbackArea();
    } else if (step['type'] == 'narration' || step['type'] == 'npc_speaks') {
      return _buildContinueButton();
    }
    return const SizedBox.shrink();
  }

  /// Contenedor del panel inferior, alineado al ancho de la conversación.
  Widget _bottomPanel({required Widget child, Color? color}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: color ?? context.scaffoldBg,
        border: Border(
          top: BorderSide(
              color: color == null ? context.borderColor : Colors.transparent,
              width: 2),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildChoiceArea(Map<String, dynamic> step) {
    final options = step['options'] as List<dynamic>;
    final text = Theme.of(context).textTheme;

    return FadeTransition(
      opacity: _fadeAnimation,
      child: _bottomPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(step['prompt'],
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            for (var i = 0; i < options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ExerciseChoiceCard(
                  number: i + 1,
                  onTap: () =>
                      _handleOptionSelected(options[i] as Map<String, dynamic>),
                  title: options[i]['quechua'],
                  subtitle: options[i]['spanish'],
                  titleStyle:
                      text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  subtitleStyle: text.bodyMedium,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedbackArea() {
    final tone = _isCorrect ? _green : AppColors.error;
    final toneText = context.isDark
        ? (_isCorrect ? const Color(0xFF86EFAC) : const Color(0xFFFFB4AB))
        : tone;
    final isLast = _currentStepIndex >= _steps.length - 1;
    return _bottomPanel(
      color: context.isDark
          ? tone.withValues(alpha: 0.16)
          : (_isCorrect ? AppColors.successLight : AppColors.errorLight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: context.isDark ? context.cardColor : Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                  _isCorrect ? Icons.check_rounded : Icons.close_rounded,
                  color: tone,
                  size: 36),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                _isCorrect ? '¡Correcto!' : 'Casi, sigue practicando',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(color: toneText, fontWeight: FontWeight.w700),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: Button3D(
              text: isLast ? 'Finalizar' : 'Continuar',
              color: tone,
              isLoading: _isFinishing,
              onPressed: isLast ? _finishDialogue : _continueDialogue,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContinueButton() {
    final isLastStep = _currentStepIndex >= _steps.length - 1;
    return _bottomPanel(
      child: SizedBox(
        width: double.infinity,
        child: Button3D(
          text: isLastStep ? 'Finalizar' : 'Continuar',
          color: _green,
          isLoading: _isFinishing,
          onPressed: isLastStep ? _finishDialogue : _continueDialogue,
        ),
      ),
    );
  }

  Future<void> _showExitConfirmation() async {
    if (await confirmExerciseExit(context,
            title: '¿Salir del diálogo?',
            message: 'Perderás tu progreso en esta conversación.') &&
        mounted) {
      Navigator.pop(context);
    }
  }
}
