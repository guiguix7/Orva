import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orva/core/domain/app_update.dart';
import 'package:orva/core/platform/app_updater.dart';
import 'package:orva/core/theme/orva_theme.dart';
import 'package:orva/features/about/about_page.dart';

AppUpdateInfo _availableInfo() => const AppUpdateInfo(
  latestVersion: '4.3.0',
  currentVersion: '4.2.0',
  hasUpdate: true,
  releaseTitle: 'Versão 4.3.0',
  releaseNotes: 'Novidades da versão.',
  releaseUrl: 'https://github.com/guiguix7/Orva/releases/tag/v4.3.0',
  apkDownloadUrl: 'https://github.com/guiguix7/Orva/releases/download/v4.3.0/Orva-4.3.0.apk',
);

void main() {
  group('app update domain', () {
    test('parses versions and compares semver parts', () {
      expect(parseAppVersion('v4.3.0'), [4, 3, 0]);
      expect(parseAppVersion('4.3.0+16'), [4, 3, 0]);
      expect(parseAppVersion('4.3.0-beta.1'), [4, 3, 0]);
      expect(isNewerVersion('v4.3.0', '4.2.0+15'), isTrue);
      expect(isNewerVersion('4.2.1', '4.2.0'), isTrue);
      expect(isNewerVersion('4.2.0', '4.2.0+15'), isFalse);
      expect(isNewerVersion('4.1.9', '4.2.0'), isFalse);
      expect(isNewerVersion('v5.0', '4.9.9'), isTrue);
    });

    test('selects the first apk asset and builds update info', () {
      expect(
        selectApkAsset([
          {'name': 'checksums.txt', 'browser_download_url': 'https://x/a'},
          {'name': 'Orva-4.3.0.APK', 'browser_download_url': 'https://x/b.apk'},
          {'name': 'other.apk', 'browser_download_url': 'https://x/c.apk'},
        ])?.downloadUrl,
        'https://x/b.apk',
      );
      expect(selectApkAsset(null), isNull);
      expect(
        buildAppUpdateInfo({
          'tag_name': 'v4.3.0',
          'name': 'Versão 4.3.0',
          'body': 'Novidades',
          'html_url': 'https://github.com/guiguix7/Orva/releases/tag/v4.3.0',
          'assets': [
            {
              'name': 'Orva-4.3.0.apk',
              'browser_download_url': 'https://x/Orva-4.3.0.apk',
            },
          ],
        }, currentVersion: '4.2.0').hasUpdate,
        isTrue,
      );
      final current = buildAppUpdateInfo({
        'tag_name': 'v4.2.0',
        'assets': <dynamic>[],
      }, currentVersion: '4.2.0');
      expect(current.hasUpdate, isFalse);
      expect(current.apkDownloadUrl, isNull);
    });
  });

  testWidgets('About checks updates and starts download with one tap', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var checked = 0;
    var installed = 0;
    AppUpdateInfo? installedInfo;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildOrvaLightTheme(),
        home: AboutPage(
          linkOpener: (uri) async => true,
          updateChecker: () async {
            checked++;
            return AppUpdateCheckResult(
              status: AppUpdateCheckStatus.available,
              info: _availableInfo(),
            );
          },
          updateInstaller: (info, onProgress) async {
            installed++;
            installedInfo = info;
            onProgress(0.5);
            onProgress(1);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Procurar atualizações'),
      200,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Procurar atualizações'));
    await tester.pumpAndSettle();
    expect(checked, 1);
    expect(
      find.textContaining('Nova versão disponível: 4.3.0'),
      findsOneWidget,
    );
    expect(find.textContaining('Novidades da versão.'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Baixar e instalar'),
      200,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baixar e instalar'));
    await tester.pumpAndSettle();
    expect(installed, 1);
    expect(installedInfo?.latestVersion, '4.3.0');
    expect(
      find.textContaining('Confirme a instalação na tela do Android'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('About shows up-to-date and unsupported results', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var call = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildOrvaLightTheme(),
        home: AboutPage(
          updateChecker: () async {
            call++;
            if (call == 1) {
              return const AppUpdateCheckResult(
                status: AppUpdateCheckStatus.upToDate,
                message: 'Você já está na versão mais recente (4.2.0).',
              );
            }
            return const AppUpdateCheckResult(
              status: AppUpdateCheckStatus.unsupported,
              message: 'A instalação automática está disponível no Android.',
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Procurar atualizações'),
      200,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Procurar atualizações'));
    await tester.pumpAndSettle();
    expect(
      find.text('Você já está na versão mais recente (4.2.0).'),
      findsOneWidget,
    );
    await tester.tap(find.text('Procurar atualizações'));
    await tester.pumpAndSettle();
    expect(
      find.text('A instalação automática está disponível no Android.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
