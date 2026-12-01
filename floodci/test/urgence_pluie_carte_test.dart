import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:floodci/app/router.dart';
import 'package:floodci/data/demo_data.dart';
import 'package:floodci/data/file_attente.dart';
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
  testWidgets('GE11 : lien ALERTE POMPIER 180 ; numéro non vérifié jamais appelable', (tester) async {
    await ouvrir(tester, '/urgence');
    expect(find.text('Application ALERTE POMPIER 180'), findsOneWidget);
    for (final n in numerosUrgence) {
      expect(find.text(n.service), findsOneWidget);
      if (!n.appelable && n.numero.isNotEmpty) {
        expect(find.widgetWithText(FilledButton, n.numero), findsNothing);
      }
    }
  });

  testWidgets('GE01 : 48 h, 7 jours et mention « non officielle »', (tester) async {
    await ouvrir(tester, '/pluie');
    expect(find.byKey(const Key('mention-non-officielle')), findsOneWidget);
    expect(find.text('Les prochaines 48 heures'), findsOneWidget);
    expect(find.text('Aujourd\'hui'), findsOneWidget);
    expect(find.text('Demain'), findsOneWidget);
  });

  testWidgets('GE01 : la carte pluie de l\'accueil porte aussi la mention', (tester) async {
    await ouvrir(tester, '/quartier');
    expect(find.textContaining('Prévision de modèle, non officielle'), findsOneWidget);
    await tester.tap(find.byKey(const Key('carte-pluie')));
    await tester.pumpAndSettle();
    expect(find.text('Pluie prévue'), findsOneWidget);
  });

  testWidgets('PR01 : toucher une zone à risque montre source, date et précision', (tester) async {
    await ouvrir(tester, '/carte');
    await tester.tap(find.widgetWithText(FilterChip, 'Caniveaux')); // masque les caniveaux
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('zone-ze1')));
    await tester.pumpAndSettle();
    expect(find.text('Source : Données de démonstration'), findsOneWidget);
    expect(find.text('Précision'), findsOneWidget);
    expect(find.text('Date'), findsOneWidget);
  });
}
