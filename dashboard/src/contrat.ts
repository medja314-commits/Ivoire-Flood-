/**
 * Contrat d'échange avec Firebase — recopie de `floodci/docs/contrat-int01.md` (branche mobile)
 * (carte Trello INT01). Les noms de champs et les valeurs sont ceux stockés dans
 * Firestore : ils doivent rester identiques à `floodci/lib/data/contrat.dart`.
 * Toute modification se fait d'abord dans le document, puis des deux côtés.
 */

/* ------------------------------------------------------------ signalements */

/**
 * Valeurs autorisées : de vraies listes (comparées par les tests à
 * `firebase/contrat-valeurs.json`), d'où sont déduits les types.
 */
import { QUARTIERS } from './donnees/quartiers';

export const VALEURS = {
  version: '0.2',
  collections: ['signalements', 'ouvrages', 'vigilances', 'episodes', 'abris', 'zones', 'consignes', 'numeros_urgence', 'previsions', 'comptes', 'journal', 'capteurs', 'alertes'],
  type_signalement: ['ouvrage', 'repere', 'situation', 'assistance'],
  statut_moderation: ['en_attente', 'valide', 'rejete', 'fusionne'],
  type_ouvrage: ['caniveau', 'dalot', 'canal', 'exutoire'],
  etat_ouvrage: ['bouche', 'ordures', 'casse', 'bon'],
  statut_traitement: ['signale', 'transmis', 'cure', 'verifie'],
  hauteur_classe: ['cheville', 'genou', 'taille', 'poitrine', 'tete'],
  duree: ['heures', 'jour', 'jours', 'inconnu'],
  date_precision: ['jour', 'semaine'],
  type_situation: ['eau_rue', 'eau_maison', 'route_coupee', 'debordement', 'glissement'],
  type_besoin: ['evacuation', 'abri', 'eau', 'nourriture'],
  service: ['gspm', 'onpc', 'mairie', 'samu', 'police'],
  suivi: ['transmis', 'pris_en_charge', 'resolu'],
  niveau_vigilance: ['jaune', 'orange', 'rouge'],
  role: ['administrateur', 'moderateur', 'agent_collectivite', 'gestionnaire_site', 'service_partenaire'],
  phase_consigne: ['avant', 'pendant', 'apres'],
  statut_capteur: ['actif', 'muet', 'hors_service'],
  qualite_mesure: ['valide', 'aberrante'],
  unite_mesure: ['cm', 'mm'],
  origine_alerte: ['capteur', 'seuil_pluie'],
  niveau_alerte: ['alerte', 'critique'],
  statut_alerte: ['a_valider', 'publiee', 'ecartee'],
  /** Actions qu'une réponse de l'assistant peut proposer (§4.1) : liste fermée. */
  action_assistant: ['urgence', 'abris', 'pluie', 'vigilance', 'signaler', 'conseils', 'carte'],
  champs_signalement: ['id', 'type', 'details', 'position', 'zone_id', 'cree_le', 'appareil', 'photo', 'statut', 'confirmations'],
} as const;

export type TypeSignalement = (typeof VALEURS.type_signalement)[number];
export type StatutModeration = (typeof VALEURS.statut_moderation)[number];
export type TypeOuvrage = (typeof VALEURS.type_ouvrage)[number];
export type EtatOuvrage = (typeof VALEURS.etat_ouvrage)[number];
export type StatutTraitement = (typeof VALEURS.statut_traitement)[number];
export type HauteurClasse = (typeof VALEURS.hauteur_classe)[number];
export type Duree = (typeof VALEURS.duree)[number];
export type TypeSituation = (typeof VALEURS.type_situation)[number];
export type TypeBesoin = (typeof VALEURS.type_besoin)[number];
export type Service = (typeof VALEURS.service)[number];
export type Suivi = (typeof VALEURS.suivi)[number];
export type StatutCapteur = (typeof VALEURS.statut_capteur)[number];
export type QualiteMesure = (typeof VALEURS.qualite_mesure)[number];
export type OrigineAlerte = (typeof VALEURS.origine_alerte)[number];
export type NiveauAlerte = (typeof VALEURS.niveau_alerte)[number];
export type StatutAlerte = (typeof VALEURS.statut_alerte)[number];
export type RoleCompte = (typeof VALEURS.role)[number];

