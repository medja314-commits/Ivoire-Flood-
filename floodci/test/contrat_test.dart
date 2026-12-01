import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:floodci/data/assistant.dart';
import 'package:floodci/data/contrat.dart';
import 'package:floodci/data/contribution.dart';

/// Les valeurs du contrat, telles que le tableau de bord React les lit aussi.
final Map<String, dynamic> valeurs =
    jsonDecode(File('docs/contrat-valeurs.json').readAsStringSync()) as Map<String, dynamic>;

List<String> liste(String cle) => (valeurs[cle] as List).cast<String>();

Contribution contribution(TypeContribution type, Map<String, String> donnees, {String? photo, String? zone = 'gesco'}) =>
    Contribution(
      id: '6f1d3c2e-8b0a-4c1e-9b7d-2a5f0e9c4d11',
      type: type,
      donnees: donnees,
      latitude: 5.3537,
      longitude: -4.0761,
      creeLe: DateTime.utc(2026, 11, 12, 9, 41),
      photoChemin: photo,
      zoneId: zone,
    );

void main() {
  group('INT01 : l\'app Flutter suit exactement docs/contrat-valeurs.json', () {
    final paires = {
      'collections': Contrat.collections,
      'type_signalement': Contrat.typeSignalement,
      'statut_moderation': Contrat.statutModeration,
      'type_ouvrage': Contrat.typeOuvrage,
      'etat_ouvrage': Contrat.etatOuvrage,
      'statut_traitement': Contrat.statutTraitement,
      'hauteur_classe': Contrat.hauteurClasse,
      'duree': Contrat.duree,
      'date_precision': Contrat.datePrecision,
      'type_situation': Contrat.typeSituation,
      'type_besoin': Contrat.typeBesoin,
      'service': Contrat.service,
      'suivi': Contrat.suivi,
      'niveau_vigilance': Contrat.niveauVigilance,
      'role': Contrat.role,
      'phase_consigne': Contrat.phaseConsigne,
      'statut_capteur': Contrat.statutCapteur,
      'qualite_mesure': Contrat.qualiteMesure,
      'unite_mesure': Contrat.uniteMesure,
      'origine_alerte': Contrat.origineAlerte,
      'niveau_alerte': Contrat.niveauAlerte,
      'statut_alerte': Contrat.statutAlerte,
      'champs_signalement': Contrat.champsSignalement,
    };
    for (final MapEntry(key: cle, value: dart) in paires.entries) {
      test(cle, () => expect(dart, liste(cle)));
    }
    test('version', () => expect(Contrat.version, valeurs['version']));
    test("action_assistant : les actions de l'assistant sont celles du contrat", () {
      expect(ActionAssistant.values.map((a) => a.name), liste('action_assistant'));
    });
    test('les types de contribution de l\'app sont ceux du contrat', () {
      expect(TypeContribution.values.map((t) => t.name), liste('type_signalement'));
    });
  });

  group('documentSignalement', () {
    test('caniveau bouché : champs du contrat, rien de plus', () {
      final doc = documentSignalement(
        contribution(TypeContribution.ouvrage, {'type_ouvrage': 'caniveau', 'etat': 'bouche'}, photo: '/tmp/x.jpg'),
        appareil: 'uid-anonyme',
      );
      expect(doc.keys, unorderedEquals(liste('champs_signalement')));
      expect(doc['details'], {'type_ouvrage': 'caniveau', 'etat': 'bouche'});
      expect(doc['photo'], 'photos/6f1d3c2e-8b0a-4c1e-9b7d-2a5f0e9c4d11.jpg'); // chemin Storage, pas le chemin local
      expect(doc['statut'], 'en_attente');
      expect(doc['cree_le'], '2026-11-12T09:41:00.000Z');
      expect(doc['position'], {'latitude': 5.3537, 'longitude': -4.0761});
    });

    test('demande d\'aide : nombres et booléens typés', () {
      final doc = documentSignalement(
        contribution(TypeContribution.assistance, {'type_besoin': 'eau', 'nb_personnes': '4', 'personne_vulnerable': 'oui'}),
        appareil: 'uid',
      );
      expect(doc['details'], {'type_besoin': 'eau', 'nb_personnes': 4, 'personne_vulnerable': true});
    });

    test('glissement de terrain : pas de hauteur', () {
      final doc = documentSignalement(
        contribution(TypeContribution.situation, {'type_situation': 'glissement'}),
        appareil: 'uid',
      );
      expect(doc['details'], {'type_situation': 'glissement'});
    });

    test('marque de crue', () {
      final doc = documentSignalement(
        contribution(TypeContribution.repere, {
          'hauteur_classe': 'taille',
          'duree': 'jours',
          'date_episode': '2026-06-14',
          'date_precision': 'jour',
        }),
        appareil: 'uid',
      );
      expect((doc['details'] as Map)['hauteur_classe'], 'taille');
    });

    test('une valeur hors contrat ne part pas', () {
      expect(
        () => documentSignalement(contribution(TypeContribution.ouvrage, {'type_ouvrage': 'caniveau', 'etat': 'sale'}), appareil: 'uid'),
        throwsA(isA<HorsContrat>()),
      );
      expect(
        () => documentSignalement(contribution(TypeContribution.ouvrage, {'type_ouvrage': 'caniveau', 'etat': 'bouche'}, zone: null), appareil: 'uid'),
        throwsA(isA<HorsContrat>()),
      );
    });
  });
}
