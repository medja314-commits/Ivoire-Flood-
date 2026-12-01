import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../core/preferences.dart';
import 'file_attente.dart';
import 'models.dart';
import 'contenus.dart';
import 'quartiers_abidjan.dart';
import 'vigilances.dart';

// Données de démonstration, en attendant le choix du backend (D06) et les
// contrats d'échange (INT01). Les écrans ne lisent que ces providers :
// il suffira de les rebrancher sur le vrai dépôt.

const estDemonstration = true;

/// Quartiers proposés au choix (TR03) : ceux des 13 communes d'Abidjan.
const zonesDisponibles = quartiersAbidjan;

/// Quartier proposé tant que l'habitant n'en a choisi aucun : Gesco, zone pilote.
final zoneParDefaut = zonesDisponibles.firstWhere((z) => z.id == 'z-gesco');

/// Quartiers proposés, complétés par ceux que l'administrateur a ajoutés ou
/// renommés depuis le tableau de bord (collection `zones`, TR07).
final zonesDisponiblesProvider = Provider<List<Zone>>((ref) {
  final base = ref.watch(contenusProvider('zones')).value ?? const <Map<String, Object?>>[];
  if (base.isEmpty) return zonesDisponibles;
  final parId = {for (final z in zonesDisponibles) z.id: z};
  for (final d in base) {
    final z = zoneDepuisFirestore(d);
    if (z != null) parId[z.id] = z;
  }
  return parId.values.toList()
    ..sort((a, b) {
      final c = a.commune.compareTo(b.commune);
      return c != 0 ? c : a.nom.toLowerCase().compareTo(b.nom.toLowerCase());
    });
});

/// Nombre maximal de quartiers suivis (TR03, test T26).
const maxZonesSuivies = 3;

Zone? _zoneParId(List<Zone> zones, String? id) => zones.where((z) => z.id == id).firstOrNull;

/// Quartiers suivis, 1 à 3, sans géolocalisation (TR03). Gardés sur le
/// téléphone. Les alertes concerneront chacun d'eux (GE04).
final zonesSuiviesProvider = NotifierProvider<ZonesSuivies, List<Zone>>(ZonesSuivies.new);

class ZonesSuivies extends Notifier<List<Zone>> {
  @override
  List<Zone> build() {
    final prefs = ref.read(preferencesProvider);
    final disponibles = ref.watch(zonesDisponiblesProvider);
    final ids = (prefs.lire(Cles.zonesSuivies) ?? prefs.lire(Cles.zoneSuivie) ?? '').split(',');
    final zones = [for (final id in ids) ?_zoneParId(disponibles, id)];
    return zones.isEmpty ? [zoneParDefaut] : zones.take(maxZonesSuivies).toList();
  }

  /// Remplace la liste : au moins 1 quartier, au plus 3, sans doublon.
  void definir(List<Zone> zones) {
    final uniques = {for (final z in zones) z.id: z}.values.take(maxZonesSuivies).toList();
    if (uniques.isEmpty) return;
    state = uniques;
    ref.read(preferencesProvider).ecrire(Cles.zonesSuivies, uniques.map((z) => z.id).join(','));
  }
}

/// Quartier actif, affiché sur l'accueil, la carte et la pluie : toujours un
/// des quartiers suivis.
final zoneSuivieProvider = NotifierProvider<ZoneSuivie, Zone>(ZoneSuivie.new);

class ZoneSuivie extends Notifier<Zone> {
  @override
  Zone build() {
    final suivies = ref.watch(zonesSuiviesProvider);
    final actif = _zoneParId(suivies, ref.read(preferencesProvider).lire(Cles.zoneSuivie));
    return suivies.where((z) => z.id == actif?.id).firstOrNull ?? suivies.first;
  }

