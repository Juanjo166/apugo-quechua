import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/backend/backend_failure.dart';
import '../../services/backend/rewards_trial_api.dart';
import '../../services/backend/rewards_trial_models.dart';
import '../../services/backend/session_token_provider.dart';

const _periodLabels = {
  TrialPeriod.all: 'General',
  TrialPeriod.weekly: 'Semanal',
};

/// Panel de ranking del laboratorio. Solo lee de NestJS; nunca muta saldos
/// ni reenvia actividades por una falla propia.
class RewardsTrialRankingPanel extends StatefulWidget {
  final RewardsTrialApi api;
  final BackendSession session;
  final Listenable? refreshSignal;

  const RewardsTrialRankingPanel(
      {super.key, required this.api, required this.session, this.refreshSignal});

  @override
  State<RewardsTrialRankingPanel> createState() =>
      _RewardsTrialRankingPanelState();
}

class _RewardsTrialRankingPanelState extends State<RewardsTrialRankingPanel> {
  TrialPeriod _period = TrialPeriod.all;
  int _requestId = 0;
  TrialRanking? _ranking;
  Object? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal?.addListener(_onSignal);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant RewardsTrialRankingPanel old) {
    super.didUpdateWidget(old);
    if (old.refreshSignal != widget.refreshSignal) {
      old.refreshSignal?.removeListener(_onSignal);
      widget.refreshSignal?.addListener(_onSignal);
    }
    if (old.session.uid != widget.session.uid ||
        old.session.generation != widget.session.generation) {
      // Otra cuenta no debe ver el ranking cargado para la sesion anterior.
      setState(() {
        _ranking = null;
        _error = null;
      });
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_onSignal);
    super.dispose();
  }

  void _onSignal() => unawaited(_load());

  void _selectPeriod(TrialPeriod period) {
    if (period == _period) return;
    setState(() => _period = period);
    unawaited(_load());
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ranking = await widget.api.ranking(widget.session, _period);
      // Una respuesta tardia de un periodo o sesion anterior no se aplica.
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _ranking = ranking;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  String _describe(Object error) => switch (error) {
        BackendFailure(
          kind: BackendFailureKind.timeout ||
              BackendFailureKind.network ||
              BackendFailureKind.unavailable
        ) =>
          'No pudimos consultar el ranking. Reintenta.',
        BackendFailure() => error.message,
        _ => 'No pudimos leer el ranking.',
      };

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Ranking', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          SegmentedButton<TrialPeriod>(
            segments: [
              for (final period in TrialPeriod.values)
                ButtonSegment(value: period, label: Text(_periodLabels[period]!))
            ],
            selected: {_period},
            onSelectionChanged: (selection) => _selectPeriod(selection.first),
          ),
          const SizedBox(height: 12),
          ..._content(),
        ],
      );

  List<Widget> _content() {
    if (_loading && _ranking == null && _error == null) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_error != null) {
      return [
        Semantics(liveRegion: true, child: Text(_describe(_error!))),
        const SizedBox(height: 8),
        FilledButton(
            onPressed: _loading ? null : _load, child: const Text('Reintentar')),
      ];
    }
    final ranking = _ranking;
    if (ranking == null) return const [];
    if (ranking.entries.isEmpty) {
      return const [Text('Todavia no hay datos de ranking para este periodo.')];
    }
    final hasSelf = ranking.entries.any((row) => row.isMe);
    return [
      if (ranking.weekStart case final weekStart?)
        Text('Semana desde $weekStart',
            style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 8),
      for (final row in ranking.entries)
        Card(
          color: row.isMe
              ? Theme.of(context).colorScheme.secondaryContainer
              : null,
          child: ListTile(
            leading: Text('#${row.position}'),
            title: Text(row.displayName),
            subtitle: Text('Racha: ${row.streak}'),
            trailing: Text('${row.xp} XP'),
          ),
        ),
      if (!hasSelf)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
              'No apareces en este top. No inventamos una posicion fuera de la lista.'),
        ),
    ];
  }
}
