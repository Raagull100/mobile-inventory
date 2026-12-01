import 'auth_user.dart';

class MeResponse {
  const MeResponse({required this.user});

  final AuthUser user;

  factory MeResponse.fromJson(Map<String, dynamic> json) =>
      MeResponse(user: AuthUser.fromJson(json['user']));
}
