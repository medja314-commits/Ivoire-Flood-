import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import 'demo_data.dart';

/// Capteurs de niveau d'eau posés dans les caniveaux (IOT01 à IOT03,
/// contrat §2.10). L'app ne montre que la dernière mesure valide : les
/// mesures aberrantes sont écartées par le serveur (RM15).

enum NiveauEau { normal, alerte, critique, inconnu }

class CapteurNiveau {
  const CapteurNiveau({
    required this.id,
    required this.position,
    required this.zoneCode,
    required this.hauteurCm,
    required this.seuilAlerteCm,
    required this.seuilCritiqueCm,
    required this.statut,
    required this.derniereMesure,
    this.simule = true,
  });

  final String id;
  final LatLng position;
  final String zoneCode;

  /// Hauteur d'eau mesurée dans le caniveau, en cm.
  final int? hauteurCm;
  final int seuilAlerteCm;
  final int seuilCritiqueCm;

  /// `statut_capteur` du contrat : actif, muet, hors_service.
  final String statut;
  final DateTime? derniereMesure;

  /// RM16 : une mesure simulée est marquée « simulée » partout.
  final bool simule;

  /// Un capteur muet ou hors service ne dit rien de l'eau : on ne devine pas.
  NiveauEau get niveau {
    final h = hauteurCm;
    if (statut != 'actif' || h == null) return NiveauEau.inconnu;
    if (h >= seuilCritiqueCm) return NiveauEau.critique;
    if (h >= seuilAlerteCm) return NiveauEau.alerte;
    return NiveauEau.normal;
  }
}

/// Information publiée par l'administrateur après une alerte de capteur
/// (contrat §2.12, RM13). Intitulée « Information » : jamais une vigilance
/// officielle (RM02).
class InformationPubliee {
  const InformationPubliee({
    required this.id,
    required this.zoneCode,
    required this.critique,
    required this.message,
    required this.publieeLe,
    this.simulee = true,
  });

  final String id;
  final String zoneCode;
  final bool critique;
  final String message;
  final DateTime publieeLe;
  final bool simulee;
}

/// Capteurs de démonstration, les mêmes que sur le tableau de bord.
final capteursProvider = Provider<List<CapteurNiveau>>((ref) {
  final maintenant = DateTime.now();
  DateTime ilYa(int min) => maintenant.subtract(Duration(minutes: min));
  return [
    CapteurNiveau(id: 'cap-gesco-01', position: const LatLng(5.3537, -4.0761), zoneCode: 'gesco', hauteurCm: 48,
        seuilAlerteCm: 30, seuilCritiqueCm: 45, statut: 'actif', derniereMesure: ilYa(4)),
    CapteurNiveau(id: 'cap-gesco-02', position: const LatLng(5.3512, -4.0722), zoneCode: 'gesco', hauteurCm: 34,
        seuilAlerteCm: 30, seuilCritiqueCm: 45, statut: 'actif', derniereMesure: ilYa(6)),
    CapteurNiveau(id: 'cap-banco-01', position: const LatLng(5.3425, -4.0381), zoneCode: 'banco', hauteurCm: 9,
        seuilAlerteCm: 25, seuilCritiqueCm: 40, statut: 'muet', derniereMesure: ilYa(95)),
    CapteurNiveau(id: 'cap-riviera-01', position: const LatLng(5.3602, -3.9655), zoneCode: 'riviera', hauteurCm: 6,
        seuilAlerteCm: 35, seuilCritiqueCm: 50, statut: 'actif', derniereMesure: ilYa(3)),
  ];
});

/// Toutes les informations publiées (en démo : une à Gesco).
final informationsProvider = Provider<List<InformationPubliee>>((ref) => [
      InformationPubliee(
        id: 'al-1',
        zoneCode: 'gesco',
        critique: true,
        message: 'Information FloodCi : un caniveau déborde à Gesco (Yopougon). '
            'Évitez le secteur et éloignez-vous des caniveaux.',
        publieeLe: DateTime.now().subtract(const Duration(minutes: 3)),
      ),
    ]);

/// Informations du quartier affiché, les plus récentes d'abord.
final informationsQuartierProvider = Provider<List<InformationPubliee>>((ref) {
  final code = ref.watch(zoneSuivieProvider).code;
  return ref.watch(informationsProvider).where((i) => i.zoneCode == code).toList()
    ..sort((a, b) => b.publieeLe.compareTo(a.publieeLe));
});
