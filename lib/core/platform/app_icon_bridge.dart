import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin bridge for switching the Android launcher icon between the default
/// activity and enabled activity-aliases. No-op on other platforms.
abstract final class OrvaAppIconBridge {
  static const _channel = MethodChannel('com.appguilherme.orva/app_icon');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> apply(String iconId) async {
    if (!isSupported) return false;
    try {
      final result = await _channel.invokeMethod<bool>('setIcon', {
        'id': iconId,
      });
      return result ?? false;
    } on PlatformException catch (error) {
      debugPrint('App icon unavailable: ${error.code}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
