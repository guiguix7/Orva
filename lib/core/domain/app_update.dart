/// Pure helpers for the in-app update check against GitHub releases.
///
/// The app only reads the public latest-release metadata and the APK asset URL
/// after an explicit user action. No usage data is sent.
library;

final class AppUpdateAsset {
  const AppUpdateAsset({required this.name, required this.downloadUrl});

  final String name;
  final String downloadUrl;
}

final class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.currentVersion,
    required this.hasUpdate,
    required this.releaseTitle,
    required this.releaseNotes,
    required this.releaseUrl,
    required this.apkDownloadUrl,
  });

  final String latestVersion;
  final String currentVersion;
  final bool hasUpdate;
  final String releaseTitle;
  final String releaseNotes;
  final String releaseUrl;
  final String? apkDownloadUrl;
}

/// Parses a version like `v4.3.0`, `4.3.0+16` into numeric parts.
/// Non-numeric suffixes are ignored so release tags stay flexible.
List<int> parseAppVersion(String raw) {
  var text = raw.trim();
  if (text.startsWith('v') || text.startsWith('V')) {
    text = text.substring(1);
  }
  text = text.split('+').first.split('-').first;
  final parts = <int>[];
  for (final piece in text.split('.')) {
    parts.add(int.tryParse(piece.trim()) ?? 0);
  }
  return parts;
}

/// True when [latest] is newer than [current] by major, minor or patch.
bool isNewerVersion(String latest, String current) {
  final a = parseAppVersion(latest);
  final b = parseAppVersion(current);
  final length = a.length > b.length ? a.length : b.length;
  for (var index = 0; index < length; index++) {
    final left = index < a.length ? a[index] : 0;
    final right = index < b.length ? b[index] : 0;
    if (left != right) return left > right;
  }
  return false;
}

String displayVersionLabel(String raw) {
  final trimmed = raw.trim();
  if (trimmed.startsWith('v') || trimmed.startsWith('V')) {
    return trimmed.substring(1);
  }
  return trimmed;
}

/// Extracts the first `.apk` asset from a GitHub release payload.
AppUpdateAsset? selectApkAsset(List<dynamic>? assets) {
  if (assets == null) return null;
  for (final raw in assets) {
    if (raw is! Map) continue;
    final name = raw['name'];
    final url = raw['browser_download_url'];
    if (name is! String || url is! String) continue;
    if (!name.toLowerCase().endsWith('.apk')) continue;
    if (url.trim().isEmpty) continue;
    return AppUpdateAsset(name: name, downloadUrl: url);
  }
  return null;
}

AppUpdateInfo buildAppUpdateInfo(
  Map<String, dynamic> release, {
  required String currentVersion,
}) {
  final tag = (release['tag_name'] as String? ?? '').trim();
  final releaseUrl = (release['html_url'] as String? ?? '').trim();
  final asset = selectApkAsset(release['assets'] as List<dynamic>?);
  return AppUpdateInfo(
    latestVersion: displayVersionLabel(tag),
    currentVersion: currentVersion,
    hasUpdate: tag.isNotEmpty && isNewerVersion(tag, currentVersion),
    releaseTitle: (release['name'] as String? ?? '').trim().isEmpty
        ? displayVersionLabel(tag)
        : (release['name'] as String).trim(),
    releaseNotes: (release['body'] as String? ?? '').trim(),
    releaseUrl: releaseUrl,
    apkDownloadUrl: asset?.downloadUrl,
  );
}
