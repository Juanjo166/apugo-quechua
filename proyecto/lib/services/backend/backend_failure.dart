enum BackendFailureKind {
  configuration,
  disabled,
  sessionExpired,
  sessionChanged,
  accountInactive,
  unavailable,
  timeout,
  network,
  invalidResponse,
  requestRejected,
}

class BackendFailure implements Exception {
  final BackendFailureKind kind;
  const BackendFailure(this.kind);

  String get message => switch (kind) {
        BackendFailureKind.configuration =>
          'La conexion con el servidor no esta bien configurada.',
        BackendFailureKind.disabled =>
          'La conexion con el servidor no esta activada.',
        BackendFailureKind.sessionExpired =>
          'Tu sesion no es valida. Vuelve a iniciar sesion.',
        BackendFailureKind.sessionChanged =>
          'La sesion cambio. Intenta nuevamente.',
        BackendFailureKind.accountInactive =>
          'Tu cuenta no tiene acceso. Contacta al administrador.',
        BackendFailureKind.unavailable =>
          'El servidor no esta disponible. Intenta nuevamente.',
        BackendFailureKind.timeout =>
          'El servidor tardo demasiado. Intenta nuevamente.',
        BackendFailureKind.network =>
          'No pudimos conectar. Revisa tu conexion.',
        BackendFailureKind.invalidResponse =>
          'No pudimos interpretar la respuesta del servidor.',
        BackendFailureKind.requestRejected =>
          'No pudimos completar la solicitud.',
      };

  // No incluir tokens, URLs ni excepciones de proveedores en logs accidentales.
  @override
  String toString() => 'BackendFailure(${kind.name})';
}
