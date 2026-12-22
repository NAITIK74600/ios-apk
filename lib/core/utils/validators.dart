import 'package:flutter/foundation.dart';

class Validators {
  const Validators._();

  static String? validateIdentifier(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter your work email, username, or employee ID.';
    }
    if (trimmed.length < 2) {
      return 'Identifier must be at least 2 characters.';
    }
    return null;
  }

  static String? validateOptionalEmployeeId(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    if (!RegExp(r'^[A-Za-z0-9_-]{3,32}$').hasMatch(trimmed)) {
      return 'Enter a valid Employee ID (e.g. ETS21201).';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Enter your password.';
    }
    return null;
  }

  static String? validateNewPassword(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length < 8) {
      return 'New password must be at least 8 characters.';
    }
    return null;
  }

  static String? validateApiUrl(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      return 'Enter a valid URL (e.g. https://edufyione.edufyitech.in/api/v1).';
    }
    final isLoopback = uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host == '10.0.2.2';
    if (uri.scheme != 'https' && !(kDebugMode && uri.scheme == 'http' && isLoopback)) {
      return 'HTTPS is required for all non-local server endpoints.';
    }
    return null;
  }
}
