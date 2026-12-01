import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:floodci/data/contrat.dart';
import 'package:floodci/data/contribution.dart';
import 'package:floodci/data/envoi_firebase.dart';
import 'package:flutter_test/flutter_test.dart';

Contribution _demande({String? zone = 'gesco'}) => Contribution(
      id: '6f1c2b1e-0000-4000-8000-000000000001',
      type: TypeContribution.assistance,
      donnees: const {'type_besoin': 'evacuation', 'nb_personnes': '5', 'personne_vulnerable': 'oui'},
      latitude: 5.35,
      longitude: -4.07,
      creeLe: DateTime.utc(2026, 11, 20, 8),
      zoneId: zone,
      photoChemin: '/tmp/photo.jpg',
    );

void main() {
  group('Document signalements envoyé (contrat §2.1, règles Firestore)', () {
    test('les champs sont exactement ceux que les règles acceptent', () {
      final d = champsSignalement(_demande(), appareil: 'uid-1', recuLe: 'HEURE_SERVEUR');
      expect(d.keys.toSet(), {
        'id', 'type', 'details', 'position', 'zone_id', 'cree_le', 'recu_le', 'appareil', 'photo', 'statut', 'confirmations',
      });
      expect(d['id'], '6f1c2b1e-0000-4000-8000-000000000001');
      expect(d['appareil'], 'uid-1');
      expect(d['statut'], 'en_attente');
      expect(d['confirmations'], 0);
      expect(d['recu_le'], 'HEURE_SERVEUR');
      expect(Contrat.typeSignalement, contains(d['type']));
    });

    test('nombres et booléens au bon type ; position et date au format Firestore', () {
      final d = champsSignalement(_demande(), appareil: 'u', recuLe: 0);
      expect(d['details'], {'type_besoin': 'evacuation', 'nb_personnes': 5, 'personne_vulnerable': true});
      expect(d['position'], const GeoPoint(5.35, -4.07));
      expect((d['cree_le']! as Timestamp).toDate().toUtc(), DateTime.utc(2026, 11, 20, 8));
    });

    test('pas de photo tant que Storage n’est pas branché ; zone absente → « inconnue »', () {
      final d = champsSignalement(_demande(zone: null), appareil: 'u', recuLe: 0);
      expect(d['photo'], isNull);
      expect(d['zone_id'], 'inconnue');
    });
  });
}
