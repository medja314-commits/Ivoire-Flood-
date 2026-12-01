import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:floodci/app/router.dart';
import 'package:floodci/core/preferences.dart';
import 'package:floodci/data/assistant.dart';
import 'package:floodci/data/file_attente.dart';
import 'package:floodci/data/models.dart';
import 'package:floodci/main.dart';

/// Un serveur qui ne doit jamais être appelé : sert à prouver que le danger ne l'attend pas.
class _ServeurInterdit implements ServiceAssistant {
  int appels = 0;
  @override
  Future<MessageAssistant> repondre(String q, ContexteAssistant c, List<MessageAssistant> h) async {
    appels++;
    return const MessageAssistant(deLHabitant: false, texte: 'réponse du serveur');
  }
}

class _ServeurEnPanne implements ServiceAssistant {
  @override
  Future<MessageAssistant> repondre(String q, ContexteAssistant c, List<MessageAssistant> h) =>
      Future.error(Exception('pas de réseau'));
}

final _abri = Abri(
  id: 'a1',
  nom: 'École primaire de Gesco',
  position: const LatLng(5.353, -4.075),
  designePar: 'Mairie de Yopougon',
  ouvert: true,
  capacite: 120,
  occupation: 40,
  majLe: DateTime(2026, 11, 13),
);

ContexteAssistant contexte({Abri? abri}) => ContexteAssistant(
      quartier: 'Gesco (Yopougon)',
      pluie48hMm: 62,
      sourcePluie: 'Open-Meteo',
      abriProche: abri,
      distanceAbriM: abri == null ? null : 350,
      fiches: const {
        'Avant': [FicheConseil(titre: 'Préparer un sac d\'urgence', texte: 'Papiers, lampe, eau.')],
      },
    );

void main() {
  group('Danger immédiat (RM05)', () {
    for (final q in ['Au secours l\'eau monte vite', 'mon enfant est coincé', 'quelqu\'un a été emporté', 'Glissement de terrain chez nous']) {
      test(q, () {
        expect(estDangerImmediat(q), isTrue);
        expect(repondreLocalement(q, contexte()).actions, [ActionAssistant.urgence]);
      });
    }
    test('une question ordinaire n\'est pas un danger', () {
      expect(estDangerImmediat('Va-t-il pleuvoir demain ?'), isFalse);
    });

    test('le serveur n\'est jamais attendu en cas de danger', () async {
      final serveur = _ServeurInterdit();
      final c = ProviderContainer.test(overrides: [
        preferencesProvider.overrideWithValue(PreferencesMemoire()),
        serviceAssistantProvider.overrideWithValue(serveur),
      ]);
      await c.read(conversationProvider.notifier).envoyer('Au secours, je suis coincé');
      expect(serveur.appels, 0);
      expect(c.read(conversationProvider).last.actions, [ActionAssistant.urgence]);
    });
  });

  group('Réponses locales', () {
    test('abri : le plus proche, avec sa source', () {
      final r = repondreLocalement('Où m\'abriter ?', contexte(abri: _abri));
      expect(r.texte, contains('École primaire de Gesco'));
      expect(r.texte, contains('80 places'));
      expect(r.source, 'Abri désigné par Mairie de Yopougon');
    });
    test('pas d\'abri ouvert : on le dit, avec le 180', () {
      expect(repondreLocalement('où dormir', contexte()).actions, contains(ActionAssistant.urgence));
    });
    test('pluie : prévision chiffrée, jamais présentée comme officielle', () {
      final r = repondreLocalement('Va-t-il pleuvoir ?', contexte());
      expect(r.texte, contains('62 mm'));
      expect(r.texte, contains('pas une vigilance officielle'));
    });
    test('bons gestes avant', () {
      expect(repondreLocalement('Que préparer avant ?', contexte()).texte, contains('Préparer un sac d\'urgence'));
    });
    test('incompris : on propose ce qu\'on sait faire', () {
      expect(repondreLocalement('xyz', contexte()).texte, startsWith('Je n\'ai pas compris'));
    });
  });

  test('serveur en panne : l\'assistant local répond', () async {
    final c = ProviderContainer.test(overrides: [
      preferencesProvider.overrideWithValue(PreferencesMemoire()),
      serviceAssistantProvider.overrideWithValue(_ServeurEnPanne()),
    ]);
    await c.read(conversationProvider.notifier).envoyer('Va-t-il pleuvoir ?');
    expect(c.read(conversationProvider).last.actions, [ActionAssistant.pluie]);
  });

  testWidgets('Écran : depuis l\'accueil, une suggestion obtient une réponse', (tester) async {
    tester.view.physicalSize = const Size(1080, 9000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(PreferencesMemoire({Cles.zoneSuivie: 'z-gesco'})),
        horsConnexionProvider.overrideWith((ref) => Stream.value(false)),
        stockageProvider.overrideWithValue(StockageMemoire()),
      ],
      child: FloodCiApp(router: creerRouter(initialLocation: '/quartier')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ouvrir-assistant')));
    await tester.pumpAndSettle();
    expect(find.text('En danger ? N\'attendez pas de réponse : appelez le 180.'), findsOneWidget);
    await tester.tap(find.text('Va-t-il pleuvoir ?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sur 48 heures'), findsOneWidget);
    expect(find.text('Pluie prévue'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('question')), 'Au secours ça monte');
    await tester.tap(find.byKey(const Key('envoyer-question')));
    await tester.pumpAndSettle();
    expect(find.text('Urgence 180'), findsOneWidget);
  });
}
