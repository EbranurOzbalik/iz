import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iz/core/iz_theme.dart';
import 'package:iz/features/journal/journal_store.dart';
import 'package:iz/main.dart';

import 'journal_test_support.dart';
import 'movie_test_support.dart';

void main() {
  double contrastRatio(Color foreground, Color background) {
    final lighter =
        foreground.computeLuminance() > background.computeLuminance()
        ? foreground
        : background;
    final darker = identical(lighter, foreground) ? background : foreground;
    return (lighter.computeLuminance() + .05) /
        (darker.computeLuminance() + .05);
  }

  for (final brightness in Brightness.values) {
    test('$brightness theme keeps essential text contrast accessible', () {
      final colors = izTheme(brightness).colorScheme;
      expect(contrastRatio(colors.onSurface, colors.surface), greaterThan(4.5));
      expect(contrastRatio(colors.onPrimary, colors.primary), greaterThan(4.5));
      expect(
        contrastRatio(colors.onPrimaryContainer, colors.primaryContainer),
        greaterThan(4.5),
      );
    });
  }

  testWidgets(
    'small dark screen remains usable with 200 percent text and semantics',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final semantics = tester.ensureSemantics();

      final store = JournalStore(storage: MemoryJournalStorage());
      addTearDown(store.dispose);
      await store.load();
      final catalog = FakeMovieCatalog()..isConfigured = false;
      await tester.pumpWidget(
        IzApp(store: store, discovery: StubBookDiscovery(), movies: catalog),
      );
      await tester.pumpAndSettle();

      expect(
        Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
        Brightness.dark,
      );
      expect(find.byTooltip('İstatistiklerim'), findsOneWidget);
      expect(find.byTooltip('Yardım ve gizlilik'), findsOneWidget);
      expect(find.byTooltip('Eser ekle'), findsOneWidget);
      expect(find.text('Günlüğüm'), findsOneWidget);
      expect(find.text('Keşfet'), findsOneWidget);
      expect(find.text('Arşivim'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Keşfet'));
      await tester.pumpAndSettle();
      expect(find.text('Kitaplar'), findsOneWidget);
      expect(find.text('Filmler'), findsOneWidget);
      expect(find.text('Diziler'), findsOneWidget);
      expect(find.text('Tiyatro'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Arşivim'));
      await tester.pumpAndSettle();
      expect(find.text('Biriktirdiğin izler.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
}
