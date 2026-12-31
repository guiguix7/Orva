import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orva/core/app_info.dart';
import 'package:orva/core/theme/orva_theme.dart';
import 'package:orva/features/about/about_page.dart';
import 'package:orva/features/more/more_page.dart';

void main() {
  testWidgets('shows version, notes, credits and opens the repository link', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Uri? opened;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildOrvaLightTheme(),
        home: AboutPage(
          linkOpener: (uri) async {
            opened = uri;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sobre o Orva'), findsOneWidget);
    expect(find.text('Versão $orvaVersion'), findsOneWidget);
    expect(find.text('Atualização automática'), findsOneWidget);
    expect(find.textContaining('branch main'), findsOneWidget);

    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Agenda em destaque e rotina em vários dias'),
      250,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Notas de atualização'), findsOneWidget);
    expect(
      find.text('Agenda em destaque e rotina em vários dias'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('Repositório no GitHub'),
      250,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repositório no GitHub'));
    await tester.pumpAndSettle();
    expect(opened?.toString(), orvaRepoUrl);

    await tester.scrollUntilVisible(
      find.text('Créditos'),
      250,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Desenvolvido por $orvaAuthorName'), findsOneWidget);
    expect(find.text('Créditos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('older release note expands and collapses on tap', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(theme: buildOrvaLightTheme(), home: const AboutPage()),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('4.0.1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('APK release'), findsNothing);
    expect(find.text('4.0.1'), findsOneWidget);
    await tester.tap(find.text('4.0.1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('APK release'), findsOneWidget);

    await tester.tap(find.text('4.0.1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('APK release'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow screens render the whole page without overflow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(theme: buildOrvaLightTheme(), home: const AboutPage()),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Créditos'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Créditos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('More page opens the About Orva area', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(theme: buildOrvaLightTheme(), home: const MorePage()),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Sobre o Orva'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Sobre o Orva'), findsOneWidget);
    await tester.tap(find.text('Sobre o Orva'));
    await tester.pumpAndSettle();

    expect(find.byType(AboutPage), findsOneWidget);
    expect(find.text('Versão $orvaVersion'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
