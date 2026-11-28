import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/backend/backend_failure.dart';

/// Inicio permanece fuera del arbol hasta preparar la cuenta.
class ProfileAccessGate extends StatefulWidget {
  final Future<void> Function() prepare;
  final Future<void> Function() onSignOut;
  final WidgetBuilder homeBuilder;

  const ProfileAccessGate(
      {super.key,
      required this.prepare,
      required this.onSignOut,
      required this.homeBuilder});

  @override
  State<ProfileAccessGate> createState() => _ProfileAccessGateState();
}

class _ProfileAccessGateState extends State<ProfileAccessGate> {
  bool _loading = true;
  bool _ready = false;
  bool _signingOut = false;
  Object? _error;
  String? _signOutError;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    setState(() {
      _loading = true;
      _ready = false;
      _error = null;
      _signOutError = null;
    });
    try {
      await widget.prepare();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _ready = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  Future<void> _signOut() async {
    setState(() {
      _signingOut = true;
      _signOutError = null;
    });
    try {
      await widget.onSignOut();
    } catch (_) {
      if (mounted) {
        setState(
            () => _signOutError = 'No pudimos cerrar la sesion. Reintenta.');
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.homeBuilder(context);
    final error = _error;
    final failure = error is BackendFailure ? error : null;
    final retryAllowed = !{
      BackendFailureKind.sessionExpired,
      BackendFailureKind.accountInactive,
      BackendFailureKind.configuration,
    }.contains(failure?.kind);
    return Scaffold(
      body: SafeArea(
          child: Center(
              child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_loading) ...[
              const CircularProgressIndicator(color: AppColors.primary),
              const SizedBox(height: 24),
              const Text('Preparando tu cuenta...',
                  textAlign: TextAlign.center),
            ] else ...[
              const Icon(Icons.sync_problem_rounded,
                  size: 56, color: AppColors.primary),
              const SizedBox(height: 20),
              Text(
                  failure?.message ??
                      'No pudimos preparar tu perfil. Revisa tu conexion e intenta nuevamente.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 24),
              if (retryAllowed)
                FilledButton(
                    onPressed: _signingOut ? null : _prepare,
                    child: const Text('Reintentar')),
              TextButton(
                  onPressed: _signingOut ? null : _signOut,
                  child: Text(_signingOut
                      ? 'Cerrando sesion...'
                      : failure?.kind == BackendFailureKind.sessionExpired
                          ? 'Volver a iniciar sesion'
                          : 'Cerrar sesion')),
              if (_signOutError != null)
                Text(_signOutError!, textAlign: TextAlign.center),
            ],
          ]),
        ),
      ))),
    );
  }
}