  /// Affiche ce quartier ; l'ajoute aux quartiers suivis s'il n'y est pas
  /// (en remplaçant le dernier si 3 sont déjà suivis).
  void choisir(Zone zone) {
    final suivies = ref.read(zonesSuiviesProvider);
    ref.read(preferencesProvider).ecrire(Cles.zoneSuivie, zone.id);
    if (!suivies.any((z) => z.id == zone.id)) {
      final base = suivies.length >= maxZonesSuivies ? suivies.sublist(0, maxZonesSuivies - 1) : suivies;
      ref.read(zonesSuiviesProvider.notifier).definir([...base, zone]); // reconstruit ce provider
    }
    state = zone;
  }
}

/// Dernier moment où l'app avait du réseau (GE15) : c'est la date des
/// données affichées hors connexion. Gardée sur le téléphone.
final derniereSynchroProvider = NotifierProvider<DerniereSynchro, DateTime?>(DerniereSynchro.new);

class DerniereSynchro extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    ref.listen(horsConnexionProvider, (_, suivant) {
      if (suivant.value == false) _maintenant();
    }, fireImmediately: true);
    return DateTime.tryParse(ref.read(preferencesProvider).lire(Cles.derniereSynchro) ?? '');
  }

  void _maintenant() {
    final t = DateTime.now();
    state = t;
    ref.read(preferencesProvider).ecrire(Cles.derniereSynchro, t.toIso8601String());
  }
}

/// Zone la plus proche d'un point : sert au bouton « Me localiser ».
Zone zoneLaPlusProche(LatLng p, [List<Zone> zones = zonesDisponibles]) {
  const d = Distance();
  return zones.reduce((a, b) => d(p, a.centre) <= d(p, b.centre) ? a : b);
}

/// Sites d'abri désignés (GE14, RM08). En démo, deux sites ouvrent quand une
/// vigilance est publiée, pour montrer le passage du mode veille au mode crise.
final abrisProvider = Provider<List<Abri>>((ref) {
  final crise = ref.watch(vigilanceProvider) != null;
  final maj = DateTime.now().subtract(const Duration(minutes: 40));
  return [
    Abri(
      id: 'a1',
      nom: 'École primaire de Gesco (démo)',
      position: const LatLng(5.3555, -4.0725),
      designePar: 'Mairie de Yopougon',
      ouvert: crise,
      capacite: 120,
      occupation: crise ? 45 : 0,
      majLe: maj,
      besoins: crise ? const ['Nattes', 'Eau potable'] : const [],
    ),
    Abri(
      id: 'a2',
      nom: 'Centre social de Yopougon (démo)',
      position: const LatLng(5.3440, -4.0805),
      designePar: 'Mairie de Yopougon',
      ouvert: crise,
      capacite: 60,
      occupation: crise ? 60 : 0,
      majLe: maj,
    ),
    Abri(
      id: 'a3',
      nom: 'Gymnase du Banco (démo)',
      position: const LatLng(5.3405, -4.0360),
      designePar: 'Mairie d\'Attécoubé',
      ouvert: false,
      capacite: 200,
      occupation: 0,
      majLe: maj,
    ),
  ];
});

/// Niveau simulé pour la démonstration ; null = aucune vigilance publiée.
final niveauDemoProvider = NotifierProvider<NiveauDemo, NiveauVigilance?>(NiveauDemo.new);

class NiveauDemo extends Notifier<NiveauVigilance?> {
  @override
  NiveauVigilance? build() => null;
  void choisir(NiveauVigilance? niveau) => state = niveau;
}

/// La vigilance affichée : celle publiée par l'administrateur pour une
/// commune suivie (Firestore), sauf si un niveau de démonstration est choisi.
final vigilanceProvider = Provider<Vigilance?>((ref) {
  final niveau = ref.watch(niveauDemoProvider);
  final maintenant = DateTime.now();
  if (niveau == null) {
    final publiees = ref.watch(vigilancesPublieesProvider).value ?? const [];
    final communes = {for (final z in ref.watch(zonesSuiviesProvider)) z.commune};
    return vigilanceApplicable(publiees, communes, maintenant);
  }
  return Vigilance(
    niveau: niveau,
    phenomene: 'Fortes pluies',
    zones: const ['Yopougon', 'Abobo', 'Attécoubé'],
    referenceBulletin: 'SODEXAM-DÉMO-001',
    debut: maintenant.subtract(const Duration(hours: 2)),
    fin: maintenant.add(const Duration(hours: 36)),
    publieeLe: maintenant.subtract(const Duration(hours: 1)),
  );
});

