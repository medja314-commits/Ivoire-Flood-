import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:floodci/app/router.dart';
import 'package:floodci/core/position.dart';
import 'package:floodci/data/contrat.dart';
import 'package:floodci/data/contribution.dart';
import 'package:floodci/data/demo_data.dart';
import 'package:floodci/data/file_attente.dart';
import 'package:floodci/data/suivi_demandes.dart';
import 'package:floodci/data/models.dart';
import 'package:floodci/main.dart';

class _EnvoiImmediat implements ServiceEnvoi {
  @override
  Future<void> envoyer(Contribution c) async {}
}

/// Ouvre « Je signale » avec une position GPS simulée (null = GPS en échec).
Future<ProviderContainer> ouvrir(WidgetTester tester, {LatLng? gps}) async {
  tester.view.physicalSize = const Size(1080, 9000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        horsConnexionProvider.overrideWith((ref) => Stream.value(false)),
        stockageProvider.overrideWithValue(StockageMemoire()),
        serviceEnvoiProvider.overrideWithValue(_EnvoiImmediat()),
        positionSaisieProvider.overrideWith((ref) async => gps ?? (throw const PositionIndisponible())),
      ],
      child: FloodCiApp(router: creerRouter(initialLocation: '/contribuer')),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.text('Je signale')));
}

const _loin = LatLng(5.3300, -4.0300); // aucun ouvrage connu autour
const _devantO1 = LatLng(5.3538, -4.0761); // à ~10 m du caniveau o1

void main() {
  testWidgets('Caniveau bouché en 3 touches, lieu rempli par le GPS', (tester) async {
    final container = await ouvrir(tester, gps: _loin);
    expect(find.text('Position trouvée'), findsNothing); // rien tant qu'aucun choix

    await tester.tap(find.byKey(const Key('choix-caniveau'))); // 1
    await tester.pumpAndSettle();
    expect(find.text('Position trouvée'), findsOneWidget);
    await tester.tap(find.text('Bouché')); // 2
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('envoyer'))); // 3
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('merci')), findsOneWidget);
    final envoi = container.read(fileAttenteProvider).value!.single;
    expect(envoi.type, TypeContribution.ouvrage);
    expect(envoi.donnees, {'type_ouvrage': 'caniveau', 'etat': 'bouche'});
    // INT01 : ce que l'écran produit est conforme au contrat, quartier compris.
    final doc = documentSignalement(envoi, appareil: 'uid-test');
    expect(doc['zone_id'], 'gesco');
    expect(doc['details'], {'type_ouvrage': 'caniveau', 'etat': 'bouche'});
  });

  testWidgets('Eau hors vigilance = repère de crue ; pendant une vigilance = situation', (tester) async {
    final container = await ouvrir(tester, gps: _loin);
    Future<Contribution> signalerEau() async {
      await tester.tap(find.byKey(const Key('choix-eau')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hauteur-genou')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('envoyer')));
      await tester.pumpAndSettle();
      return container.read(fileAttenteProvider).value!.last;
    }

    final repere = await signalerEau();
    expect(repere.type, TypeContribution.repere);
    expect(repere.donnees['hauteur_classe'], 'genou');

    await tester.tap(find.text('Signaler autre chose'));
    container.read(niveauDemoProvider.notifier).choisir(NiveauVigilance.orange);
    await tester.pumpAndSettle();
    final situation = await signalerEau();
    expect(situation.type, TypeContribution.situation);
    expect(situation.donnees['type_situation'], 'eau_rue');
  });

  testWidgets('GE08 : en crise, un glissement de terrain s\'envoie sans hauteur ni photo', (tester) async {
    final container = await ouvrir(tester, gps: _loin);
    container.read(niveauDemoProvider.notifier).choisir(NiveauVigilance.orange);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('choix-eau')));
    await tester.pumpAndSettle();
    expect(find.text('Caniveau qui déborde'), findsOneWidget);
    expect(find.text('Ajouter une photo (facultatif)'), findsNothing);

    await tester.tap(find.text('Glissement de terrain'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hauteur-genou')), findsNothing);
    await tester.tap(find.byKey(const Key('envoyer')));
    await tester.pumpAndSettle();
    final envoi = container.read(fileAttenteProvider).value!.single;
    expect(envoi.type, TypeContribution.situation);
    expect(envoi.donnees, {'type_situation': 'glissement'});
    expect(documentSignalement(envoi, appareil: 'uid-test')['details'], {'type_situation': 'glissement'});
  });

  testWidgets('Un ouvrage déjà signalé à côté se confirme en une touche', (tester) async {
    final container = await ouvrir(tester, gps: _devantO1);
    expect(find.byKey(const Key('deja-signale')), findsOneWidget);
    await tester.tap(find.text('Oui'));
    await tester.pumpAndSettle();
    expect(container.read(confirmesProvider), contains('o1'));
    expect(find.text('Merci, vous avez confirmé'), findsOneWidget);
  });

  testWidgets('Besoin d\'aide : 180 rappelé, statut suivi par le demandeur', (tester) async {
    await ouvrir(tester, gps: _loin);
    await tester.tap(find.byKey(const Key('choix-aide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('encadre-danger')), findsOneWidget);
    await tester.tap(find.text('Eau potable'));
    await tester.tap(find.byTooltip('Une personne de plus'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('envoyer')));
    await tester.pumpAndSettle();
    expect(find.text('Eau potable · 2 personnes'), findsOneWidget);
    expect(find.text('Envoyée. Un modérateur la vérifie.'), findsOneWidget);
  });

  testWidgets("Demande d'aide : l'habitant voit la transmission au service, puis la prise en charge", (tester) async {
    final container = await ouvrir(tester, gps: _loin);
    await tester.tap(find.byKey(const Key('choix-aide')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aider à partir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('envoyer')));
    await tester.pumpAndSettle();
    final id = container.read(fileAttenteProvider).value!.single.id;
    final retours = container.read(retoursDemandesProvider.notifier);

    retours.recevoir(id, const RetourDemande(statut: 'valide', service: 'gspm', suivi: 'transmis'));
    await tester.pumpAndSettle();
    expect(find.text('Vérifiée et transmise aux sapeurs-pompiers (GSPM).'), findsOneWidget);

    retours.recevoir(id, const RetourDemande(statut: 'valide', service: 'gspm', suivi: 'pris_en_charge'));
    await tester.pumpAndSettle();
    expect(find.text('Prise en charge par les sapeurs-pompiers (GSPM).'), findsOneWidget);

    retours.recevoir(id, const RetourDemande(statut: 'rejete'));
    await tester.pumpAndSettle();
    expect(find.text('Demande non retenue. En cas de danger, appelez le 180.'), findsOneWidget);
  });

  testWidgets('GPS en échec : la carte apparaît, envoi bloqué tant que le lieu manque', (tester) async {
    await ouvrir(tester);
    await tester.tap(find.byKey(const Key('choix-caniveau')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bouché'));
    await tester.pumpAndSettle();
    expect(find.text('Touchez la carte à l\'endroit exact.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('envoyer'))).onPressed, isNull);
  });
}
