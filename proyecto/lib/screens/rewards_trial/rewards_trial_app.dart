import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/backend/rewards_trial_access.dart';
import '../../services/backend/rewards_trial_config.dart';
import '../../services/backend/rewards_trial_workflow.dart';
import '../../services/backend/session_token_provider.dart';
import '../../widgets/profile_access_gate.dart';
import 'rewards_trial_activity_panel.dart';
import 'rewards_trial_ranking_panel.dart';

class RewardsTrialApp extends StatefulWidget {
  final RewardsTrialAccess access;
  final RewardsTrialWorkflow? workflow;
  const RewardsTrialApp({super.key, required this.access, this.workflow});

  @override
  State<RewardsTrialApp> createState() => _RewardsTrialAppState();
}

class _RewardsTrialAppState extends State<RewardsTrialApp> {
  late final Stream<BackendSession?> _sessions = widget.access.sessions;

  @override
  void dispose() {
    unawaited(widget.access.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ApuGO | Laboratorio',
        theme: ThemeData(colorSchemeSeed: const Color(0xff2f7455)),
        home: StreamBuilder<BackendSession?>(
          stream: _sessions,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const _TrialPage(
                  child: Text('No pudimos comprobar la sesion demo.'));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const _TrialPage(child: CircularProgressIndicator());
            }
            final session = snapshot.data;
            if (session == null) return _TrialLogin(access: widget.access);
            return ProfileAccessGate(
              key: ValueKey((session.uid, session.generation)),
              prepare: () => widget.access.prepare(session),
              onSignOut: widget.access.signOut,
              homeBuilder: (_) => _TrialHome(
                  access: widget.access,
                  workflow: widget.workflow,
                  session: session),
            );
          },
        ),
      );
}

class _TrialHome extends StatefulWidget {
  final RewardsTrialAccess access;
  final RewardsTrialWorkflow? workflow;
  final BackendSession session;
  const _TrialHome(
      {required this.access, required this.workflow, required this.session});

  @override
  State<_TrialHome> createState() => _TrialHomeState();
}

class _TrialHomeState extends State<_TrialHome> {
  final _rankingRefresh = ValueNotifier<int>(0);

  @override
  void dispose() {
    _rankingRefresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _TrialPage(
          child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Cuenta SQL preparada'),
          const SizedBox(height: 12),
          if (widget.workflow case final workflow?)
            RewardsTrialActivityPanel(
                workflow: workflow,
                session: widget.session,
                onConfirmed: () => _rankingRefresh.value++),
          if (widget.workflow case final workflow?) ...[
            const SizedBox(height: 24),
            RewardsTrialRankingPanel(
                api: workflow.api,
                session: widget.session,
                refreshSignal: _rankingRefresh),
          ],
          const SizedBox(height: 16),
          TextButton(
              onPressed: () async {
                try {
                  await widget.access.signOut();
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('No pudimos cerrar la sesion demo.')));
                  }
                }
              },
              child: const Text('Cerrar sesion')),
        ],
      ));
}

class _TrialPage extends StatelessWidget {
  final Widget child;
  const _TrialPage({required this.child});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Laboratorio local de ApuGO')),
        body: SafeArea(
            child: Center(
                child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400), child: child),
        ))),
      );
}

class _TrialLogin extends StatefulWidget {
  final RewardsTrialAccess access;
  const _TrialLogin({required this.access});

  @override
  State<_TrialLogin> createState() => _TrialLoginState();
}

class _TrialLoginState extends State<_TrialLogin> {
  final _password = TextEditingController();
  String _email = rewardsTrialIdentities.values.first;
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _password.text.isEmpty) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.access.signIn(_email, _password.text);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) {
        _password.clear();
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => _TrialPage(
          child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Solo cuentas sinteticas. No uses credenciales reales.'),
          const SizedBox(height: 16),
          DropdownButton<String>(
            isExpanded: true,
            value: _email,
            items: [
              for (final email in rewardsTrialIdentities.values)
                DropdownMenuItem(value: email, child: Text(email))
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) setState(() => _email = value);
                  },
          ),
          TextField(
              controller: _password,
              obscureText: true,
              enabled: !_busy,
              decoration:
                  const InputDecoration(labelText: 'Clave de la cuenta demo'),
              onSubmitted: (_) => _submit()),
          const SizedBox(height: 16),
          if (_failed)
            const Text(
                'No pudimos iniciar la sesion demo. Comprueba la clave y el emulador.'),
          FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Conectando...' : 'Entrar al laboratorio')),
        ],
      ));
}
