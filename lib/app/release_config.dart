import 'package:flutter/foundation.dart';

/// Public build settings only. Never put server or signing secrets in Dart defines.
abstract final class ReleaseConfig {
  static const environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );
  static const demoEnabled = bool.fromEnvironment(
    'ENABLE_DEMO',
    defaultValue: !kReleaseMode,
  );
  static const pushEnabled = bool.fromEnvironment(
    'ENABLE_PUSH',
    defaultValue: false,
  );
  static const legalApproved = bool.fromEnvironment(
    'LEGAL_APPROVED',
    defaultValue: false,
  );
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL');
  static const legalEntity = String.fromEnvironment('LEGAL_ENTITY');
  static const privacyUrl = String.fromEnvironment('PRIVACY_POLICY_URL');
  static const supportUrl = String.fromEnvironment('SUPPORT_URL');
  static const deletionUrl = String.fromEnvironment('ACCOUNT_DELETION_URL');

  static const legalValues = <String, String>{
    'LEGAL_ENTITY': legalEntity,
    'SUPPORT_EMAIL': supportEmail,
    'PRIVACY_LAST_UPDATED': String.fromEnvironment('PRIVACY_LAST_UPDATED'),
    'RETENTION_NOTICE': String.fromEnvironment('RETENTION_NOTICE'),
    'DELETION_TIMELINE': String.fromEnvironment('DELETION_TIMELINE'),
    'PROCESSOR_NOTICE': String.fromEnvironment('PROCESSOR_NOTICE'),
  };

  static bool get productionReady =>
      environment != 'production' ||
      (!demoEnabled &&
          legalApproved &&
          legalValues.values.every((value) => value.trim().isNotEmpty) &&
          [privacyUrl, supportUrl, deletionUrl].every((value) {
            final uri = Uri.tryParse(value);
            return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
          }) &&
          const String.fromEnvironment('SUPABASE_URL').startsWith('https://') &&
          const String.fromEnvironment('SUPABASE_ANON_KEY').isNotEmpty);
}
