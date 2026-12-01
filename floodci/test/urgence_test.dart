import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

import 'package:floodci/app/router.dart';
import 'package:floodci/data/file_attente.dart';
import 'package:floodci/main.dart';

void main() {
  testWidgets('Le 180 est atteignable en deux gestes depuis l\'accueil', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          horsConnexionProvider.overrideWith((ref) => Stream.value(false)),
          stockageProvider.overrideWithValue(StockageMemoire()),
        ],
        child: FloodCiApp(router: creerRouter(initialLocation: '/quartier')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('bouton-urgence'))); // geste 1
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('appeler-180')), findsOneWidget); // geste 2 possible
  });
}
