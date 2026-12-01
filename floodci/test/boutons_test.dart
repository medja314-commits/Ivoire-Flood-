import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:floodci/app/router.dart';
import 'package:floodci/data/demo_data.dart';
import 'package:floodci/data/file_attente.dart';
import 'package:floodci/data/models.dart';
import 'package:floodci/features/abris/abris_screen.dart';
import 'package:floodci/features/urgence/partage_position.dart';
import 'package:floodci/main.dart';

Future<void> ouvrir(WidgetTester tester, String route) async {
  tester.view.physicalSize = const Size(1080, 9000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        horsConnexionProvider.overrideWith((ref) => Stream.value(false)),
        stockageProvider.overrideWithValue(StockageMemoire()),
      ],
      child: FloodCiApp(router: creerRouter(initialLocation: route)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('GE12 : coordonnées à la 5e décimale', () {
    final m = messagePosition(const LatLng(5.353712345, -4.07609876));
    expect(m, contains('5.35371, -4.07610'));
  });

  test('GE14 : abris ouverts avec de la place d\'abord, fermés à la fin', () {
    final maj = DateTime(2026, 11, 10);
    Abri abri(String id, bool ouvert, int occ, double lat) => Abri(
        id: id, nom: id, position: LatLng(lat, -4.07), designePar: 'Mairie',
        ouvert: ouvert, capacite: 10, occupation: occ, majLe: maj);
    final tries = trierAbris(
      [abri('ferme', false, 0, 5.3520), abri('plein', true, 10, 5.3520), abri('loin', true, 2, 5.40), abri('pres', true, 2, 5.353)],
      const LatLng(5.3520, -4.07),
    );
    expect(tries.map((a) => a.id), ['pres', 'loin', 'plein', 'ferme']);
  });

  testWidgets('TR03 : « Changer » remplace le quartier suivi', (tester) async {
    await ouvrir(tester, '/quartier');
    expect(find.textContaining('Gesco', findRichText: true), findsWidgets);
    await tester.tap(find.byKey(const Key('changer-zone')));
    await tester.pumpAndSettle();
    // On cherche le quartier par son nom, puis on valide.
    await tester.enterText(find.byKey(const Key('recherche-quartier')), 'riviera');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quartier-z-riviera')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('valider-quartiers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-quartier')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('actif-z-riviera')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Riviera', findRichText: true), findsWidgets);
    expect(find.textContaining('Cocody', findRichText: true), findsOneWidget);
  });

  testWidgets('GE14 : l\'écran urgence propose l\'abri ouvert le plus proche', (tester) async {
    await ouvrir(tester, '/urgence');
    expect(find.text('Aucun abri ouvert pour le moment'), findsOneWidget);

    final container = ProviderScope.containerOf(tester.element(find.text('Urgence')));
    container.read(niveauDemoProvider.notifier).choisir(NiveauVigilance.orange);
    await tester.pumpAndSettle();
    expect(find.textContaining('Le plus proche : École primaire de Gesco'), findsOneWidget);

    await tester.tap(find.text('Trouver un abri'));
    await tester.pumpAndSettle();
    expect(find.text('Ouvert'), findsOneWidget);
    expect(find.text('Plein'), findsOneWidget);
    expect(find.text('Fermé'), findsOneWidget);
  });
}
