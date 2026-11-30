import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../screens/offline/offline_study_screen.dart';
import '../services/backend/backend_failure.dart';
import '../services/offline_progress_store.dart';
import 'apugo_ui.dart';

/// Inicio permanece fuera del arbol hasta preparar la cuenta.
class ProfileAccessGate extends StatefulWidget {
  final Future<void> Function() prepare;
  final Future<void> Function() onSignOut;
  final WidgetBuilder homeBuilder;
  final Future<OfflineProgress?> Function()? loadOfflineProgress;

  /// Inicio inmediato para cuentas ya preparadas en este dispositivo: Inicio
  /// se muestra al instante y la preparación se confirma en segundo plano.
  /// Si el servidor la rechaza (cuenta inactiva, sesión expirada), Inicio se
  /// retira y se muestra el aviso como en la primera carga.
  final Future<bool> Function()? isKnownAccount;
  final Future<void> Function()? rememberAccount;
  final Future<void> Function()? forgetAccount;

  const ProfileAccessGate(
      {super.key,
      required this.prepare,
      required this.onSignOut,
      required this.homeBuilder,
      this.loadOfflineProgress,
      this.isKnownAccount,
      this.rememberAccount,
      this.forgetAccount});

  @override
  State<ProfileAccessGate> createState() => _ProfileAccessGateState();
}

class _ProfileAccessGateState extends State<ProfileAccessGate> {
  bool _loading = true;
  bool _ready = false;
  bool _signingOut = false;
  Object? _error;
  String? _signOutError;
  OfflineProgress? _offlineProgress;
  bool _studyingOffline = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    final isKnown = widget.isKnownAccount;
    var known = false;
    if (isKnown != null) {
      try {
        known = await isKnown();
      } catch (_) {
        known = false;
      }
    }
    if (!mounted) return;
    if (!known) return _prepare();
    setState(() {
      _loading = false;
      _ready = true;
    });
    try {
      await widget.prepare();
      unawaited(_remember());
    } catch (error) {
      if (!mounted) return;
      final rejected = error is BackendFailure && _authoritative(error.kind);
      if (!rejected) return; // Fallo transitorio: se reintenta al recargar.
      unawaited(widget.forgetAccount?.call().catchError((Object _) {}));
      setState(() {
        _ready = false;
        _loading = false;
        _error = error;
      });
    }
  }

  Future<void> _remember() async {
    try {
      await widget.rememberAccount?.call();
    } catch (_) {
      // Recordar la cuenta solo acelera la próxima carga.
    }
  }

  Future<void> _prepare() async {
    setState(() {
      _loading = true;
      _ready = false;
      _error = null;
      _signOutError = null;
      _offlineProgress = null;
      _studyingOffline = false;
    });
    try {
      await widget.prepare();
      if (!mounted) return;
      unawaited(_remember());
      setState(() {
        _loading = false;
        _ready = true;
      });
    } catch (error) {
      if (!mounted) return;
      OfflineProgress? offline;
      final loadOffline = widget.loadOfflineProgress;
      if (loadOffline != null && _canStudyOffline(error)) {
        try {
          offline = await loadOffline();
        } catch (_) {
          // A missing or unreadable cache leaves the original error visible.
        }
      }
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
        _offlineProgress = offline;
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
    final offlineProgress = _offlineProgress;
    if (_studyingOffline && offlineProgress != null) {
      return OfflineStudyScreen(
        progress: offlineProgress,
        onReconnect: _prepare,
        onSignOut: _signOut,
        signingOut: _signingOut,
        signOutError: _signOutError,
      );
    }
    final error = _error;
    final failure = error is BackendFailure ? error : null;
    final retryAllowed = !{
      BackendFailureKind.sessionExpired,
      BackendFailureKind.accountInactive,
      BackendFailureKind.configuration,
    }.contains(failure?.kind);
    // Mismo diseño que la carga web: el usuario ve una sola pantalla continua.
    if (_loading) return const ApuSplash(message: 'Preparando tu cuenta...');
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
              if (offlineProgress != null)
                OutlinedButton(
                  onPressed: _signingOut
                      ? null
                      : () => setState(() => _studyingOffline = true),
                  child: const Text('Estudiar sin conexión'),
                ),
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

bool _authoritative(BackendFailureKind kind) => const {
      BackendFailureKind.sessionExpired,
      BackendFailureKind.accountInactive,
      BackendFailureKind.configuration,
      BackendFailureKind.sessionChanged,
    }.contains(kind);

bool _canStudyOffline(Object error) => switch (error) {
      TimeoutException() => true,
      BackendFailure(:final kind) => const {
          BackendFailureKind.network,
          BackendFailureKind.timeout,
          BackendFailureKind.unavailable,
        }.contains(kind),
      FirebaseException(:final code) => const {
          'unavailable',
          'deadline-exceeded',
          'network-request-failed',
        }.contains(code),
      _ => false,
    };
