import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:floodci/app/router.dart';
import 'package:floodci/core/preferences.dart';
import 'package:floodci/data/demo_data.dart';
import 'package:floodci/data/file_attente.dart';
import 'package:floodci/main.dart';

Future<ProviderContainer> ouvrir(WidgetTester tester, String route, Preferences prefs) async {
  tester.view.physicalSize = const Size(1080, 9000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        horsConnexionProvider.overrideWith((ref) => Stream.value(false)),
        stockageProvider.overrideWithValue(StockageMemoire()),
      ],
      child: FloodCiApp(router: creerRouter(initialLocation: route)),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
}

void main() {
  test('T26 : 3 quartiers suivis au plus, gardés au redémarrage', () {
    final prefs = PreferencesMemoire();
    final c = ProviderContainer.test(overrides: [preferencesProvider.overrideWithValue(prefs)]);
    final quatre = zonesDisponibles.take(4).toList();
    c.read(zonesSuiviesProvider.notifier).definir([...quatre, quatre.first]);
    expect(c.read(zonesSuiviesProvider).length, 3);

    final apres = ProviderContainer.test(overrides: [preferencesProvider.overrideWithValue(prefs)]);
    expect(apres.read(zonesSuiviesProvider).map((z) => z.id), quatre.take(3).map((z) => z.id));
  });

  test('Au moins un quartier : une liste vide est refusée', () {
    final c = ProviderContainer.test(overrides: [preferencesProvider.overrideWithValue(PreferencesMemoire())]);
    c.read(zonesSuiviesProvider.notifier).definir([]);
    expect(c.read(zonesSuiviesProvider), isNotEmpty);
  });

  test('Ancienne installation (un seul quartier) : relu sans perte', () {
    final c = ProviderContainer.test(
        overrides: [preferencesProvider.overrideWithValue(PreferencesMemoire({Cles.zoneSuivie: 'z-banco'}))]);
    expect(c.read(zonesSuiviesProvider).single.id, 'z-banco');
    expect(c.read(zoneSuivieProvider).id, 'z-banco');
  });

  testWidgets('Premier lancement : cocher 2 quartiers, puis passer de l\'un à l\'autre sur l\'accueil', (tester) async {
    final prefs = PreferencesMemoire();
    await ouvrir(tester, '/bienvenue', prefs);
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('recherche-quartier')), 'Rivi');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('quartier-z-riviera')));
    await tester.tap(find.byKey(const Key('quartier-z-riviera')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Commencer'));
    await tester.pumpAndSettle();

    expect(prefs.lire(Cles.zonesSuivies), 'z-gesco,z-riviera');
    await tester.tap(find.byKey(const Key('menu-quartier')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('actif-z-riviera')), findsOneWidget);
    await tester.tap(find.byKey(const Key('actif-z-riviera')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cocody', findRichText: true), findsOneWidget);
  });

  testWidgets('« Mes quartiers » : le 4e est grisé une fois 3 cochés', (tester) async {
    await ouvrir(tester, '/quartier', PreferencesMemoire({Cles.zonesSuivies: 'z-gesco,z-banco,z-riviera'}));
    await tester.tap(find.byKey(const Key('changer-zone')));
    await tester.pumpAndSettle();
    expect(find.text('3 quartiers au plus : retirez-en un pour en choisir un autre.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('choisi-z-banco'))); // retire Banco
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('valider-quartiers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-quartier')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('actif-z-banco')), findsNothing);
    expect(find.byKey(const Key('actif-z-riviera')), findsOneWidget);
  });
}
