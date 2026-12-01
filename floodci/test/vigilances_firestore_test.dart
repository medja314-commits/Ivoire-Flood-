import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:floodci/data/demo_data.dart';
import 'package:floodci/data/models.dart';
import 'package:floodci/data/vigilances.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final maintenant = DateTime(2026, 11, 20, 12);

Vigilance _v(NiveauVigilance n, List<String> zones, {int debutH = -2, int finH = 24, int publieeH = -1}) => Vigilance(
      niveau: n,
      phenomene: 'Fortes pluies',
      zones: zones,
      referenceBulletin: 'SODEXAM-1',
      debut: maintenant.add(Duration(hours: debutH)),
      fin: maintenant.add(Duration(hours: finH)),
      publieeLe: maintenant.add(Duration(hours: publieeH)),
    );

class _SourceFixe implements SourceVigilances {
  _SourceFixe(this.liste);
  final List<Vigilance> liste;
  @override
  Stream<List<Vigilance>> ecouter() => Stream.value(liste);
}

void main() {
  group('Vigilances publiées (GE03, RM01)', () {
    test('un document complet est lu ; sans référence de bulletin, il est ignoré', () {
      final d = {
        'niveau': 'orange',
        'phenomene': 'Fortes pluies',
        'zones': ['Yopougon'],
        'reference_bulletin': 'SODEXAM-2026-312',
        'debut': Timestamp.fromDate(maintenant),
        'fin': Timestamp.fromDate(maintenant.add(const Duration(hours: 24))),
        'publiee_le': null,
      };
      final v = vigilanceDepuisFirestore(d)!;
      expect(v.niveau, NiveauVigilance.orange);
      expect(v.zones, ['Yopougon']);
      expect(v.publieeLe, maintenant); // heure serveur pas encore connue
      expect(vigilanceDepuisFirestore({...d, 'reference_bulletin': ' '}), isNull);
      expect(vigilanceDepuisFirestore({...d, 'niveau': 'violet'}), isNull);
    });

    test('seulement en cours et sur une commune suivie ; la plus grave d’abord', () {
      final liste = [
        _v(NiveauVigilance.jaune, ['Yopougon']),
        _v(NiveauVigilance.rouge, ['Cocody']),
        _v(NiveauVigilance.orange, ['Yopougon', 'Abobo']),
        _v(NiveauVigilance.rouge, ['Yopougon'], debutH: 2), // pas commencée
        _v(NiveauVigilance.rouge, ['Yopougon'], debutH: -30, finH: -1), // terminée
      ];
      expect(vigilanceApplicable(liste, {'Yopougon'}, maintenant)!.niveau, NiveauVigilance.orange);
      expect(vigilanceApplicable(liste, {'Cocody'}, maintenant)!.niveau, NiveauVigilance.rouge);
      expect(vigilanceApplicable(liste, {'Attécoubé'}, maintenant), isNull);
    });

    test('l’application affiche la vigilance publiée pour le quartier suivi', () async {
      final maintenantReel = DateTime.now();
      final container = ProviderContainer.test(overrides: [
        sourceVigilancesProvider.overrideWithValue(_SourceFixe([
          Vigilance(
            niveau: NiveauVigilance.rouge,
            phenomene: 'Fortes pluies',
            zones: [zonesDisponibles.first.commune],
            referenceBulletin: 'SODEXAM-9',
            debut: maintenantReel.subtract(const Duration(hours: 1)),
            fin: maintenantReel.add(const Duration(hours: 5)),
            publieeLe: maintenantReel,
          ),
        ])),
      ]);
      container.read(zonesSuiviesProvider.notifier).definir([zonesDisponibles.first]);
      // On écoute comme le ferait l'écran, le temps que la vigilance arrive.
      final ecoute = container.listen(vigilanceProvider, (_, _) {});
      for (var i = 0; i < 10 && ecoute.read() == null; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(ecoute.read()?.referenceBulletin, 'SODEXAM-9');
    });
  });
}