final previsionProvider = Provider<PrevisionPluie>(
  (ref) {
    final maintenant = DateTime.now();
    // Deux averses de fin d'après-midi, comme souvent en saison des pluies.
    double averse(int h) => switch (h % 24) { 16 => 4.0, 17 => 9.0, 18 => 6.0, 19 => 2.0, 3 || 4 => 0.5, _ => 0.0 };
    final debut = DateTime(maintenant.year, maintenant.month, maintenant.day, maintenant.hour);
    return PrevisionPluie(
      debut: debut,
      horaireMm: [for (var i = 0; i < 48; i++) averse(debut.hour + i)],
      quotidienMm: const [22, 21, 8, 0, 3, 15, 30],
      source: 'Open-Meteo',
      dateMaj: maintenant.subtract(const Duration(hours: 2)),
    );
  },
);

final _jour = DateTime(2026, 11, 10, 9);
DateTime _ilYa(int jours) => _jour.subtract(Duration(days: jours));

final ouvragesProvider = Provider<List<Ouvrage>>(
  (ref) => [
    Ouvrage(
      id: 'o1',
      type: 'Caniveau',
      nom: 'Rue du marché de Gesco',
      position: const LatLng(5.3537, -4.0761),
      etat: EtatOuvrage.bouche,
      statut: StatutTraitement.transmis,
      confirmations: 4,
      repereProches: 3,
      basFond: true,
      historique: [
        EvenementOuvrage(date: _ilYa(9), texte: 'Signalé bouché par des ordures', auteur: 'Habitant'),
        EvenementOuvrage(date: _ilYa(6), texte: 'État confirmé par 3 autres habitants'),
        EvenementOuvrage(date: _ilYa(2), texte: 'Transmis au service technique de la mairie', auteur: 'Agent de la mairie'),
      ],
    ),
    Ouvrage(
      id: 'o2',
      type: 'Dalot',
      nom: 'Carrefour de la pharmacie',
      position: const LatLng(5.3492, -4.0712),
      etat: EtatOuvrage.bon,
      statut: StatutTraitement.verifie,
      confirmations: 2,
      historique: [
        EvenementOuvrage(date: _ilYa(30), texte: 'Signalé bouché', auteur: 'Habitant'),
        EvenementOuvrage(date: _ilYa(25), texte: 'Transmis à la mairie', auteur: 'Agent de la mairie'),
        EvenementOuvrage(date: _ilYa(18), texte: 'Curé, photo après travaux', auteur: 'Agent de la mairie'),
        EvenementOuvrage(date: _ilYa(15), texte: 'Vérifié : l\'eau passe bien', auteur: 'Habitant'),
      ],
    ),
    Ouvrage(
      id: 'o3',
      type: 'Caniveau',
      nom: 'Derrière l\'école primaire',
      position: const LatLng(5.3571, -4.0688),
      etat: EtatOuvrage.cure,
      statut: StatutTraitement.cure,
      confirmations: 1,
      historique: [
        EvenementOuvrage(date: _ilYa(12), texte: 'Signalé plein de sable', auteur: 'Habitant'),
        EvenementOuvrage(date: _ilYa(8), texte: 'Transmis à la mairie', auteur: 'Agent de la mairie'),
        EvenementOuvrage(date: _ilYa(1), texte: 'Curé : à vérifier par un habitant', auteur: 'Agent de la mairie'),
      ],
    ),
    Ouvrage(
      id: 'o4',
      type: 'Canal',
      nom: 'Canal du bas-fond, côté autoroute',
      position: const LatLng(5.3460, -4.0790),
      etat: EtatOuvrage.bouche,
      statut: StatutTraitement.signale,
      confirmations: 1,
      repereProches: 5,
      basFond: true,
      historique: [
        EvenementOuvrage(date: _ilYa(3), texte: 'Signalé bouché par des herbes', auteur: 'Habitant'),
      ],
    ),
  ],
);

