/// Web-safe fallback used only when `dart:io` is unavailable.
Future<String> fetchLatestReleaseJson(Uri uri) => Future<String>.error(
  UnsupportedError('Rede indisponível nesta plataforma.'),
);

Future<void> downloadUpdateFile({
  required Uri uri,
  required String path,
  void Function(int received, int total)? onProgress,
}) => Future<void>.error(
  UnsupportedError('Download de APK indisponível nesta plataforma.'),
);
