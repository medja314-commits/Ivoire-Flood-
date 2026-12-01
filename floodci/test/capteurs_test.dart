import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:floodci/app/router.dart';
import 'package:floodci/core/preferences.dart';
import 'package:floodci/data/capteurs.dart';
import 'package:floodci/data/file_attente.dart';
import 'package:floodci/main.dart';

Future<void> ouvrir(WidgetTester tester, String route, String zone) async {
  tester.view.physicalSize = const Size(1080, 9000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(PreferencesMemoire({Cles.zoneSuivie: zone})),
        horsConnexionProvider.overrideWith((ref) => Stream.value(false)),
        stockageProvider.overrideWithValue(StockageMemoire()),
      ],
      child: FloodCiApp(router: creerRouter(initialLocation: route)),
    ),
  );
  await tester.pumpAndSettle();
}

CapteurNiveau capteur({int? hauteur = 10, String statut = 'actif'}) => CapteurNiveau(
      id: 'c',
      position: const LatLng(5.35, -4.07),
      zoneCode: 'gesco',
      hauteurCm: hauteur,
      seuilAlerteCm: 30,
      seuilCritiqueCm: 45,
      statut: statut,
      derniereMesure: DateTime(2026, 11, 13),
    );

void main() {
  test('Niveau d\'eau : seuils du capteur, et rien de deviné s\'il est muet', () {
    expect(capteur(hauteur: 29).niveau, NiveauEau.normal);
    expect(capteur(hauteur: 30).niveau, NiveauEau.alerte);
    expect(capteur(hauteur: 45).niveau, NiveauEau.critique);
    expect(capteur(hauteur: 60, statut: 'muet').niveau, NiveauEau.inconnu);
    expect(capteur(hauteur: null).niveau, NiveauEau.inconnu);
  });

  testWidgets('Mon quartier : l\'information publiée s\'affiche, jamais comme une vigilance (RM02)', (tester) async {
    await ouvrir(tester, '/quartier', 'z-gesco');
    expect(find.byKey(const Key('information-al-1')), findsOneWidget);
    expect(find.text('Information'), findsOneWidget);
    expect(find.textContaining('Ce n\'est pas une vigilance SODEXAM.'), findsOneWidget);
    expect(find.textContaining('Données simulées'), findsOneWidget); // RM16
  });

  testWidgets('Un autre quartier ne reçoit pas l\'information de Gesco', (tester) async {
    await ouvrir(tester, '/quartier', 'z-riviera');
    expect(find.byKey(const Key('information-al-1')), findsNothing);
  });

  testWidgets('Carte : un capteur se touche et montre son niveau, marqué simulé', (tester) async {
    await ouvrir(tester, '/carte', 'z-gesco');
    await tester.tap(find.byKey(const Key('capteur-cap-gesco-01')));
    await tester.pumpAndSettle();
    expect(find.text('Capteur de niveau d\'eau (simulé)'), findsOneWidget);
    expect(find.text('48 cm · déborde'), findsOneWidget);
    expect(find.textContaining('données simulées'), findsOneWidget);
  });
}