/// Seuil de confirmations au-delà duquel un signalement devient public sans
/// modération (D15 : 2 appareils distincts au départ).
const seuilConfirmations = 2;

/// Ouvrages que cet appareil a déjà confirmés : une seule confirmation par
/// appareil (TR02, critère du test T02).
final confirmesProvider = NotifierProvider<Confirmes, Set<String>>(Confirmes.new);

class Confirmes extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  /// Renvoie false si cet appareil avait déjà confirmé.
  bool confirmer(String ouvrageId) {
    if (state.contains(ouvrageId)) return false;
    state = {...state, ouvrageId};
    return true;
  }
}

/// Points à surveiller (GE07) : calculés seulement quand une vigilance est
/// active. Score provisoire à pondérations égales (D14), critères affichés.
/// Le vrai calcul se fera côté serveur (PostGIS) ; celui-ci sert la démo.
final pointsASurveillerProvider = Provider<List<PointASurveiller>>((ref) {
  if (ref.watch(vigilanceProvider) == null) return const [];
  final points = <PointASurveiller>[];
  for (final o in ref.watch(ouvragesProvider)) {
    final criteres = <String>[];
    var score = 0;
    if (o.etat == EtatOuvrage.bouche) {
      score++;
      criteres.add('Bouché, confirmé par ${o.confirmations} habitant${o.confirmations > 1 ? 's' : ''}');
    }
    if (o.basFond) {
      score++;
      criteres.add('En bas-fond');
    }
    if (o.repereProches > 0) {
      score++;
      criteres.add('${o.repereProches} marques de crue à proximité');
    }
    if (o.statut == StatutTraitement.signale || o.statut == StatutTraitement.transmis) {
      score++;
      criteres.add('Pas encore curé');
    }
    if (o.etat == EtatOuvrage.bouche) points.add(PointASurveiller(ouvrage: o, score: score, criteres: criteres));
  }
  return points..sort((a, b) => b.score.compareTo(a.score));
});

/// Couches d'exposition de démonstration autour de Gesco (PR01). Les vraies
/// viendront du traitement du relief (PR05) et du recueil de l'enquête.
const _sourceDemo = 'Données de démonstration';

final zonesExposeesProvider = Provider<List<ZoneExposee>>(
  (ref) => [
    ZoneExposee(
      id: 'ze1',
      nom: 'Bas-fond du canal',
      type: 'Bas-fond',
      contour: const [
        LatLng(5.3478, -4.0815),
        LatLng(5.3478, -4.0765),
        LatLng(5.3445, -4.0760),
        LatLng(5.3440, -4.0812),
      ],
      source: _sourceDemo,
      date: DateTime(2026, 11, 5),
      precision: 'Environ 30 m (relief)',
    ),
    ZoneExposee(
      id: 'ze2',
      nom: 'Rue du marché',
      type: 'Axe d\'écoulement',
      contour: const [
        LatLng(5.3550, -4.0775),
        LatLng(5.3552, -4.0745),
        LatLng(5.3530, -4.0742),
        LatLng(5.3528, -4.0772),
      ],
      source: _sourceDemo,
      date: DateTime(2026, 11, 5),
      precision: 'Environ 30 m (relief)',
    ),
  ],
);

final episodesHistoriquesProvider = Provider<List<EpisodeHistorique>>(
  (ref) => [
    EpisodeHistorique(
      id: 'eh1',
      titre: 'Inondation de juin (démo)',
      position: const LatLng(5.3505, -4.0730),
      bilan: 'Rues inondées, habitations touchées',
      source: _sourceDemo,
      date: DateTime(2024, 6, 16),
      precision: 'Localisation au quartier',
    ),
  ],
);

