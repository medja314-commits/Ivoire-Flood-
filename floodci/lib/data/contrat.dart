import 'contribution.dart';

/// Contrat d'échange avec Firebase (carte INT01) : recopie de
/// `docs/contrat-int01.md`. Les noms et valeurs doivent rester identiques à
/// `dashboard/src/contrat.ts` ; les tests des deux côtés les comparent à
/// `docs/contrat-valeurs.json`.
abstract final class Contrat {
  static const version = '0.2';

  static const collections = [
    'signalements',
    'ouvrages',
    'vigilances',
    'episodes',
    'abris',
    'zones',
    'consignes',
    'numeros_urgence',
    'previsions',
    'comptes',
    'journal',
    'capteurs',
    'alertes',
  ];

  static const typeSignalement = ['ouvrage', 'repere', 'situation', 'assistance'];
  static const statutModeration = ['en_attente', 'valide', 'rejete', 'fusionne'];
  static const typeOuvrage = ['caniveau', 'dalot', 'canal', 'exutoire'];
  static const etatOuvrage = ['bouche', 'ordures', 'casse', 'bon'];
  static const statutTraitement = ['signale', 'transmis', 'cure', 'verifie'];
  static const hauteurClasse = ['cheville', 'genou', 'taille', 'poitrine', 'tete'];
  static const duree = ['heures', 'jour', 'jours', 'inconnu'];
  static const datePrecision = ['jour', 'semaine'];
  static const typeSituation = ['eau_rue', 'eau_maison', 'route_coupee', 'debordement', 'glissement'];
  static const typeBesoin = ['evacuation', 'abri', 'eau', 'nourriture'];

  /// Services à qui une demande validée est transmise (§2.9).
  static const service = ['gspm', 'onpc', 'mairie', 'samu', 'police'];
  static const suivi = ['transmis', 'pris_en_charge', 'resolu'];
  static const niveauVigilance = ['jaune', 'orange', 'rouge'];
  static const role = ['administrateur', 'moderateur', 'agent_collectivite', 'gestionnaire_site', 'service_partenaire'];
  static const phaseConsigne = ['avant', 'pendant', 'apres'];

  /// Capteurs, mesures et alertes (§2.10 à §2.12).
  static const statutCapteur = ['actif', 'muet', 'hors_service'];
  static const qualiteMesure = ['valide', 'aberrante'];
  static const uniteMesure = ['cm', 'mm'];
  static const origineAlerte = ['capteur', 'seuil_pluie'];
  static const niveauAlerte = ['alerte', 'critique'];
  static const statutAlerte = ['a_valider', 'publiee', 'ecartee'];

  static const champsSignalement = [
    'id',
    'type',
    'details',
    'position',
    'zone_id',
    'cree_le',
    'appareil',
    'photo',
    'statut',
    'confirmations',
  ];

  /// Sujet de notification d'une zone (GE04).
  static String sujetZone(String code) => 'zone_$code';

  /// Chemin de la photo dans Firebase Storage.
  static String cheminPhoto(String id) => 'photos/$id.jpg';
}

/// Valeur invalide au regard du contrat : la contribution ne doit pas partir.
class HorsContrat implements Exception {
  const HorsContrat(this.message);
  final String message;
  @override
  String toString() => 'HorsContrat: $message';
}

String _valeur(Map<String, String> d, String cle, List<String> permises) {
  final v = d[cle];
  if (v == null || !permises.contains(v)) throw HorsContrat('$cle = $v (attendu : ${permises.join(', ')})');
  return v;
}

/// `details` typés selon le contrat (§2.1) : les nombres sont des nombres,
/// les oui/non des booléens.
Map<String, Object> _details(Contribution c) {
  final d = c.donnees;
  return switch (c.type) {
    TypeContribution.ouvrage => {
        'type_ouvrage': _valeur(d, 'type_ouvrage', Contrat.typeOuvrage),
        'etat': _valeur(d, 'etat', Contrat.etatOuvrage),
        if (d['ouvrage_id'] != null) 'ouvrage_id': d['ouvrage_id']!,
      },
    TypeContribution.repere => {
        'hauteur_classe': _valeur(d, 'hauteur_classe', Contrat.hauteurClasse),
        'duree': _valeur(d, 'duree', Contrat.duree),
        'date_episode': d['date_episode'] ?? (throw const HorsContrat('date_episode manquante')),
        'date_precision': _valeur(d, 'date_precision', Contrat.datePrecision),
      },
    TypeContribution.situation => {
        'type_situation': _valeur(d, 'type_situation', Contrat.typeSituation),
        if (d['hauteur_classe'] != null) 'hauteur_classe': _valeur(d, 'hauteur_classe', Contrat.hauteurClasse),
      },
    TypeContribution.assistance => {
        'type_besoin': _valeur(d, 'type_besoin', Contrat.typeBesoin),
        'nb_personnes': _nombre(d['nb_personnes']),
        'personne_vulnerable': d['personne_vulnerable'] == 'oui',
      },
  };
}

int _nombre(String? v) {
  final n = int.tryParse(v ?? '');
  if (n == null || n < 1 || n > 50) throw HorsContrat('nb_personnes = $v (attendu : 1 à 50)');
  return n;
}

/// Document `signalements/{id}` à écrire dans Firestore pour cette contribution.
///
/// `position` est donné en latitude/longitude ; le service Firebase le
/// convertira en `GeoPoint`. `recu_le` est ajouté par le serveur
/// (`serverTimestamp`) et `confirmations` est tenu par une fonction serveur.
Map<String, Object?> documentSignalement(Contribution c, {required String appareil}) {
  final zone = c.zoneId;
  if (zone == null || zone.isEmpty) throw const HorsContrat('zone_id manquante');
  return {
    'id': c.id,
    'type': c.type.name,
    'details': _details(c),
    'position': {'latitude': c.latitude, 'longitude': c.longitude},
    'zone_id': zone,
    'cree_le': c.creeLe.toUtc().toIso8601String(),
    'appareil': appareil,
    'photo': c.photoChemin == null ? null : Contrat.cheminPhoto(c.id),
    'statut': 'en_attente',
    'confirmations': 0,
  };
}
