import 'dart:convert';

/// ouvrage (PR02), repère de crue (PR04), observation de situation (GE08),
/// demande d'assistance non urgente (GE13).
enum TypeContribution { ouvrage, repere, situation, assistance }

enum StatutEnvoi { enAttente, envoye }

/// Une contribution saisie par l'habitant, gardée sur le téléphone tant
/// qu'elle n'est pas envoyée. L'identifiant est créé sur l'appareil : le
/// serveur s'en sert pour ignorer un double envoi (« déjà reçu »).
class Contribution {
  const Contribution({
    required this.id,
    required this.type,
    required this.donnees,
    required this.latitude,
    required this.longitude,
    required this.creeLe,
    this.photoChemin,
    this.zoneId,
    this.statut = StatutEnvoi.enAttente,
  });

  final String id;
  final TypeContribution type;

  /// Champs propres au formulaire (type d'ouvrage, état, hauteur, durée…).
  final Map<String, String> donnees;
  final double latitude;
  final double longitude;
  final DateTime creeLe;
  final String? photoChemin;

  /// Code de la zone active au moment de la saisie (`zone_id` du contrat).
  /// Absent pour les contributions enregistrées avant son ajout.
  final String? zoneId;
  final StatutEnvoi statut;

  Contribution copierAvec({StatutEnvoi? statut}) => Contribution(
        id: id,
        type: type,
        donnees: donnees,
        latitude: latitude,
        longitude: longitude,
        creeLe: creeLe,
        photoChemin: photoChemin,
        zoneId: zoneId,
        statut: statut ?? this.statut,
      );

  Map<String, Object?> versLigne() => {
        'id': id,
        'type': type.name,
        'statut': statut.name,
        'cree_le': creeLe.toIso8601String(),
        'json': jsonEncode({
          'donnees': donnees,
          'latitude': latitude,
          'longitude': longitude,
          'photo': photoChemin,
          'zone_id': zoneId,
        }),
      };

  factory Contribution.depuisLigne(Map<String, Object?> l) {
    final j = jsonDecode(l['json']! as String) as Map<String, dynamic>;
    return Contribution(
      id: l['id']! as String,
      type: TypeContribution.values.byName(l['type']! as String),
      statut: StatutEnvoi.values.byName(l['statut']! as String),
      creeLe: DateTime.parse(l['cree_le']! as String),
      donnees: Map<String, String>.from(j['donnees'] as Map),
      latitude: (j['latitude'] as num).toDouble(),
      longitude: (j['longitude'] as num).toDouble(),
      photoChemin: j['photo'] as String?,
      zoneId: j['zone_id'] as String?,
    );
  }
}