/** Champs de `details`, propres à chaque type (contrat §2.1). */
export type Details =
  | { type: 'ouvrage'; details: { type_ouvrage: TypeOuvrage; etat: EtatOuvrage; ouvrage_id?: string } }
  | { type: 'repere'; details: { hauteur_classe: HauteurClasse; duree: Duree; date_episode: string; date_precision: (typeof VALEURS.date_precision)[number] } }
  | { type: 'situation'; details: { type_situation: TypeSituation; hauteur_classe?: HauteurClasse } }
  | { type: 'assistance'; details: { type_besoin: TypeBesoin; nb_personnes: number; personne_vulnerable: boolean } };

/** Position WGS84 (GeoPoint dans Firestore). */
export interface Position {
  latitude: number;
  longitude: number;
}

/** Collection `signalements`. */
export type Signalement = Details & {
  id: string;
  position: Position;
  zone_id: string;
  /** ISO 8601 (Timestamp dans Firestore). */
  cree_le: string;
  recu_le?: string;
  /** uid anonyme de l'appareil (Firebase Anonymous Auth). */
  appareil: string;
  /** Chemin Storage de la photo, `photos/{id}.jpg`. */
  photo: string | null;
  statut: StatutModeration;
  /** Appareils distincts ayant confirmé (D15), tenu par une fonction serveur. */
  confirmations: number;
  parent_id?: string | null;
  /** Heure de validation ou de rejet : sert au délai de traitement (GE20). */
  traite_le?: string | null;
  traite_par?: string | null;
  episode_id?: string | null;
  /** Circuit de transmission (§2.9) : service saisi, puis suivi par ce service. */
  service?: Service | null;
  suivi?: Suivi | null;
  transmis_le?: string | null;
  transmis_par?: string | null;
  suivi_maj_le?: string | null;
};

/* ------------------------------------------------------------ ouvrages */

/** Collection `ouvrages` (§2.2) : inventaire du drainage (PR02, PR03). */
export interface Ouvrage {
  id: string;
  type: TypeOuvrage;
  /** Repère lisible : « Caniveau du marché de Gesco ». */
  nom: string;
  position: Position;
  zone_id: string;
  etat: EtatOuvrage;
  statut_traitement: StatutTraitement;
  confirmations: number;
  /** Calculé par une fonction serveur (D14) ; null tant qu'elle n'existe pas. */
  score_priorite: number | null;
  date_dernier_curage: string | null;
  source: string;
  maj_le: string;
}

/** Sous-collection `ouvrages/{id}/historique` (§2.2) : chaque étape, photos avant et après (PR03). */
export interface EvenementOuvrage {
  date: string;
  texte: string;
  auteur_role: string;
  photo: string | null;
}

/** Collection `abris` (§2.5) : sites désignés par une autorité (GE14, RM08). */
export interface Abri {
  id: string;
  nom: string;
  position: Position;
  zone_id: string;
  /** Obligatoire : aucun lieu non désigné n'est présenté comme abri (T19). */
  designe_par: string;
  ouvert: boolean;
  capacite: number;
  occupation: number;
  besoins: string[];
  gestionnaire: string | null;
  maj_le: string;
}

/** Collection `zones` (§2.6). L'identifiant du document est le code. */
export interface ZoneContenu {
  id: string;
  code: string;
  nom: string;
  commune: string;
  centre: Position;
  seuil_pluie_24h_mm: number;
  pilote: boolean;
}

/** Collection `consignes` (§2.6) : fiches avant, pendant, après (PR07). */
export interface Consigne {
  id: string;
  phase: (typeof VALEURS.phase_consigne)[number];
  titre: string;
  texte: string;
  /** Source officielle, obligatoire (T07). */
  source: string;
  version: string;
  audio: string | null;
}

/** Collection `numeros_urgence` (§2.6) : non appelable tant que `verifie_le` est null. */
export interface NumeroUrgence {
  id: string;
  service: string;
  numero: string;
  source: string;
  verifie_le: string | null;
}

/* ------------------------------------------------------------ vigilances */

/** Collection `vigilances`. Seul un administrateur publie (RM03). */
export type NiveauVigilance = (typeof VALEURS.niveau_vigilance)[number];

