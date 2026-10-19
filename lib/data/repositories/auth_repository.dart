import '../api/api_client.dart';
import '../models/user_model.dart';

class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  Future<({QgUser user, String accessToken, String refreshToken})>
      register({
    required String email,
    required String password,
    String firstName = '',
    String lastName = '',
  }) async {
    final data = await _api.post(
      '/auth/register',
      data: {
        'email': email,
        'password': password,
        if (firstName.isNotEmpty) 'first_name': firstName,
        if (lastName.isNotEmpty) 'last_name': lastName,
      },
    );
    return (
      user: QgUser.fromJson(_userMap(data)),
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
    );
  }

  Future<({QgUser user, String accessToken, String refreshToken})>
      login({required String email, required String password}) async {
    final data = await _api.post(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    return (
      user: QgUser.fromJson(_userMap(data)),
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
    );
  }

  Future<QgUser> me() async {
    final data = await _api.get('/auth/me');
    return QgUser.fromJson(_userMap(data));
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _api.post(
      '/auth/change-password',
      data: {'oldPassword': oldPassword, 'newPassword': newPassword},
    );
  }

  Future<QgUser> updateProfile({
    String? firstName,
    String? lastName,
  }) async {
    final payload = <String, dynamic>{};
    if (firstName != null) payload['first_name'] = firstName;
    if (lastName != null) payload['last_name'] = lastName;
    final data = await _api.put('/users/profile', data: payload);
    return QgUser.fromJson(_userMap(data));
  }

  Map<String, dynamic> _userMap(Map<String, dynamic> data) =>
      data['user'] is Map<String, dynamic>
          ? data['user'] as Map<String, dynamic>
          : data;
}
