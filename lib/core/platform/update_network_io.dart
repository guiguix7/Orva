import 'dart:io';

/// Fetches the public latest-release JSON from GitHub.
Future<String> fetchLatestReleaseJson(Uri uri) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(uri);
    request.headers.set(
      HttpHeaders.acceptHeader,
      'application/vnd.github+json',
    );
    request.headers.set(HttpHeaders.userAgentHeader, 'Orva-Updater');
    final response = await request.close().timeout(const Duration(seconds: 20));
    final body = await response
        .transform(const SystemEncoding().decoder)
        .join();
    if (response.statusCode != 200) {
      throw HttpException(
        'Resposta inesperada do GitHub (${response.statusCode}).',
        uri: uri,
      );
    }
    return body;
  } finally {
    client.close(force: true);
  }
}

/// Downloads the release APK to [path], replacing an existing partial file.
Future<void> downloadUpdateFile({
  required Uri uri,
  required String path,
  void Function(int received, int total)? onProgress,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  IOSink? sink;
  try {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.userAgentHeader, 'Orva-Updater');
    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw HttpException(
        'Não foi possível baixar o APK (${response.statusCode}).',
        uri: uri,
      );
    }
    final file = File(path);
    if (await file.exists()) await file.delete();
    sink = file.openWrite();
    var received = 0;
    final total = response.contentLength;
    await for (final chunk in response) {
      received += chunk.length;
      sink.add(chunk);
      onProgress?.call(received, total);
    }
    await sink.flush();
    await sink.close();
    sink = null;
  } finally {
    if (sink != null) {
      try {
        await sink.close();
      } catch (_) {
        // Ignore close errors after a failed download.
      }
    }
    client.close(force: true);
  }
}