export interface Vigilance {
  id: string;
  niveau: NiveauVigilance;
  phenomene: string;
  /** Communes concernées. */
  zones: string[];
  /** Obligatoire : rien n'est officiel sans bulletin SODEXAM (RM01). */
  reference_bulletin: string;
  debut: string;
  fin: string;
  publiee_le: string;
  /** uid du compte administrateur. */
  auteur: string;
  /** Nom affiché dans l'historique (GE21). */
  auteur_nom: string;
}

/**
 * Collection `brouillons_vigilance` : bulletin SODEXAM lu par l'agent IA
 * (Hermes). Jamais visible des habitants : l'administrateur relit, corrige
 * et publie lui-même la vigilance (RM01, RM03).
 */
export interface BrouillonVigilance {
  id: string;
  niveau: NiveauVigilance;
  phenomene: string;
  zones: string[];
  debut: string;
  fin: string;
  /** Peut manquer si l'agent ne l'a pas trouvée : l'administrateur la complète. */
  reference_bulletin: string;
  /** D'où vient le bulletin (ex. « Image reçue sur Telegram »). */
  source: string;
  /** Ce que l'agent a lu, pour comparer avec le bulletin d'origine. */
  extrait: string;
  statut: 'a_valider' | 'publie' | 'ecarte';
  cree_le: string;
}

/* ------------------------------------------------- capteurs (§2.10 à §2.12) */

/** Collection `capteurs` : capteurs de niveau d'eau dans les caniveaux (IOT01, IOT02). */
export interface Capteur {
  id: string;
  type: 'niveau_eau';
  position: Position;
  zone_id: string;
  ouvrage_id: string | null;
  hauteur_reference_cm: number;
  seuil_alerte_cm: number;
  seuil_critique_cm: number;
  statut: StatutCapteur;
  dernier_message_le: string | null;
  batterie_pct: number | null;
  /** RM16 : un capteur simulé est marqué « simulé » partout. */
  simule: boolean;
  /** Empreinte de la clé, jamais la clé elle-même. */
  cle_empreinte: string;
}

/** Sous-collection `capteurs/{id}/mesures`. */
export interface Mesure {
  capteur_id: string;
  horodatage: string;
  type: 'niveau_eau';
  valeur: number;
  unite: (typeof VALEURS.unite_mesure)[number];
  batterie_pct: number | null;
  qualite: QualiteMesure;
}

/** Collection `alertes` : créées « à valider », publiées ou écartées par l'administrateur (RM13). */
export interface Alerte {
  id: string;
  origine: OrigineAlerte;
  niveau: NiveauAlerte;
  capteur_id: string | null;
  zone_id: string;
  valeur: number;
  seuil: number;
  statut: StatutAlerte;
  cree_le: string;
  traite_le: string | null;
  traite_par: string | null;
  message: string | null;
}

/* ------------------------------------------------------------ journal */

/** Collection `journal` : écrite par les fonctions serveur seulement (RM07). */
export interface EntreeJournal {
  id: string;
  date: string;
  auteur: string;
  auteur_nom: string;
  action: string;
  detail: string;
}

/* ------------------------------------------------------------ libellés */

/** Nombre de confirmations d'appareils distincts jugé fiable (D15). */
export const SEUIL_CONFIRMATIONS = 2;

export const LIBELLE_TYPE: Record<TypeSignalement, string> = {
  ouvrage: 'Caniveau',
  repere: 'Marque de crue',
  situation: 'Situation de crise',
  assistance: "Demande d'aide",
};

export const LIBELLE_NIVEAU: Record<NiveauVigilance, string> = {
  jaune: 'Jaune',
  orange: 'Orange',
  rouge: 'Rouge',
};

/** Zones de la démonstration (codes définitifs à fixer, D02). */
export const ZONES: Record<string, string> = {
  gesco: 'Gesco (Yopougon)',
  niangon: 'Niangon (Yopougon)',
  banco: 'Banco (Attécoubé)',
  agban: 'Agban (Attécoubé)',
  riviera: 'Riviera (Cocody)',
  abobo_baoule: 'Abobo Baoulé (Abobo)',
};

const PAR_CODE = new Map(QUARTIERS.map((q) => [q.code, `${q.nom} (${q.commune})`]));

/** « Gesco (Yopougon) » : quartiers de démonstration, puis tous ceux d'Abidjan. */
export const nomZone = (zoneId: string) => ZONES[zoneId] ?? PAR_CODE.get(zoneId) ?? zoneId;

