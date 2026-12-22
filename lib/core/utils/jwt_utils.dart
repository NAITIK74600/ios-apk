import 'dart:convert';

class JwtClaims {
  const JwtClaims({
    required this.sub,
    this.role,
    this.version,
    this.jti,
    this.issuedAt,
    this.expiresAt,
  });

  final String sub;
  final String? role;
  final int? version;
  final String? jti;
  final DateTime? issuedAt;
  final DateTime? expiresAt;

  bool get isExpired {
    final exp = expiresAt;
    if (exp == null) {
      return false;
    }
    return DateTime.now().isAfter(exp);
  }

  bool isExpiringWithin(Duration window) {
    final exp = expiresAt;
    if (exp == null) {
      return false;
    }
    return DateTime.now().add(window).isAfter(exp);
  }

  Duration? get remainingDuration {
    final exp = expiresAt;
    if (exp == null) {
      return null;
    }
    final diff = exp.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }
}

class JwtUtils {
  const JwtUtils._();

  static JwtClaims? parseClaims(String token) {
    final trimmed = token.trim();
    final parts = trimmed.split('.');
    if (parts.length != 3) {
      return null;
    }

    try {
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(decoded);
      if (payload is! Map<String, dynamic>) {
        return null;
      }

      final sub = payload['sub']?.toString() ?? '';
      if (sub.isEmpty) {
        return null;
      }

      DateTime? parseEpoch(dynamic raw) {
        if (raw is num) {
          return DateTime.fromMillisecondsSinceEpoch(
            raw.toInt() * 1000,
            isUtc: true,
          ).toLocal();
        }
        return null;
      }

      return JwtClaims(
        sub: sub,
        role: payload['role']?.toString(),
        version: payload['version'] is num
            ? (payload['version'] as num).toInt()
            : null,
        jti: payload['jti']?.toString(),
        issuedAt: parseEpoch(payload['iat']),
        expiresAt: parseEpoch(payload['exp']),
      );
    } catch (_) {
      return null;
    }
  }
}
