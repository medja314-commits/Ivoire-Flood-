import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:floodci/data/contribution.dart';
import 'package:floodci/data/file_attente.dart';

class _EnvoiEspion implements ServiceEnvoi {
  final recus = <String>[];

  @override
  Future<void> envoyer(Contribution c) async => recus.add(c.id);
}

Contribution _caniveau(String id) => Contribution(
      id: id,
      type: TypeContribution.ouvrage,
      donnees: const {'type_ouvrage': 'caniveau', 'etat': 'bouche'},
      latitude: 5.35,
      longitude: -4.07,
      creeLe: DateTime(2026, 11, 9),
    );

void main() {
  late StreamController<bool> reseau;
  late _EnvoiEspion envoi;
  late StockageMemoire stockage;
  late ProviderContainer container;

  setUp(() {
    reseau = StreamController<bool>();
    envoi = _EnvoiEspion();
    stockage = StockageMemoire();
    container = ProviderContainer.test(overrides: [
      horsConnexionProvider.overrideWith((ref) => reseau.stream),
      stockageProvider.overrideWithValue(stockage),
      serviceEnvoiProvider.overrideWithValue(envoi),
    ]);
    container.listen(horsConnexionProvider, (_, _) {});
  });

  tearDown(() => reseau.close());

  Future<void> laisserPasser() => Future<void>.delayed(Duration.zero);

  test('Hors connexion : gardé sur le téléphone, envoyé au retour du réseau, une seule fois', () async {
    reseau.add(true);
    await laisserPasser();
    await container.read(fileAttenteProvider.future);

    await container.read(fileAttenteProvider.notifier).ajouter(_caniveau('a1'));
    await laisserPasser();
    expect(envoi.recus, isEmpty);
    expect((await stockage.toutes()).single.statut, StatutEnvoi.enAttente);

    reseau.add(false); // le réseau revient
    await laisserPasser();
    await laisserPasser();
    expect(envoi.recus, ['a1']);
    expect((await stockage.toutes()).single.statut, StatutEnvoi.envoye);

    reseau.add(true);
    reseau.add(false); // nouveau retour du réseau : pas de doublon
    await laisserPasser();
    await laisserPasser();
    expect(envoi.recus, ['a1']);
  });

  test('Une contribution survit à la relecture du stockage', () async {
    final c = _caniveau('b2');
    await stockage.enregistrer(c);
    final relue = Contribution.depuisLigne(c.versLigne());
    expect(relue.donnees, c.donnees);
    expect(relue.latitude, c.latitude);
    expect(relue.statut, StatutEnvoi.enAttente);
  });
}