const OUVRAGE: Record<TypeOuvrage, string> = { caniveau: 'Caniveau', dalot: 'Dalot', canal: 'Canal', exutoire: "Sortie d'eau" };
const ETAT: Record<EtatOuvrage, string> = { bouche: 'bouché', ordures: "plein d'ordures", casse: 'cassé', bon: 'en bon état' };
const HAUTEUR: Record<HauteurClasse, string> = {
  cheville: "jusqu'à la cheville",
  genou: "jusqu'au genou",
  taille: "jusqu'à la taille",
  poitrine: "jusqu'à la poitrine",
  tete: 'plus haut que la tête',
};
const DUREE: Record<Duree, string> = { heures: 'quelques heures', jour: 'un jour', jours: 'plusieurs jours', inconnu: '' };
const SITUATION: Record<TypeSituation, string> = {
  eau_rue: 'Eau dans la rue',
  eau_maison: 'Eau dans les maisons',
  route_coupee: 'Route coupée',
  debordement: 'Caniveau qui déborde',
  glissement: 'Glissement de terrain',
};
const BESOIN: Record<TypeBesoin, string> = { evacuation: 'Aider à partir', abri: 'Un abri', eau: 'Eau potable', nourriture: 'Nourriture' };

/** Phrase lisible fabriquée à partir de `details` : rien n'est stocké en double. */
export function resumer(s: Details): string {
  switch (s.type) {
    case 'ouvrage':
      return `${OUVRAGE[s.details.type_ouvrage]} ${ETAT[s.details.etat]}`;
    case 'repere': {
      const duree = DUREE[s.details.duree];
      return `Eau montée ${HAUTEUR[s.details.hauteur_classe]}${duree ? `, ${duree}` : ''}`;
    }
    case 'situation': {
      const h = s.details.hauteur_classe;
      return `${SITUATION[s.details.type_situation]}${h ? `, ${HAUTEUR[h]}` : ''}`;
    }
    case 'assistance': {
      const d = s.details;
      return `${BESOIN[d.type_besoin]} · ${d.nb_personnes} personne${d.nb_personnes > 1 ? 's' : ''}${d.personne_vulnerable ? ' · personne fragile' : ''}`;
    }
  }
}

/* ------------------------------------------------- circuit des demandes (§2.9) */

export const LIBELLE_SERVICE: Record<Service, string> = {
  gspm: 'Sapeurs-pompiers (GSPM)',
  onpc: 'Protection civile (ONPC)',
  mairie: 'Mairie',
  samu: 'SAMU',
  police: 'Police',
};

export const LIBELLE_SUIVI: Record<Suivi, string> = {
  transmis: 'Transmis',
  pris_en_charge: 'Pris en charge',
  resolu: 'Résolu',
};

/** Étape suivante du suivi, tenue par le service (jamais de retour en arrière). */
export const SUIVI_SUIVANT: Record<Suivi, Suivi | null> = {
  transmis: 'pris_en_charge',
  pris_en_charge: 'resolu',
  resolu: null,
};

/**
 * Service proposé par défaut pour un signalement validé ; le modérateur
 * peut toujours en choisir un autre. Liste à confirmer (contrat §6, point 5).
 */
export function serviceSuggere(s: Details): Service {
  switch (s.type) {
    case 'assistance':
      return s.details.type_besoin === 'evacuation' ? 'gspm' : s.details.type_besoin === 'abri' ? 'mairie' : 'onpc';
    case 'situation':
      return s.details.type_situation === 'glissement' || s.details.type_situation === 'eau_maison'
        ? 'gspm'
        : s.details.type_situation === 'route_coupee'
          ? 'police'
          : 'mairie';
    default:
      return 'mairie';
  }
}

/**
 * Ce qui attend un service : demandes d'aide et situations de crise
 * validées, pas encore transmises. Les caniveaux suivent leur propre
 * circuit (mairie, TR01) et les marques de crue n'appellent pas d'intervention.
 */
export const aTransmettre = (s: Signalement) =>
  s.statut === 'valide' && !s.service && (s.type === 'assistance' || s.type === 'situation');

/** Lien vers la position exacte, pour que le service s'y rende. */
export const lienCarte = (p: Position) =>
  `https://www.openstreetmap.org/?mlat=${p.latitude}&mlon=${p.longitude}#map=18/${p.latitude}/${p.longitude}`;