final reperesCrueProvider = Provider<List<RepereCrue>>(
  (ref) => [
    RepereCrue(
      id: 'rc1', position: const LatLng(5.3533, -4.0758), hauteur: 'genou', fiabilite: 'B',
      source: _sourceDemo, date: DateTime(2026, 6, 14),
    ),
    RepereCrue(
      id: 'rc2', position: const LatLng(5.3463, -4.0784), hauteur: 'taille', fiabilite: 'A',
      source: _sourceDemo, date: DateTime(2026, 6, 14),
    ),
    RepereCrue(
      id: 'rc3', position: const LatLng(5.3456, -4.0796), hauteur: 'cheville', fiabilite: 'C',
      source: _sourceDemo, date: DateTime(2025, 6, 20),
    ),
  ],
);

/// Autres numéros que le 180 (GE11). À vérifier par deux sources officielles
/// avant de renseigner `verifieLe` : d'ici là, ils ne sont pas appelables.
/// Le contenu sera modifiable sans nouvelle version de l'app (TR07).
/// Numéros affichés : ceux de la base (sauf le 180, présenté à part), ou à
/// défaut la liste intégrée ci-dessous.
final numerosUrgenceProvider = Provider<List<NumeroUrgence>>((ref) {
  final base = [
    for (final d in ref.watch(contenusProvider('numeros_urgence')).value ?? const <Map<String, Object?>>[])
      ?numeroDepuisFirestore(d),
  ].where((n) => n.numero != '180').toList()
    ..sort((a, b) => a.service.compareTo(b.service));
  return base.isEmpty ? numerosUrgence : base;
});

const numerosUrgence = [
  NumeroUrgence(service: 'SAMU (urgences médicales)', numero: '185', source: 'À vérifier'),
  NumeroUrgence(service: 'Police secours', numero: '170', source: 'À vérifier'),
  NumeroUrgence(service: 'Protection civile (ONPC)', numero: '', source: 'À compléter'),
];

/// Application officielle du GSPM : renvoi vers la boutique, sans doublon (GE11).
const lienAlertePompier180 = 'https://play.google.com/store/search?q=ALERTE%20POMPIER%20180&c=apps';

/// Version des consignes embarquées : affichée pour les dater (GE15).
final versionConsignes = DateTime(2026, 11, 10);

// Textes provisoires : les fiches définitives viennent de Mira (format JSON
// validé le 11/11), avec leur source.
final fichesProvider = Provider<Map<String, List<FicheConseil>>>((ref) {
  // Les consignes publiées depuis le tableau de bord remplacent les textes intégrés.
  final base = ref.watch(contenusProvider('consignes')).value ?? const <Map<String, Object?>>[];
  final fiches = fichesDepuisFirestore(base);
  if (fiches.values.any((l) => l.isNotEmpty)) return fiches;
  return _fichesIntegrees;
});

const _fichesIntegrees = <String, List<FicheConseil>>{
    'Avant': [
      FicheConseil(titre: 'Préparer un sac d\'urgence', texte: 'Papiers dans un sachet étanche, lampe, eau, médicaments, chargeur.'),
      FicheConseil(titre: 'Garder les caniveaux libres', texte: 'Ne pas y jeter d\'ordures ; signaler un ouvrage bouché dans « Signaler ».'),
    ],
    'Pendant': [
      FicheConseil(titre: 'Ne pas traverser l\'eau', texte: 'Quelques centimètres d\'eau qui coule suffisent à emporter une personne.'),
      FicheConseil(titre: 'Couper le courant', texte: 'Si l\'eau entre dans le logement et que c\'est sans danger.'),
    ],
    'Après': [
      FicheConseil(titre: 'Attendre l\'autorisation', texte: 'Ne revenir chez soi que lorsque les autorités l\'indiquent.'),
      FicheConseil(titre: 'Eau potable', texte: 'Ne pas boire l\'eau du robinet avant confirmation.'),
    ],
};
