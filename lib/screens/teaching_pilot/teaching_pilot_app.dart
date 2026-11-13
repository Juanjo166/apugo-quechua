import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/backend/backend_failure.dart';
import '../../services/backend/firebase_session_token_provider.dart';
import '../../services/backend/session_token_provider.dart';
import '../../services/backend/teaching_pilot_api.dart';
part 'teaching_pilot_views.dart';
part 'teaching_pilot_editors.dart';

abstract interface class TeachingAccess {
  Stream<BackendSession?> get sessions;
  Future<String> role(BackendSession session);
  Future<PilotJson> request(BackendSession session, String path,
      {String method, PilotJson? body, String? cursor});
  Future<void> signIn(String account, String password);
  Future<void> signOut();
  Future<void> dispose();
}

const _accounts = {
  'admina': 'Administración A',
  'adminb': 'Administración B',
  'teachera': 'Profesor A',
  'teacherb': 'Profesor B',
  'studenta': 'Estudiante A',
  'studentb': 'Estudiante B',
  'studentnodata': 'Estudiante sin datos',
  'studentinactive': 'Estudiante inactivo',
  'studentoutside': 'Estudiante sin grupo',
};

class FirebaseTeachingAccess implements TeachingAccess {
  final FirebaseAuth _auth;
  final FirebaseSessionTokenProvider _tokens;
  late final TeachingPilotApi _api;

  FirebaseTeachingAccess(this._auth, String origin)
      : _tokens = FirebaseSessionTokenProvider(_auth) {
    _api = TeachingPilotApi(origin, _tokens);
  }

  @override
  Stream<BackendSession?> get sessions =>
      _auth.authStateChanges().map((_) => _tokens.captureSession());

  @override
  Future<void> signIn(String account, String password) async {
    if (!_accounts.containsKey(account)) {
      throw StateError('Cuenta no permitida.');
    }
    await _auth.signInWithEmailAndPassword(
        email: '$account@teaching.apugo.invalid', password: password);
  }

  @override
  Future<String> role(BackendSession session) {
    if (!_accounts.keys.any((account) =>
        _auth.currentUser?.email == '$account@teaching.apugo.invalid')) {
      throw const BackendFailure(BackendFailureKind.accountInactive);
    }
    return _api.role(session);
  }

  @override
  Future<PilotJson> request(BackendSession session, String path,
          {String method = 'GET', PilotJson? body, String? cursor}) =>
      _api.request(session, path, method: method, body: body, cursor: cursor);

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> dispose() => _tokens.dispose();
}

class TeachingPilotApp extends StatefulWidget {
  final TeachingAccess access;
  const TeachingPilotApp({super.key, required this.access});

  @override
  State<TeachingPilotApp> createState() => _TeachingPilotAppState();
}

class _TeachingPilotAppState extends State<TeachingPilotApp> {
  late final _sessions = widget.access.sessions;

  @override
  void dispose() {
    unawaited(widget.access.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ApuGO | Piloto docente',
        theme: ThemeData(
          colorSchemeSeed: const Color(0xff267456),
          scaffoldBackgroundColor: const Color(0xfff4f7f3),
          useMaterial3: true,
        ),
        home: StreamBuilder<BackendSession?>(
          stream: _sessions,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Scaffold(
                  body: Center(child: Text('No pudimos comprobar la sesión.')));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                  body: Center(child: CircularProgressIndicator()));
            }
            final session = snapshot.data;
            return session == null
                ? _Login(access: widget.access)
                : Navigator(
                    key: ValueKey((session.uid, session.generation)),
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => TeachingWorkspace(
                        access: widget.access,
                        session: session,
                      ),
                    ),
                  );
          },
        ),
      );
}

class _Login extends StatefulWidget {
  final TeachingAccess access;
  const _Login({required this.access});

  @override
  State<_Login> createState() => _LoginState();
}

class _LoginState extends State<_Login> {
  final _password = TextEditingController();
  String _account = _accounts.keys.first;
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
      await widget.access.signIn(_account, _password.text);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ApuGO · Piloto docente')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Entrar al piloto',
                        style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    const Text(
                        'Entorno local. Usa solo cuentas y claves sintéticas.'),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      initialValue: _account,
                      decoration:
                          const InputDecoration(labelText: 'Cuenta de prueba'),
                      items: [
                        for (final a in _accounts.entries)
                          DropdownMenuItem(value: a.key, child: Text(a.value))
                      ],
                      onChanged: _busy
                          ? null
                          : (value) => setState(() => _account = value!),
                    ),
                    TextField(
                        controller: _password,
                        obscureText: true,
                        enabled: !_busy,
                        decoration:
                            const InputDecoration(labelText: 'Clave demo'),
                        onSubmitted: (_) => _submit()),
                    if (_failed)
                      const Text(
                          'No se pudo iniciar sesión. Revisa la cuenta, la clave y el emulador.'),
                    const SizedBox(height: 16),
                    FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(_busy ? 'Conectando…' : 'Entrar')),
                  ]),
            ),
          ),
        ),
      );
}
