import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app_info.dart';
import '../domain/app_update.dart';
import 'update_bridge.dart';
import 'update_network.dart';

enum AppUpdateCheckStatus { available, upToDate, unsupported, failed }

final class AppUpdateCheckResult {
  const AppUpdateCheckResult({required this.status, this.info, this.message});

  final AppUpdateCheckStatus status;
  final AppUpdateInfo? info;
  final String? message;
}

class AppUpdateException implements Exception {
  const AppUpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Checks GitHub releases and, on Android, downloads and opens the installer.
class AppUpdater {
  AppUpdater({
    this.currentVersion = orvaVersionName,
    Future<String> Function(Uri uri)? fetchReleaseJson,
    UpdateBridge? bridge,
    Future<void> Function({
      required Uri uri,
      required String path,
      void Function(int received, int total)? onProgress,
    })?
    downloadFile,
  }) : _fetchReleaseJson = fetchReleaseJson ?? fetchLatestReleaseJson,
       _bridge = bridge ?? UpdateBridge(),
       _downloadFile = downloadFile ?? downloadUpdateFile;

  final String currentVersion;
  final Future<String> Function(Uri uri) _fetchReleaseJson;
  final UpdateBridge _bridge;
  final Future<void> Function({
    required Uri uri,
    required String path,
    void Function(int received, int total)? onProgress,
  })
  _downloadFile;

  static final latestReleaseUri = Uri.parse(
    'https://api.github.com/repos/guiguix7/Orva/releases/latest',
  );

  bool get isAndroidSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<AppUpdateCheckResult> checkForUpdate() async {
    if (!isAndroidSupported) {
      return const AppUpdateCheckResult(
        status: AppUpdateCheckStatus.unsupported,
        message:
            'A instalação automática está disponível no Android. '
            'Nesta plataforma, use a versão web/PWA ou o GitHub.',
      );
    }
    try {
      final body = await _fetchReleaseJson(latestReleaseUri);
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Resposta inválida do GitHub.');
      }
      final info = buildAppUpdateInfo(decoded, currentVersion: currentVersion);
      if (info.hasUpdate) {
        return AppUpdateCheckResult(
          status: AppUpdateCheckStatus.available,
          info: info,
        );
      }
      return AppUpdateCheckResult(
        status: AppUpdateCheckStatus.upToDate,
        info: info,
        message: 'Você já está na versão mais recente ($currentVersion).',
      );
    } catch (_) {
      return const AppUpdateCheckResult(
        status: AppUpdateCheckStatus.failed,
        message:
            'Não foi possível verificar atualizações agora. '
            'Confira sua conexão e tente novamente.',
      );
    }
  }

  Future<void> downloadAndInstall(
    AppUpdateInfo info, {
    void Function(double? progress)? onProgress,
  }) async {
    if (!isAndroidSupported) {
      throw const AppUpdateException(
        'A instalação automática está disponível apenas no Android.',
      );
    }
    final url = info.apkDownloadUrl;
    if (url == null || url.trim().isEmpty) {
      throw const AppUpdateException(
        'Esta versão não tem um APK para Android. Abra a página da release no GitHub.',
      );
    }
    try {
      if (!await _bridge.canInstallPackages()) {
        await _bridge.openInstallSettings();
        throw const AppUpdateException(
          'Permita "Instalar apps desconhecidos" para o Orva e toque em '
          '"Baixar e instalar" novamente.',
        );
      }
      final directory = await _bridge.cacheDirectory();
      final path =
          '$directory${PlatformPath.separator}updates'
          '${PlatformPath.separator}orva-update.apk';
      onProgress?.call(0);
      await _downloadFile(
        uri: Uri.parse(url),
        path: path,
        onProgress: (received, total) {
          if (total <= 0) {
            onProgress?.call(null);
          } else {
            final value = (received / total).clamp(0.0, 1.0).toDouble();
            onProgress?.call(value);
          }
        },
      );
      onProgress?.call(1);
      await _bridge.installApk(path);
    } on AppUpdateException {
      rethrow;
    } on MissingPluginException {
      throw const AppUpdateException(
        'Atualização automática indisponível nesta versão do Android.',
      );
    } catch (_) {
      throw const AppUpdateException(
        'Não foi possível concluir a atualização. Tente novamente.',
      );
    }
  }
}

class PlatformPath {
  static const separator = '/';
}
