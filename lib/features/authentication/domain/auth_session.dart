import '../../../core/utils/jwt_utils.dart';
import '../../../shared/models/employee_user.dart';
import '../../device/domain/registered_device_session.dart';

class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
    this.expiresIn,
    this.jwtClaims,
    this.deviceSession,
    this.employeeIdVerified = false,
    this.deviceBindingPending = false,
    this.deviceErrorMessage,
    this.isOfflineFallback = false,
  });

  final String token;
  final EmployeeUser user;
  final String? expiresIn;
  final JwtClaims? jwtClaims;
  final RegisteredDeviceSession? deviceSession;
  final bool employeeIdVerified;
  final bool deviceBindingPending;
  final String? deviceErrorMessage;
  final bool isOfflineFallback;

  /// Existing Edufyi HR backend issues a single HS256 JWT (30d TTL by default)
  /// and does not issue OAuth/JWT refresh tokens.
  bool get supportsRefreshToken => false;

  bool get isDeviceBound =>
      deviceSession != null && deviceSession!.isActive;

  DateTime? get tokenExpiresAt => jwtClaims?.expiresAt;

  String? get tokenJti => jwtClaims?.jti;

  AuthSession copyWith({
    String? token,
    EmployeeUser? user,
    String? expiresIn,
    JwtClaims? jwtClaims,
    RegisteredDeviceSession? deviceSession,
    bool clearDeviceSession = false,
    bool? employeeIdVerified,
    bool? deviceBindingPending,
    String? deviceErrorMessage,
    bool clearDeviceError = false,
    bool? isOfflineFallback,
  }) {
    return AuthSession(
      token: token ?? this.token,
      user: user ?? this.user,
      expiresIn: expiresIn ?? this.expiresIn,
      jwtClaims: jwtClaims ?? this.jwtClaims,
      deviceSession: clearDeviceSession
          ? null
          : (deviceSession ?? this.deviceSession),
      employeeIdVerified: employeeIdVerified ?? this.employeeIdVerified,
      deviceBindingPending: deviceBindingPending ?? this.deviceBindingPending,
      deviceErrorMessage: clearDeviceError
          ? null
          : (deviceErrorMessage ?? this.deviceErrorMessage),
      isOfflineFallback: isOfflineFallback ?? this.isOfflineFallback,
    );
  }
}
