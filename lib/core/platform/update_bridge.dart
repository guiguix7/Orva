import 'package:flutter/services.dart';

/// Android package-installer bridge. The APK is downloaded by Dart into the
/// app cache and installed by the system package installer through a
/// FileProvider URI. Nothing is installed silently and no root is used.
class UpdateBridge {
  static const _channel = MethodChannel('com.appguilherme.orva/updater');

  Future<bool> canInstallPackages() async {
    final allowed = await _channel.invokeMethod<bool>('canInstallPackages');
    return allowed ?? false;
  }

  Future<void> openInstallSettings() =>
      _channel.invokeMethod<void>('openInstallSettings');

  Future<String> cacheDirectory() async {
    final path = await _channel.invokeMethod<String>('cacheDirectory');
    if (path == null || path.isEmpty) {
      throw StateError('Diretório temporário indisponível.');
    }
    return path;
  }

  Future<void> installApk(String path) => _channel.invokeMethod<void>(
    'installApk',
    <String, Object?>{'path': path},
  );
}
