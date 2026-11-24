import 'backend_config.dart';

const rewardsTrialProject = 'demo-apugo';
const rewardsTrialWebOrigin = 'http://127.0.0.1:8081';
const rewardsTrialIdentities = {
  'synthetic-flutter-owner': 'trial-owner@apugo.invalid',
  'synthetic-flutter-peer': 'trial-peer@apugo.invalid',
};

class RewardsTrialConfig {
  final BackendConfig backend;
  const RewardsTrialConfig._(this.backend);

  static RewardsTrialConfig? resolve({
    required String flag,
    required bool debug,
    required bool web,
    required bool android,
    required String projectId,
    required String apiBaseUrl,
    String? webOrigin,
  }) {
    if (flag == 'false') return null;
    final expectedApi = web ? 'http://127.0.0.1:3002' : 'http://10.0.2.2:3002';
    if (flag != 'true' ||
        !debug ||
        web == android ||
        projectId != rewardsTrialProject ||
        apiBaseUrl != expectedApi ||
        (web && webOrigin != rewardsTrialWebOrigin)) {
      throw StateError('Configuracion no valida para el laboratorio local.');
    }
    return RewardsTrialConfig._(
        BackendConfig.parse(apiBaseUrl, allowLocalHttp: true));
  }
}
