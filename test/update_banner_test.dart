import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shoppinglist/component/custom_themes.dart';
import 'package:shoppinglist/component/update_banner.dart';
import 'package:shoppinglist/provider/update_provider.dart';
import 'package:shoppinglist/service/update_service.dart';
import 'package:shoppinglist/src/generated/i18n/app_localizations.dart';

/// Offers a fixed release without network access.
class FakeUpdateService extends UpdateService {
  FakeUpdateService(this.update);

  AppUpdate? update;
  Object? checkError;
  var checks = 0;
  var download = Completer<void>();
  late void Function(int percent) reportProgress;

  @override
  Future<AppUpdate?> findUpdate() async {
    checks++;
    if (checkError != null) throw checkError!;
    return update;
  }

  @override
  Future<void> downloadAndInstall(AppUpdate update, void Function(int percent) onProgress) {
    reportProgress = onProgress;
    return download.future;
  }
}

final _update = AppUpdate(version: '1.5.0', apkUrl: Uri.parse('https://example.com/app.apk'));

Future<UpdateProvider> _pumpBanner(WidgetTester tester, FakeUpdateService service) async {
  final provider = UpdateProvider(service);
  addTearDown(provider.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        theme: customThemes[1].data,
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // Same place as in the app, i.e. outside of the navigator.
        builder: (context, child) => Column(children: [Expanded(child: child!), const UpdateBanner()]),
        home: const Scaffold(),
      ),
    ),
  );
  await provider.check();
  await tester.pumpAndSettle();
  return provider;
}

void main() {
  testWidgets('shows nothing when the app is up to date', (tester) async {
    await _pumpBanner(tester, FakeUpdateService(null));

    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('downloads the update when the user starts it', (tester) async {
    final service = FakeUpdateService(_update);
    await _pumpBanner(tester, service);
    expect(find.text('Version 1.5.0 ist verfügbar.'), findsOneWidget);

    await tester.tap(find.text('Aktualisieren'));
    await tester.pump();
    service.reportProgress(42);
    await tester.pump();
    expect(find.text('Update wird geladen … 42 %'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);

    // The user may cancel the installer, so the update is offered again.
    service.download.complete();
    await tester.pumpAndSettle();
    expect(find.text('Aktualisieren'), findsOneWidget);
  });

  testWidgets('reports a failed download and allows a retry', (tester) async {
    final service = FakeUpdateService(_update);
    await _pumpBanner(tester, service);

    await tester.tap(find.text('Aktualisieren'));
    service.download.completeError(Exception('connection lost'));
    await tester.pumpAndSettle();

    expect(find.text('Das Update ist fehlgeschlagen.'), findsOneWidget);
    expect(find.text('Aktualisieren'), findsOneWidget);
  });

  testWidgets('hides the update when the user postpones it', (tester) async {
    await _pumpBanner(tester, FakeUpdateService(_update));

    await tester.tap(find.text('Später'));
    await tester.pumpAndSettle();

    expect(find.text('Aktualisieren'), findsNothing);
  });

  testWidgets('checks at most once per hour but retries after an error', (tester) async {
    final service = FakeUpdateService(_update)..checkError = Exception('offline');
    final provider = await _pumpBanner(tester, service);
    expect(provider.available, isNull);

    service.checkError = null;
    await provider.check();
    await provider.check();

    expect(service.checks, 2);
    expect(provider.available, _update);
  });
}
