import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
import '../../../core/storage/token_store.dart';
import '../models/auth_user.dart';
import '../models/login_response.dart';
import '../models/me_response.dart';

class AuthRepository {
  const AuthRepository({required this.apiClient, required this.tokenStore});

  final ApiClient apiClient;
  final TokenStore tokenStore;

  Future<AuthUser> login(String email, String password) async {
    final json = await apiClient.postJson(
      ApiPaths.authLogin,
      authenticated: false,
      skipUnauthorizedHandler: true,
      body: {'email': email.trim(), 'password': password},
    );
    final result = LoginResponse.fromJson(json);
    await tokenStore.write(result.token);
    return result.user;
  }

  Future<AuthUser> fetchMe() async {
    final json = await apiClient.getJson(ApiPaths.authMe);
    return MeResponse.fromJson(json).user;
  }

  Future<String?> readToken() => tokenStore.read();
  Future<void> clearToken() => tokenStore.clear();
  Future<bool> clearTokenIfMatches(String token) =>
      tokenStore.clearIfMatches(token);
}
