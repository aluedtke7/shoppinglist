import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shoppinglist/service/update_service.dart';

UpdateService _serviceWithRelease(String tag, List<String> assets) {
  return UpdateService(
    client: MockClient((request) async {
      expect(request.url, UpdateService.latestReleaseUrl);
      return http.Response(
        jsonEncode({
          'tag_name': tag,
          'assets': [
            for (final name in assets) {'name': name, 'browser_download_url': 'https://example.com/$name'},
          ],
        }),
        200,
      );
    }),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'shoppinglist',
      packageName: 'de.luedtke.shoppinglist',
      version: '1.4.0',
      buildNumber: '4',
      buildSignature: '',
    );
  });

  test('compares versions numerically', () {
    expect(isNewerVersion('1.10.0', '1.9.9'), isTrue);
    expect(isNewerVersion('2.0.0', '1.9.9'), isTrue);
    expect(isNewerVersion('1.4.0', '1.4.0'), isFalse);
    expect(isNewerVersion('1.3.9', '1.4.0'), isFalse);
    expect(isNewerVersion('nightly', '1.4.0'), isFalse);
  });

  test('finds the APK of a newer release', () async {
    final update = await _serviceWithRelease('v1.5.0', ['notes.txt', 'shoppinglist-1.5.0.apk']).findUpdate();

    expect(update!.version, '1.5.0');
    expect(update.apkUrl, Uri.parse('https://example.com/shoppinglist-1.5.0.apk'));
  });

  test('ignores the running version and releases whose APK is not built yet', () async {
    expect(await _serviceWithRelease('v1.4.0', ['app.apk']).findUpdate(), isNull);
    expect(await _serviceWithRelease('v1.5.0', []).findUpdate(), isNull);
  });

  test('finds nothing without any release and reports other errors', () async {
    expect(await UpdateService(client: MockClient((_) async => http.Response('', 404))).findUpdate(), isNull);
    expect(UpdateService(client: MockClient((_) async => http.Response('', 403))).findUpdate(),
        throwsA(isA<HttpException>()));
  });

  group('downloadAndInstall', () {
    final update = AppUpdate(version: '1.5.0', apkUrl: Uri.parse('https://example.com/app.apk'));
    late Directory cache;
    late List<String> installed;

    setUp(() {
      cache = Directory.systemTemp.createTempSync('update_test');
      addTearDown(() => cache.deleteSync(recursive: true));
      installed = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(UpdateService.channel, (call) async {
        expect(call.method, 'installApk');
        installed.add(call.arguments as String);
        return null;
      });
    });

    test('hands the complete file over to the installer', () async {
      final client = MockClient.streaming((request, _) async => http.StreamedResponse(
          Stream.fromIterable([
            [1, 2, 3],
            [4],
          ]),
          200,
          contentLength: 4));
      final progress = <int>[];

      await UpdateService(client: client, cacheDirectory: () async => cache).downloadAndInstall(update, progress.add);

      expect(progress, [75, 100]);
      expect(File(installed.single).readAsBytesSync(), [1, 2, 3, 4]);
    });

    test('does not install after a failed download', () async {
      final broken = MockClient.streaming((request, _) async =>
          http.StreamedResponse(Stream.error(const SocketException('connection lost')), 200, contentLength: 4));
      final missing = MockClient((_) async => http.Response('', 404));

      for (final client in [broken, missing]) {
        await expectLater(
          UpdateService(client: client, cacheDirectory: () async => cache).downloadAndInstall(update, (_) {}),
          throwsA(isA<IOException>()),
        );
      }
      expect(installed, isEmpty);
    });
  });
}
