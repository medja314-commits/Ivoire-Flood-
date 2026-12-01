import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart' show Scrollable;
import 'package:flutter_test/flutter_test.dart';

import 'package:floodci/app/router.dart';
import 'package:floodci/core/preferences.dart';
import 'package:floodci/data/demo_data.dart';
import 'package:floodci/data/file_attente.dart';
import 'package:floodci/main.dart';

void main() {
  test('TR03 : le quartier choisi est relu au redémarrage', () {
    final prefs = PreferencesMemoire();
    final avant = ProviderContainer.test(overrides: [preferencesProvider.overrideWithValue(prefs)]);
    avant.read(zoneSuivieProvider.notifier).choisir(zonesDisponibles.last);

    final apres = ProviderContainer.test(overrides: [preferencesProvider.overrideWithValue(prefs)]);
    expect(apres.read(zoneSuivieProvider).id, zonesDisponibles.last.id);
  });

  test('GE15 : la date des données est celle du dernier passage en ligne, gardée sur le téléphone', () async {
    final prefs = PreferencesMemoire({Cles.derniereSynchro: '2026-11-09T08:30:00.000'});
    final reseau = StreamController<bool>();
    addTearDown(reseau.close);
    final c = ProviderContainer.test(overrides: [
      preferencesProvider.overrideWithValue(prefs),
      horsConnexionProvider.overrideWith((ref) => reseau.stream),
    ]);
    c.listen(derniereSynchroProvider, (_, _) {});

    reseau.add(true); // hors connexion : on garde l'ancienne date
    await Future<void>.delayed(Duration.zero);
    expect(c.read(derniereSynchroProvider), DateTime(2026, 11, 9, 8, 30));

    reseau.add(false); // retour du réseau : date mise à jour et enregistrée
    await Future<void>.delayed(Duration.zero);
    expect(c.read(derniereSynchroProvider)!.isAfter(DateTime(2026, 11, 10)), isTrue);
    expect(prefs.lire(Cles.derniereSynchro), isNot('2026-11-09T08:30:00.000'));
  });

  testWidgets('GE15 : hors connexion, le bandeau donne la date des données', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(PreferencesMemoire({Cles.derniereSynchro: '2026-11-09T08:30:00.000'})),
          horsConnexionProvider.overrideWith((ref) => Stream.value(true)),
          stockageProvider.overrideWithValue(StockageMemoire()),
        ],
        child: FloodCiApp(router: creerRouter(initialLocation: '/conseils')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hors connexion · données du 09/11 à 08h30'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Version du 10/11'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.textContaining('Version du 10/11'), findsWidgets);
  });
}
