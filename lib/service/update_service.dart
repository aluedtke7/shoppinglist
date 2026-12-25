import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

class AppUpdate {
  const AppUpdate({required this.version, required this.apkUrl});

  final String version;
  final Uri apkUrl;
}

/// Finds new releases on GitHub and installs them on Android.
class UpdateService {
  UpdateService({http.Client? client, this.cacheDirectory = getTemporaryDirectory}) : _client = client ?? http.Client();

  static final latestReleaseUrl = Uri.parse('https://api.github.com/repos/aluedtke7/shoppinglist/releases/latest');
  static const channel = MethodChannel('de.luedtke.shoppinglist/update');

  final http.Client _client;
  final Future<Directory> Function() cacheDirectory;

  /// Returns the latest release if it is newer than the running app and its APK has already been built.
  Future<AppUpdate?> findUpdate() async {
    final response = await _client.get(latestReleaseUrl).timeout(const Duration(seconds: 15));
    if (response.statusCode == HttpStatus.notFound) return null; // no release yet
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Status ${response.statusCode}', uri: latestReleaseUrl);
    }

    final release = jsonDecode(response.body) as Map<String, dynamic>;
    final version = (release['tag_name'] as String).replaceFirst('v', '');
    if (!isNewerVersion(version, (await PackageInfo.fromPlatform()).version)) return null;

    for (final asset in release['assets'] as List) {
      if ((asset['name'] as String).endsWith('.apk')) {
        return AppUpdate(version: version, apkUrl: Uri.parse(asset['browser_download_url'] as String));
      }
    }
    return null;
  }

  /// Downloads the APK and opens the package installer. Reports the progress in percent.
  Future<void> downloadAndInstall(AppUpdate update, void Function(int percent) onProgress) async {
    final response = await _client.send(http.Request('GET', update.apkUrl)).timeout(const Duration(seconds: 30));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Status ${response.statusCode}', uri: update.apkUrl);
    }

    // The directory is shared with the package installer, see update_file_paths.xml.
    final apk = File('${(await cacheDirectory()).path}/updates/shoppinglist.apk');
    await apk.parent.create(recursive: true);
    final total = response.contentLength;
    var received = 0;
    final sink = apk.openWrite();
    try {
      await sink.addStream(response.stream.timeout(const Duration(seconds: 30)).map((chunk) {
        received += chunk.length;
        if (total != null) onProgress(received * 100 ~/ total);
        return chunk;
      }));
    } finally {
      await sink.close();
    }
    await channel.invokeMethod<void>('installApk', apk.path);
  }
}

/// Compares versions like `1.4.0`. Anything else is never newer.
bool isNewerVersion(String candidate, String current) {
  final pattern = RegExp(r'^(\d+)\.(\d+)\.(\d+)$');
  final a = pattern.firstMatch(candidate);
  final b = pattern.firstMatch(current);
  if (a == null || b == null) return false;
  for (var i = 1; i <= 3; i++) {
    final diff = int.parse(a[i]!) - int.parse(b[i]!);
    if (diff != 0) return diff > 0;
  }
  return false;
}
