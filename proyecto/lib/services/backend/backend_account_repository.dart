import 'backend_account.dart';
import 'backend_api_client.dart';

class BackendAccountRepository {
  final BackendApiClient _api;
  const BackendAccountRepository(this._api);

  Future<BackendAccount> bootstrap() async => BackendAccount.fromJson(
        await _api.requestAccount(AccountEndpoint.bootstrap),
      );

  Future<BackendAccount> me() async => BackendAccount.fromJson(
        await _api.requestAccount(AccountEndpoint.me),
      );
}
