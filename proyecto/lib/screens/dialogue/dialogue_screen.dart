import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../data/dialogue_data.dart';
import '../../services/audio_service.dart';
import '../../services/firestore_service.dart';
import '../../services/pronunciation_service.dart';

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

  Widget _buildCompletionDialog(int earnedXp) {
    final percentage = _totalChoices == 0
        ? 0
        : (_correctAnswers / _totalChoices * 100).round();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icono y título
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: percentage >= 70
                    ? AppColors.success.withValues(alpha: 0.2)
                    : Colors.orange.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                percentage >= 70 ? Icons.celebration : Icons.thumb_up,
                size: 40,
                color: percentage >= 70 ? AppColors.success : Colors.orange,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              percentage >= 70 ? '¡Excelente!' : '¡Buen intento!',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Completaste el diálogo',
              style: TextStyle(fontSize: 16, color: context.textSecondary),
            ),
            const SizedBox(height: 24),

            // Estadísticas
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildStatColumn(
                  Icons.check_circle,
                  '$_correctAnswers/$_totalChoices',
                  'Correctas',
                  AppColors.success,
                ),
                _buildStatColumn(
                  Icons.star,
                  '+$earnedXp',
                  'XP',
                  Colors.amber,
                ),
                _buildStatColumn(
                  Icons.percent,
                  '$percentage%',
                  'Precisión',
                  Colors.blue,
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Botón continuar
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop(); // Cerrar diálogo
                  Navigator.of(context).pop(); // Volver a lista de diálogos
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Continuar',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatColumn(
    IconData icon,
    String value,
    String label,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(label,
            style: TextStyle(fontSize: 12, color: context.textSecondary)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentStep =
        _currentStepIndex < _steps.length ? _steps[_currentStepIndex] : null;
    final progress = (_currentStepIndex + 1) / _steps.length;

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: context.iconDefault),
          onPressed: () => _showExitConfirmation(),
        ),
        title: Column(
          children: [
            Text(
              widget.dialogueTitle,
              style: TextStyle(
                color: context.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor:
                    context.isDark ? Colors.grey.shade700 : Colors.grey[300],
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.success),
                minHeight: 6,
              ),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: ResponsiveBody(
        maxWidth: 600,
        child: Column(
          children: [
            // Historial de conversación
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: _conversationHistory.length,
                itemBuilder: (context, index) {
                  final item = _conversationHistory[index];
                  return _buildConversationItem(item);
                },
              ),
            ),

            // Área de interacción
            if (currentStep != null) _buildInteractionArea(currentStep),
          ],
        ),
      ),
    );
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

  Widget _buildNarration(Map<String, dynamic> item) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Text(item['image'] ?? '📝', style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              item['text'],
              style: TextStyle(
                fontSize: 15,
                color: Colors.blue[800],
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNpcMessage(Map<String, dynamic> item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12, right: 50),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.purple.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(item['avatar'] ?? '👤',
                  style: const TextStyle(fontSize: 24)),
            ),
          ),
          const SizedBox(width: 8),
          // Mensaje
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['speaker'] ?? 'NPC',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecondary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item['quechua'],
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              PronunciationService().speak(item['quechua']);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.purple.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.volume_up,
                                color: Colors.purple[600],
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item['spanish'],
                        style: TextStyle(
                            fontSize: 14, color: context.textSecondary),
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

    return Container(
      margin: const EdgeInsets.only(bottom: 12, left: 50),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Tú',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecondary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isCorrect ? AppColors.success : AppColors.error,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        item['quechua'],
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item['spanish'],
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
          const SizedBox(width: 8),
          // Avatar usuario
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isCorrect
                  ? AppColors.success.withValues(alpha: 0.2)
                  : AppColors.error.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isCorrect ? Icons.check : Icons.close,
              color: isCorrect ? AppColors.success : AppColors.error,
            ),
          ),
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

  Widget _buildChoiceArea(Map<String, dynamic> step) {
    final options = step['options'] as List<dynamic>;

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.cardColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: context.isDark ? 0.2 : 0.1,
              ),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                step['prompt'],
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              ...options.map((option) {
                final opt = option as Map<String, dynamic>;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _handleOptionSelected(opt),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          border: Border.all(color: context.borderColor),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              opt['quechua'],
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              opt['spanish'],
                              style: TextStyle(
                                fontSize: 14,
                                color: context.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackArea() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isCorrect
            ? (context.isDark
                ? AppColors.success.withValues(alpha: 0.15)
                : AppColors.successLight)
            : (context.isDark
                ? AppColors.error.withValues(alpha: 0.15)
                : AppColors.errorLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  _isCorrect ? Icons.check_circle : Icons.info,
                  color: _isCorrect ? AppColors.success : AppColors.error,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _isCorrect ? '¡Correcto!' : 'Casi, sigue practicando',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _isCorrect ? AppColors.success : AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  if (_currentStepIndex >= _steps.length - 1) {
                    _finishDialogue();
                  } else {
                    _continueDialogue();
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      _isCorrect ? AppColors.success : AppColors.error,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  _currentStepIndex >= _steps.length - 1
                      ? 'Finalizar'
                      : 'Continuar',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContinueButton() {
    final isLastStep = _currentStepIndex >= _steps.length - 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: context.isDark ? 0.2 : 0.1,
            ),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () {
              if (isLastStep) {
                _finishDialogue();
              } else {
                _continueDialogue();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              isLastStep ? 'Finalizar' : 'Continuar',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showExitConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Salir del diálogo?'),
        content: const Text('Perderás tu progreso en esta conversación.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text(
              'Salir',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}
