import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:floodci/app/router.dart';
import 'package:floodci/data/demo_data.dart';
import 'package:floodci/data/file_attente.dart';
import 'package:floodci/data/models.dart';
import 'package:floodci/main.dart';

void main() {
  Future<ProviderContainer> ouvrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 9000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          horsConnexionProvider.overrideWith((ref) => Stream.value(false)),
          stockageProvider.overrideWithValue(StockageMemoire()),
        ],
        child: FloodCiApp(router: creerRouter(initialLocation: '/vigilance')),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.text('Vigilance météo')));
  }

  testWidgets('Les 4 niveaux sont présentés du plus faible au plus grave', (tester) async {
    await ouvrir(tester);
    final y = [
      for (final n in ['verte', 'jaune', 'orange', 'rouge']) tester.getTopLeft(find.byKey(Key('niveau-$n'))).dy,
    ];
    expect(y, orderedEquals([...y]..sort()));
    expect(find.text('Aucune vigilance'), findsOneWidget);
  });

  testWidgets('Un bulletin en cours affiche son niveau, ses zones et sa référence', (tester) async {
    final container = await ouvrir(tester);
    container.read(niveauDemoProvider.notifier).choisir(NiveauVigilance.orange);
    await tester.pumpAndSettle();
    expect(find.text('Vigilance orange'), findsOneWidget);
    for (final commune in ['Yopougon', 'Abobo', 'Attécoubé']) {
      expect(find.text(commune), findsOneWidget); // une pastille par commune
    }
    expect(find.text('SODEXAM-DÉMO-001'), findsOneWidget);
    expect(find.text('Maintenant'), findsOneWidget);
  });
}
