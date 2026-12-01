import 'package:latlong2/latlong.dart';

enum NiveauVigilance { verte, jaune, orange, rouge }

enum EtatOuvrage { bon, bouche, cure }

class Zone {
  const Zone({required this.id, required this.nom, required this.commune, required this.centre});
  final String id;
  final String nom;
  final String commune;

  /// Point de référence de la zone : sert sans géolocalisation (TR03).
  final LatLng centre;

  String get libelle => '$nom ($commune)';

  /// Code de zone du contrat d'échange (`gesco`), sans le préfixe interne `z-`.
  String get code => id.startsWith('z-') ? id.substring(2) : id;
}

/// Site de mise à l'abri (GE14). Un lieu n'est présenté comme abri que s'il
/// est désigné par une autorité (RM08).
class Abri {
  const Abri({
    required this.id,
    required this.nom,
    required this.position,
    required this.designePar,
    required this.ouvert,
    required this.capacite,
    required this.occupation,
    required this.majLe,
    this.besoins = const [],
  });
  final String id;
  final String nom;
  final LatLng position;
  final String designePar;
  final bool ouvert;
  final int capacite;
  final int occupation;
  final DateTime majLe;
  final List<String> besoins;

  bool get plein => occupation >= capacite;
}

class Vigilance {
  const Vigilance({
    required this.niveau,
    required this.phenomene,
    required this.zones,
    required this.referenceBulletin,
    required this.debut,
    required this.fin,
    required this.publieeLe,
  });
  final NiveauVigilance niveau;
  final String phenomene;
  final List<String> zones;

  /// Obligatoire : rien n'est présenté comme officiel sans bulletin SODEXAM.
  final String referenceBulletin;
  final DateTime debut;
  final DateTime fin;

  /// Date de relais par FloodCi : affichée pour dater l'information (GE15).
  final DateTime publieeLe;
}

/// Prévision de pluie (GE01) : prévision de modèle, jamais officielle.
class PrevisionPluie {
  const PrevisionPluie({
    required this.debut,
    required this.horaireMm,
    required this.quotidienMm,
    required this.source,
    required this.dateMaj,
  });

  /// Heure de la première valeur horaire.
  final DateTime debut;

  /// 48 valeurs : pluie prévue heure par heure (mm).
  final List<double> horaireMm;

  /// 7 valeurs : pluie prévue jour par jour (mm), à partir d'aujourd'hui.
  final List<double> quotidienMm;
  final String source;
  final DateTime dateMaj;

  double get cumul48hMm => horaireMm.fold(0, (s, v) => s + v);
}

/// Cycle de traitement d'un ouvrage (PR03, RM06) : signalé → transmis →
/// curé → vérifié, puis de nouveau signalé si le problème revient.
enum StatutTraitement { signale, transmis, cure, verifie }

/// Une étape de la vie d'un ouvrage, visible par l'habitant.
class EvenementOuvrage {
  const EvenementOuvrage({required this.date, required this.texte, this.auteur});
  final DateTime date;
  final String texte;

  /// « Habitant », « Agent de la mairie »… jamais un nom de personne.
  final String? auteur;
}

class Ouvrage {
  const Ouvrage({
    required this.id,
    required this.type,
    required this.position,
    required this.etat,
    this.nom = '',
    this.statut = StatutTraitement.signale,
    this.confirmations = 0,
    this.historique = const [],
    this.source = 'Signalement d\'habitant',
    this.repereProches = 0,
    this.basFond = false,
  });
  final String id;
  final String type;
  final LatLng position;
  final EtatOuvrage etat;

  /// Repère lisible : rue, carrefour, bâtiment proche.
  final String nom;
  final StatutTraitement statut;

  /// Nombre d'appareils distincts ayant confirmé l'état (TR02, D15).
  final int confirmations;
  final List<EvenementOuvrage> historique;
  final String source;

  /// Critères de l'anticipation ciblée (GE07, D14).
  final int repereProches;
  final bool basFond;
}

/// Un point à surveiller pendant une vigilance (GE07) : chaque point garde
/// les critères qui l'ont classé, pour que le classement reste explicable.
class PointASurveiller {
  const PointASurveiller({required this.ouvrage, required this.score, required this.criteres});
  final Ouvrage ouvrage;
  final int score;
  final List<String> criteres;
}

/// Objets de la carte d'exposition (PR01) : chacun porte obligatoirement
/// sa source, sa date et sa précision (critère T01 : aucun objet sans source).
class ZoneExposee {
  const ZoneExposee({
    required this.id,
    required this.nom,
    required this.type,
    required this.contour,
    required this.source,
    required this.date,
    required this.precision,
  });
  final String id;
  final String nom;

  /// Bas-fond, axe d'écoulement, zone inondable…
  final String type;
  final List<LatLng> contour;
  final String source;
  final DateTime date;
  final String precision;
}

class EpisodeHistorique {
  const EpisodeHistorique({
    required this.id,
    required this.titre,
    required this.position,
    required this.bilan,
    required this.source,
    required this.date,
    required this.precision,
  });
  final String id;
  final String titre;
  final LatLng position;
  final String bilan;
  final String source;
  final DateTime date;
  final String precision;
}

/// Marque de crue (PR04) : hauteur par classe de silhouette, fiabilité A, B, C.
class RepereCrue {
  const RepereCrue({
    required this.id,
    required this.position,
    required this.hauteur,
    required this.fiabilite,
    required this.source,
    required this.date,
  });
  final String id;
  final LatLng position;
  final String hauteur;
  final String fiabilite;
  final String source;
  final DateTime date;
}

/// Numéro d'urgence (GE11). Seul un numéro vérifié par deux sources
/// officielles, avec sa date de vérification, peut être appelé depuis l'app.
class NumeroUrgence {
  const NumeroUrgence({required this.service, required this.numero, required this.source, this.verifieLe});
  final String service;

  /// Vide tant que le numéro n'est pas connu.
  final String numero;
  final String source;
  final DateTime? verifieLe;

  bool get appelable => verifieLe != null && numero.isNotEmpty;
}

class FicheConseil {
  const FicheConseil({required this.titre, required this.texte});
  final String titre;
  final String texte;
}
