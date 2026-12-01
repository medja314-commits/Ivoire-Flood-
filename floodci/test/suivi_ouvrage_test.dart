import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:floodci/app/router.dart';
import 'package:floodci/data/demo_data.dart';
import 'package:floodci/data/file_attente.dart';
import 'package:floodci/data/models.dart';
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
  testWidgets('PR03 : la fiche montre où en est le traitement', (tester) async {
    await ouvrir(tester, '/ouvrage/o1');
    expect(find.text('Transmis à la mairie'), findsOneWidget);
    expect(find.text('Maintenant'), findsOneWidget);
    expect(find.textContaining('Source : '), findsOneWidget);
  });

  testWidgets('TR02 : une seule confirmation par appareil', (tester) async {
    await ouvrir(tester, '/ouvrage/o4');
    expect(find.text('1 habitant a confirmé'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirmer-ouvrage')));
    await tester.pumpAndSettle();
    expect(find.text('2 habitants ont confirmé'), findsOneWidget);
    expect(find.byKey(const Key('confirmer-ouvrage')), findsNothing);
  });

  testWidgets('RM06 : un ouvrage curé passe « vérifié » après confirmation', (tester) async {
    await ouvrir(tester, '/ouvrage/o3');
    await tester.tap(find.byKey(const Key('confirmer-ouvrage')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Vérifié : vous avez confirmé'), findsOneWidget);
  });

  testWidgets('GE07 : points à surveiller seulement pendant une vigilance', (tester) async {
    await ouvrir(tester, '/quartier');
    expect(find.byKey(const Key('points-a-surveiller')), findsNothing);

    final container = ProviderScope.containerOf(tester.element(find.byKey(const Key('changer-zone'))));
    container.read(niveauDemoProvider.notifier).choisir(NiveauVigilance.orange);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('points-a-surveiller')), findsOneWidget);
    expect(find.text('• En bas-fond'), findsWidgets); // critères visibles
    final points = container.read(pointsASurveillerProvider);
    expect(points.every((p) => p.ouvrage.etat == EtatOuvrage.bouche), isTrue);
  });

  testWidgets('TR08 : attributions OSM, Copernicus et CC BY présentes', (tester) async {
    await ouvrir(tester, '/sources');
    expect(find.textContaining('OpenStreetMap'), findsWidgets);
    expect(find.textContaining('COPERNICUS'), findsOneWidget);
    expect(find.textContaining('CC BY 4.0'), findsWidgets);
  });
}
