import '../../../shared/models/employee_user.dart';
import 'auth_session.dart';

enum AuthStatus {
  initializing,
  unauthenticated,
  authenticated,
}

class AuthState {
  const AuthState({
    required this.status,
    this.session,
    this.isSubmitting = false,
    this.errorMessage,
  });

  const AuthState.initializing()
      : status = AuthStatus.initializing,
        session = null,
        isSubmitting = false,
        errorMessage = null;

  const AuthState.unauthenticated({this.errorMessage})
      : status = AuthStatus.unauthenticated,
        session = null,
        isSubmitting = false;

  const AuthState.authenticated(
    AuthSession this.session, {
    this.isSubmitting = false,
    this.errorMessage,
  }) : status = AuthStatus.authenticated;

  final AuthStatus status;
  final AuthSession? session;
  final bool isSubmitting;
  final String? errorMessage;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && session != null;

  EmployeeUser? get user => session?.user;

  bool get isDeviceBound => session?.isDeviceBound == true;

  bool get isEmployeeIdVerified => session?.employeeIdVerified == true;

  AuthState copyWith({
    AuthStatus? status,
    AuthSession? session,
    bool clearSession = false,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      session: clearSession ? null : (session ?? this.session),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
