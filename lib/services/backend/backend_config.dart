import 'package:flutter/foundation.dart';

import 'backend_failure.dart';

class BackendConfig {
  final Uri? baseUrl;
  bool get isEnabled => baseUrl != null;

  const BackendConfig._(this.baseUrl);

  factory BackendConfig.fromEnvironment() => BackendConfig.parse(
        const String.fromEnvironment('API_BASE_URL'),
        allowLocalHttp: !kReleaseMode,
      );

  factory BackendConfig.parse(String value, {bool allowLocalHttp = false}) {
    if (value.isEmpty) return const BackendConfig._(null);
    final uri = Uri.tryParse(value);
    if (value != value.trim() ||
        uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        (uri.hasPort && (uri.port < 1 || uri.port > 65535))) {
      throw const BackendFailure(BackendFailureKind.configuration);
    }
    final local =
        {'localhost', '127.0.0.1', '::1', '10.0.2.2'}.contains(uri.host);
    if (uri.scheme != 'https' &&
        !(allowLocalHttp && local && uri.scheme == 'http')) {
      throw const BackendFailure(BackendFailureKind.configuration);
    }
    return BackendConfig._(uri.replace(path: ''));
  }
}
