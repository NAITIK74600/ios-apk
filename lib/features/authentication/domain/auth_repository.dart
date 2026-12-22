import 'auth_session.dart';

abstract interface class AuthRepository {
  Future<AuthSession?> restoreSession();

  Future<AuthSession> login({
    required String identifier,
    required String password,
    String? expectedEmployeeId,
  });

  Future<AuthSession> refreshCurrentUser();

  Future<AuthSession> changePassword({
    String? currentPassword,
    required String newPassword,
  });

  Future<void> logout();

  Future<void> clearLocalSession();
}
