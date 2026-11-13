import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/backend/backend_failure.dart';
import '../../services/backend/rewards_trial_api.dart';
import '../../services/backend/rewards_trial_models.dart';
import '../../services/backend/rewards_trial_workflow.dart';
import '../../services/backend/session_token_provider.dart';

const _titles = {
  TrialActivity.lesson: 'Lección',
  TrialActivity.mistakes: 'Práctica de errores',
  TrialActivity.review: 'Práctica de repaso',
  TrialActivity.timed: 'Contrarreloj',
  TrialActivity.dialogue: 'Diálogo',
};

class RewardsTrialActivityPanel extends StatefulWidget {
  final RewardsTrialWorkflow workflow;
  final BackendSession session;
  final DateTime Function() clock;
  final VoidCallback? onConfirmed;

  const RewardsTrialActivityPanel(
      {super.key,
      required this.workflow,
      required this.session,
      this.clock = DateTime.now,
      this.onConfirmed});

  @override
  State<RewardsTrialActivityPanel> createState() =>
      _RewardsTrialActivityPanelState();
}

class _RewardsTrialActivityPanelState extends State<RewardsTrialActivityPanel> {
  TrialJournalEntry? _entry;
  final _draft = <String, String>{};
  String? _timedOption;
  String? _message;
  bool _busy = false;
  bool _readFailed = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    unawaited(_run(() async {}));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      await action();
    } catch (error) {
      message = _describe(error);
    }
    TrialJournalEntry? current;
    var readFailed = false;
    try {
      if (!mounted) return;
      current = await widget.workflow.load(widget.session);
    } catch (_) {
      readFailed = true;
      message = 'No pudimos leer el diario local. Recárgalo antes de enviar.';
    }
    if (!mounted) return;
    final justConfirmed = current?.phase == TrialPhase.confirmed &&
        _entry?.phase != TrialPhase.confirmed;
    setState(() {
      if (_entry?.attempt?.id != current?.attempt?.id) _draft.clear();
      if (_entry?.attempt?.id != current?.attempt?.id ||
          _entry?.nextSequence != current?.nextSequence ||
          current?.phase != TrialPhase.active) {
        _timedOption = null;
      }
      _entry = current;
      _readFailed = readFailed;
      _message = message;
      _busy = false;
    });
    if (justConfirmed) widget.onConfirmed?.call();
    _ticker?.cancel();
    if (current?.phase == TrialPhase.active && _secondsLeft > 0) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_secondsLeft == 0) timer.cancel();
        setState(() {});
      });
    }
  }

  String _describe(Object error) => switch (error) {
        TrialJournalConflict() =>
          'El diario cambió en otra instancia. Se recargó su estado.',
        TrialFailure(kind: TrialFailureKind.inProgress) =>
          'NestJS indica que el contrarreloj sigue en curso. Reintenta al terminar.',
        TrialFailure(kind: TrialFailureKind.rateLimited) =>
          'Hay demasiados intentos nuevos. Espera un minuto.',
        BackendFailure(
          kind: BackendFailureKind.timeout ||
              BackendFailureKind.network ||
              BackendFailureKind.unavailable
        ) =>
          'No recibimos confirmación del servidor. Si hay un envío pendiente, reenvía ese mismo intento.',
        BackendFailure() => error.message,
        _ => 'No pudimos completar la operación. Revisa el estado del diario.',
      };

  int get _secondsLeft {
    final end = _entry?.attempt?.playEndsAt;
    if (end == null) return 0;
    final ms = DateTime.parse(end).difference(widget.clock()).inMilliseconds;
    return ms <= 0 ? 0 : (ms + 999) ~/ 1000;
  }

  Future<void> _discard(TrialJournalEntry entry) async {
    final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('¿Descartar el registro local?'),
              content: const Text(
                  'Esto no revierte un guardado que el servidor ya haya confirmado.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Descartar'))
              ],
            ));
    if (mounted && accepted == true) {
      await _run(() => widget.workflow.discard(widget.session, entry));
    }
  }

  Widget _button(String label, VoidCallback? action) =>
      FilledButton(onPressed: _busy ? null : action, child: Text(label));

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Actividades del laboratorio',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (_busy) ...[
            const LinearProgressIndicator(),
            const Text('Procesando con el diario local…'),
            const SizedBox(height: 12),
          ],
          if (_message case final message?)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(liveRegion: true, child: Text(message)),
            ),
          if (_readFailed)
            _button('Recargar diario', () => _run(() async {}))
          else
            ..._content(),
        ],
      );

  List<Widget> _content() {
    final entry = _entry;
    if (entry == null) {
      return [
        const Text(
            'Contenido sintético. El XP solo se muestra tras confirmarlo en NestJS.'),
        for (final activity in TrialActivity.values)
          _button(
              _titles[activity]!,
              () =>
                  _run(() => widget.workflow.start(widget.session, activity))),
      ];
    }
    final body = switch (entry.phase) {
      TrialPhase.starting => [
          const Text(
              'Inicio sin confirmar. No hay un ID local para recuperar ni un premio que mostrar.'),
          _button('Descartar inicio', () => _discard(entry))
        ],
      TrialPhase.active =>
        entry.activity == TrialActivity.timed ? _timed(entry) : _untimed(entry),
      TrialPhase.pending => [
          const Text(
              'Pendiente de confirmar. Se conservaron el intento y el envío.'),
          _button('Reenviar el mismo envío',
              () => _run(() => widget.workflow.resume(widget.session)))
        ],
      TrialPhase.acknowledged => [
          Text(
              'Respuesta ${(entry.outcome as TrialAck).sequence} registrada por NestJS.'),
          _button(
              'Continuar contrarreloj',
              () => _run(
                  () => widget.workflow.acknowledge(widget.session, entry)))
        ],
      TrialPhase.confirmed => _receipt(entry),
      TrialPhase.terminal => _terminal(entry),
    };
    return [
      Text(_titles[entry.activity]!,
          style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      ...body
    ];
  }

  List<Widget> _untimed(TrialJournalEntry entry) {
    final exercises = entry.attempt!.exercises;
    return [
      const Text('En curso. El servidor evalúa las respuestas al confirmar.'),
      for (final exercise in exercises)
        _exercise(exercise, _draft[exercise.id],
            (option) => setState(() => _draft[exercise.id] = option)),
      _button(
          'Confirmar actividad',
          exercises.every((exercise) => _draft.containsKey(exercise.id))
              ? () => _run(() => widget.workflow.submit(
                  widget.session,
                  TrialComplete([
                    for (final exercise in exercises)
                      TrialAnswer(exercise.id, _draft[exercise.id]!),
                  ])))
              : null),
    ];
  }

  List<Widget> _timed(TrialJournalEntry entry) {
    final exercises = entry.attempt!.exercises;
    final index = entry.nextSequence - 1;
    final remaining = _secondsLeft;
    final exercise = index < exercises.length ? exercises[index] : null;
    return [
      Text('Tiempo orientativo: $remaining s'),
      if (remaining > 0 && exercise != null) ...[
        _exercise(exercise, _timedOption,
            (option) => setState(() => _timedOption = option)),
        _button(
            'Enviar respuesta',
            _timedOption == null
                ? null
                : () => _run(() => widget.workflow.submit(
                    widget.session,
                    TrialTimedAnswer(entry.nextSequence,
                        TrialAnswer(exercise.id, _timedOption!))))),
      ] else if (remaining > 0)
        const Text(
            'Todas las respuestas se registraron. Espera al cierre de la ventana.'),
      _button(
          'Confirmar contrarreloj',
          remaining > 0
              ? null
              : () => _run(() =>
                  widget.workflow.submit(widget.session, TrialComplete(null)))),
    ];
  }

  Widget _exercise(TrialExercise exercise, String? chosen,
          ValueChanged<String> select) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(exercise.prompt),
          Wrap(spacing: 8, children: [
            for (final option in exercise.options)
              ChoiceChip(
                  label: Text(option.label),
                  selected: chosen == option.id,
                  onSelected: _busy ? null : (_) => select(option.id))
          ]),
        ]),
      );

  List<Widget> _receipt(TrialJournalEntry entry) {
    final receipt = entry.outcome as TrialReceipt;
    return [
      Text('${receipt.xpEarned} XP confirmados',
          style: Theme.of(context).textTheme.headlineSmall),
      Text('Puntaje: ${receipt.score}'),
      if (receipt.remainingToday case final remaining?)
        Text('Cupo restante al confirmar: $remaining XP'),
      _button('Cerrar recibo',
          () => _run(() => widget.workflow.acknowledge(widget.session, entry))),
    ];
  }

  List<Widget> _terminal(TrialJournalEntry entry) => [
        Text(switch (entry.failure) {
          TrialFailureKind.expired => 'El intento venció sin confirmarse.',
          TrialFailureKind.conflict =>
            'El servidor ya registró otro contenido para este intento. No se reenviará automáticamente.',
          TrialFailureKind.windowClosed =>
            'La ventana cerró antes de aceptar esa respuesta.',
          _ => 'El servidor rechazó el envío.',
        }),
        if (entry.failure == TrialFailureKind.windowClosed &&
            entry.command is TrialTimedAnswer)
          _button(
              'Conservar respuestas aceptadas',
              () => _run(
                  () => widget.workflow.acknowledge(widget.session, entry)))
        else
          _button('Descartar registro local', () => _discard(entry)),
      ];
}
