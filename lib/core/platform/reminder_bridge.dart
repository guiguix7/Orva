import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin native transport for opt-in local reminders. The notification copy is
/// static and carries no user data. No-op outside Android.
abstract final class OrvaReminderBridge {
  static const _channel = MethodChannel('com.appguilherme.orva/reminders');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> hasPermission() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('hasNotificationPermission') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'requestNotificationPermission',
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Schedules one reminder and stores the schedule policy so the native boot
  /// receiver can reschedule it without opening Flutter or the database.
  static Future<bool> schedule(
    DateTime when, {
    required int minute,
    required Set<int> activeWeekdays,
    String? pausedUntil,
  }) async {
    if (!isSupported) return false;
    try {
      final result = await _channel.invokeMethod<bool>('schedule', {
        'triggerAtMillis': when.millisecondsSinceEpoch,
        'minute': minute.clamp(0, 1439),
        'activeWeekdays': activeWeekdays.toList()..sort(),
        'pausedUntil': pausedUntil,
      });
      return result ?? false;
    } on PlatformException catch (error) {
      debugPrint('Reminder schedule failed: ${error.code}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> cancel() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('cancel');
    } on PlatformException {
      // Ignore: cancelling an absent alarm is harmless.
    } on MissingPluginException {
      // Optional channel (tests/other platforms).
    }
  }
}
