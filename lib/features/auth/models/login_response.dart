import 'auth_user.dart';

class LoginResponse {
  const LoginResponse({required this.token, required this.user});

  final String token;
  final AuthUser user;

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    final token = json['token'];
    if (token is! String || token.isEmpty) {
      throw const FormatException('Invalid login response.');
    }
    return LoginResponse(token: token, user: AuthUser.fromJson(json['user']));
  }
}
