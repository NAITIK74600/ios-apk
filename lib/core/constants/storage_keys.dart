class StorageKeys {
  const StorageKeys._();

  static const String accessToken = 'edufyi.companion.access_token';
  static const String cachedUser = 'edufyi.companion.cached_user';
  static const String verifiedEmployeeId =
      'edufyi.companion.verified_employee_id';
  static const String deviceUuid = 'edufyi.companion.device_uuid';
  static const String deviceSession = 'edufyi.companion.device_session';
  static const String apiBaseUrl = 'edufyi.companion.api_base_url';
  static const String locationUpdateIntervalSeconds =
      'edufyi.companion.location_update_interval_seconds';
  static const String locationAccuracyThresholdMeters =
      'edufyi.companion.location_accuracy_threshold_meters';
  static const String activeTrackingSessionId =
      'edufyi.companion.active_tracking_session_id';
  static const String syncMaxEventsLimit =
      'edufyi.companion.sync_max_events_limit';
  static const String syncBatchSize = 'edufyi.companion.sync_batch_size';
  static const String syncRetentionHours =
      'edufyi.companion.sync_retention_hours';

  // Biometric Unlock & Remember Me (stored in Android EncryptedSharedPreferences)
  static const String rememberMeIdentifier =
      'edufyi.companion.remember_me_identifier';
  static const String biometricEnabled = 'edufyi.companion.biometric_enabled';
  static const String biometricIdentifier =
      'edufyi.companion.biometric_identifier';
  static const String biometricPassword =
      'edufyi.companion.biometric_password';
  static const String notificationSoundMuted =
      'edufyi.companion.notification_sound_muted';
  static const String notificationVibrationEnabled =
      'edufyi.companion.notification_vibration_enabled';
  static const String dismissedNotificationIds =
      'edufyi.companion.dismissed_notif_ids';
  static const String readNotificationIds = 'edufyi.companion.read_notif_ids';
  static const String chimedNotificationIds =
      'edufyi.companion.chimed_notif_ids';
}
