import type { Abri, Alerte, BrouillonVigilance, Capteur, Details, EntreeJournal, EvenementOuvrage, Mesure, Ouvrage, StatutTraitement, Position, Service, Signalement, Suivi, TypeSignalement, Vigilance } from '../contrat';
import { LIBELLE_SERVICE, LIBELLE_SUIVI, LIBELLE_TYPE, nomZone, resumer, serviceSuggere, SUIVI_SUIVANT, VALEURS } from '../contrat';
import { LIBELLE_ROLE, peutCurer, peutModerer, peutModifierAbri, peutPublierVigilance, peutSuivre, type Compte } from '../auth/comptes';
import { erreursPublication, type SaisieVigilance } from './regles';
import { COMMUNES_ABIDJAN } from './quartiers';
import { capteursDemo } from './capteurs';
import { contenusDemo, erreursContenu, LIBELLE_COLLECTION, type CollectionContenu, type Contenus, type ElementContenu } from './contenus';
import { LIBELLE_CRITERE, ORDRE_CRITERES, ouvragesDemo, STATUT_TRAITEMENT, PONDERATIONS_PROPOSEES, ponderationsValides, type Ponderations } from './ouvrages';

/**
 * État du tableau de bord et ses actions, en fonctions pures (testables).
 * En démonstration tout vit en mémoire ; avec Firebase, chaque action
 * deviendra une écriture Firestore et l'état viendra des abonnements.
 */
export interface Etat extends Omit<Contenus, 'abris'> {
  signalements: Signalement[];
  vigilances: Vigilance[];
  /** Bulletins lus par l'agent IA, en attente de l'administrateur. */
  brouillons: BrouillonVigilance[];
  journal: EntreeJournal[];
  capteurs: Capteur[];
  /** Mesures des dernières 24 h, par capteur. */
  mesures: Record<string, Mesure[]>;
  alertes: Alerte[];
  ouvrages: Ouvrage[];
  /** Poids du score de priorisation (D14), réglables par l'administrateur. */
  ponderations: Ponderations;
  /** Historique de chaque ouvrage, visible par l'habitant dans l'app (PR03). */
  historiqueOuvrages: Record<string, EvenementOuvrage[]>;
  abris: Abri[];
}

/** Chaque action porte le compte qui l'a faite : le journal sait qui a fait quoi (RM07). */
export type Action =
  | { type: 'moderer'; id: string; statut: 'valide' | 'rejete'; auteur: Compte }
  | { type: 'transmettre'; id: string; service: Service; auteur: Compte }
  | { type: 'suivre'; id: string; suivi: Suivi; auteur: Compte }
  /** `id` : créé au clic, il rend la publication idempotente (jamais deux fois la même). */
  | { type: 'publier'; saisie: SaisieVigilance; auteur: Compte; id?: string }
  /** Brouillon de l'agent IA traité : publié (avec la vigilance créée) ou écarté. */
  | { type: 'traiterBrouillon'; id: string; statut: 'publie' | 'ecarte'; vigilanceId?: string; auteur: Compte }
  | { type: 'chargerBrouillons'; brouillons: BrouillonVigilance[] }
  | { type: 'publierAlerte'; id: string; message: string; auteur: Compte }
  | { type: 'ecarterAlerte'; id: string; auteur: Compte }
  | { type: 'ponderer'; ponderations: Ponderations; auteur: Compte }
  | { type: 'traiterOuvrage'; id: string; statut: StatutTraitement; photo?: string | null; auteur: Compte }
  | { type: 'enregistrerContenu'; collection: CollectionContenu; element: ElementContenu; auteur: Compte }
  | { type: 'supprimerContenu'; collection: CollectionContenu; id: string; auteur: Compte }
  | { type: 'majAbri'; id: string; ouvert: boolean; occupation: number; besoins: string[]; auteur: Compte }
  | { type: 'journaliser'; action: string; detail: string; auteur: Compte }
  /** Signalements reçus de Firestore : ils remplacent ceux de démonstration. */
  | { type: 'chargerSignalements'; signalements: Signalement[] }
  /** Vigilances reçues de Firestore : elles remplacent celles de démonstration. */
  | { type: 'chargerVigilances'; vigilances: Vigilance[] }
  /** Contenus reçus de Firestore (zones, consignes, numéros) : ils remplacent ceux de démonstration. */
  | { type: 'chargerContenus'; collection: CollectionContenu; elements: ElementContenu[] };

let compteur = 0;
const nouvelId = (prefixe: string) => `${prefixe}-${Date.now()}-${++compteur}`;

function noter(etat: Etat, auteur: Compte, action: string, detail: string): EntreeJournal[] {
  return [
    { id: nouvelId('j'), date: new Date().toISOString(), auteur: auteur.pseudo, auteur_nom: auteur.nom, action, detail },
    ...etat.journal,
  ];
}

export function reducteur(etat: Etat, a: Action): Etat {
  // Une branche traite chaque type d'action; les pages demandent une action,
  // mais c'est ici que les règles sont vérifiées avant de modifier les données.
  switch (a.type) {
    case 'chargerContenus':
      return { ...etat, [a.collection]: a.elements };
    case 'chargerVigilances':
      return { ...etat, vigilances: [...a.vigilances].sort((x, y) => y.publiee_le.localeCompare(x.publiee_le)) };
    case 'chargerBrouillons':
      return { ...etat, brouillons: [...a.brouillons].sort((x, y) => y.cree_le.localeCompare(x.cree_le)) };
    case 'traiterBrouillon': {
      const b = etat.brouillons.find((x) => x.id === a.id);
      if (!b || b.statut !== 'a_valider' || !peutPublierVigilance(a.auteur)) return etat;
      return {
        ...etat,
        brouillons: etat.brouillons.map((x) => (x.id === a.id ? { ...x, statut: a.statut } : x)),
        journal: noter(
          etat,
          a.auteur,
          a.statut === 'publie' ? 'Brouillon IA publié' : 'Brouillon IA écarté',
          `${b.niveau} · ${b.zones.join(', ')} · ${b.source}`,
        ),
      };
    }
    case 'chargerSignalements':
      return { ...etat, signalements: [...a.signalements].sort((x, y) => y.cree_le.localeCompare(x.cree_le)) };
    case 'moderer': {
      const s = etat.signalements.find((x) => x.id === a.id);
      if (!s || s.statut !== 'en_attente' || !peutModerer(a.auteur)) return etat;
      return {
        ...etat,
        signalements: etat.signalements.map((x) =>
          x.id === a.id ? { ...x, statut: a.statut, traite_le: new Date().toISOString(), traite_par: a.auteur.pseudo } : x,
        ),
        journal: noter(
          etat,
          a.auteur,
          a.statut === 'valide' ? 'Signalement validé' : 'Signalement rejeté',
          `${LIBELLE_TYPE[s.type]} · ${resumer(s)} · ${nomZone(s.zone_id)}`,
        ),
      };
    }
    case 'transmettre': {
      // Circuit §2.9 : seulement un signalement validé, pas encore transmis,
      // par un administrateur ou un modérateur.
      const s = etat.signalements.find((x) => x.id === a.id);
      if (!s || s.statut !== 'valide' || s.service || !peutModerer(a.auteur) || !VALEURS.service.includes(a.service)) return etat;
      const maintenant = new Date().toISOString();
      return {
        ...etat,
        signalements: etat.signalements.map((x) =>
          x.id === a.id
            ? { ...x, service: a.service, suivi: 'transmis', transmis_le: maintenant, transmis_par: a.auteur.pseudo, suivi_maj_le: maintenant }
            : x,
        ),
        journal: noter(etat, a.auteur, 'Demande transmise', `${LIBELLE_TYPE[s.type]} · ${resumer(s)} · ${nomZone(s.zone_id)} → ${LIBELLE_SERVICE[a.service]}`),
      };
    }
    case 'suivre': {
      // Le service avance d'une étape à la fois : transmis → pris en charge → résolu.
      const s = etat.signalements.find((x) => x.id === a.id);
      if (!s || !s.suivi || SUIVI_SUIVANT[s.suivi] !== a.suivi || !peutSuivre(a.auteur, s)) return etat;
      return {
        ...etat,
        signalements: etat.signalements.map((x) => (x.id === a.id ? { ...x, suivi: a.suivi, suivi_maj_le: new Date().toISOString() } : x)),
        journal: noter(etat, a.auteur, `Demande : ${LIBELLE_SUIVI[a.suivi].toLowerCase()}`, `${LIBELLE_TYPE[s.type]} · ${resumer(s)} · ${nomZone(s.zone_id)}`),
      };
    }
    case 'publier': {
      // Garde-fous : un écran ne doit jamais pouvoir contourner les règles,
      // ni un modérateur publier une vigilance (RM03, T27).
      if (!peutPublierVigilance(a.auteur) || erreursPublication(a.saisie).length > 0) return etat;
      const s = a.saisie;
      const v: Vigilance = {
        id: a.id ?? nouvelId('v'),
        niveau: s.niveau,
        phenomene: s.phenomene.trim() || 'Fortes pluies',
        zones: [...s.zones].sort(),
        reference_bulletin: s.referenceBulletin.trim(),
        debut: s.debut.toISOString(),
        fin: s.fin.toISOString(),
        publiee_le: new Date().toISOString(),
        auteur: a.auteur.pseudo,
        auteur_nom: a.auteur.nom,
      };
      return {
        ...etat,
        vigilances: [v, ...etat.vigilances],
        journal: noter(etat, a.auteur, 'Vigilance publiée', `${v.niveau} · ${v.zones.join(', ')} · bulletin ${v.reference_bulletin}`),
      };
    }
    case 'publierAlerte':
    case 'ecarterAlerte': {
      // RM13 : seul l'administrateur décide ; une alerte n'est traitée qu'une fois.
      const al = etat.alertes.find((x) => x.id === a.id);
      if (!al || al.statut !== 'a_valider' || !peutPublierVigilance(a.auteur)) return etat;
      const publier = a.type === 'publierAlerte';
      const message = publier ? a.message.trim() : null;
      if (publier && !message) return etat;
      const quoi = `${al.niveau === 'critique' ? 'Critique' : 'Alerte'} · ${al.capteur_id ?? 'pluie prévue'} · ${nomZone(al.zone_id)} · ${al.valeur} ${al.origine === 'capteur' ? 'cm' : 'mm'}`;
      return {
        ...etat,
        alertes: etat.alertes.map((x) =>
          x.id === a.id
            ? { ...x, statut: publier ? 'publiee' : 'ecartee', message, traite_le: new Date().toISOString(), traite_par: a.auteur.pseudo }
            : x,
        ),
        journal: noter(etat, a.auteur, publier ? 'Information publiée' : 'Alerte écartée', quoi),
      };
    }
    case 'ponderer': {
      // Réglage réservé à l'administrateur, journalisé (TR05, T24).
      if (!peutPublierVigilance(a.auteur) || !ponderationsValides(a.ponderations)) return etat;
      const detail = ORDRE_CRITERES.map((k) => `${LIBELLE_CRITERE[k].titre} ${a.ponderations[k]}`).join(' · ');
      return { ...etat, ponderations: { ...a.ponderations }, journal: noter(etat, a.auteur, 'Pondérations modifiées', detail) };
    }
    case 'traiterOuvrage': {
      // Cycle RM06 : signalé → transmis (modération) → curé (agent de la commune) → vérifié (modération).
      const o = etat.ouvrages.find((x) => x.id === a.id);
      if (!o || TRAITEMENT_SUIVANT[o.statut_traitement] !== a.statut) return etat;
      const autorise = a.statut === 'cure' ? peutCurer(a.auteur, o) : peutModerer(a.auteur);
      if (!autorise) return etat;
      const maintenant = new Date().toISOString();
      const evenement: EvenementOuvrage = {
        date: maintenant,
        texte: TEXTE_TRAITEMENT[a.statut],
        auteur_role: LIBELLE_ROLE[a.auteur.role],
        photo: a.photo ?? null,
      };
      return {
        ...etat,
        ouvrages: etat.ouvrages.map((x) =>
          x.id === a.id
            ? { ...x, statut_traitement: a.statut, maj_le: maintenant, ...(a.statut === 'cure' ? { etat: 'bon' as const, date_dernier_curage: maintenant } : {}) }
            : x,
        ),
        historiqueOuvrages: { ...etat.historiqueOuvrages, [a.id]: [...(etat.historiqueOuvrages[a.id] ?? []), evenement] },
        journal: noter(etat, a.auteur, `Ouvrage : ${STATUT_TRAITEMENT[a.statut].toLowerCase()}`, `${o.nom} · ${nomZone(o.zone_id)}${a.photo ? ' · avec photo' : ''}`),
      };
    }
    case 'majAbri': {
      const ab = etat.abris.find((x) => x.id === a.id);
      if (!ab || !peutModifierAbri(a.auteur, a.id)) return etat;
      if (!Number.isInteger(a.occupation) || a.occupation < 0 || a.occupation > ab.capacite) return etat;
      const besoins = a.besoins.map((b) => b.trim()).filter(Boolean);
      return {
        ...etat,
        abris: etat.abris.map((x) =>
          x.id === a.id ? { ...x, ouvert: a.ouvert, occupation: a.occupation, besoins, maj_le: new Date().toISOString() } : x,
        ),
        journal: noter(etat, a.auteur, 'Abri mis à jour', `${ab.nom} · ${a.ouvert ? 'ouvert' : 'fermé'} · ${a.occupation}/${ab.capacite}`),
      };
    }
    case 'enregistrerContenu': {
      // TR07 : réservé à l'administrateur ; l'app lit ces contenus à sa prochaine synchronisation.
      if (!peutPublierVigilance(a.auteur)) return etat;
      const liste = etat[a.collection] as ElementContenu[];
      if (erreursContenu(a.collection, a.element as unknown as Record<string, unknown>, liste).length > 0) return etat;
      const existe = liste.some((x) => x.id === a.element.id);
      const nouvelle = existe ? liste.map((x) => (x.id === a.element.id ? a.element : x)) : [...liste, a.element];
      return {
        ...etat,
        [a.collection]: nouvelle,
        journal: noter(etat, a.auteur, `${LIBELLE_COLLECTION[a.collection]} : ${existe ? 'modifié' : 'ajouté'}`, libelleElement(a.element)),
      };
    }
    case 'supprimerContenu': {
      if (!peutPublierVigilance(a.auteur)) return etat;
      const liste = etat[a.collection] as ElementContenu[];
      const el = liste.find((x) => x.id === a.id);
      if (!el) return etat;
      return {
        ...etat,
        [a.collection]: liste.filter((x) => x.id !== a.id),
        journal: noter(etat, a.auteur, `${LIBELLE_COLLECTION[a.collection]} : supprimé`, libelleElement(el)),
      };
    }
    case 'journaliser':
      return { ...etat, journal: noter(etat, a.auteur, a.action, a.detail) };
  }
}

function libelleElement(e: ElementContenu): string {
  if ('titre' in e) return e.titre;
  if ('numero' in e) return `${e.service} ${e.numero}`.trim();
  if ('code' in e) return `${e.nom} (${e.code})`;
  return e.nom;
}

/** Une seule étape à la fois, jamais en arrière (RM06). */
const TRAITEMENT_SUIVANT: Record<StatutTraitement, StatutTraitement | null> = {
  signale: 'transmis',
  transmis: 'cure',
  cure: 'verifie',
  verifie: null,
};

const TEXTE_TRAITEMENT: Record<StatutTraitement, string> = {
  signale: 'Signalé',
  transmis: 'Transmis à la mairie',
  cure: 'Curé par la commune',
  verifie: 'Curage vérifié',
};

/** Communes proposées à la publication (à remplacer par les zones HDX). */
/** Communes proposées pour une vigilance : les 13 du District d'Abidjan. */
export const COMMUNES = COMMUNES_ABIDJAN;

/** Générateur pseudo-aléatoire à graine : la démo est identique à chaque ouverture. */
function aleatoire(graine: number) {
  let s = graine;
  return () => {
    s = (s * 1664525 + 1013904223) % 4294967296;
    return s / 4294967296;
  };
}

const CENTRES: Record<string, Position> = {
  gesco: { latitude: 5.352, longitude: -4.074 },
  niangon: { latitude: 5.335, longitude: -4.095 },
  banco: { latitude: 5.342, longitude: -4.038 },
  agban: { latitude: 5.335, longitude: -4.032 },
  riviera: { latitude: 5.36, longitude: -3.965 },
  abobo_baoule: { latitude: 5.43, longitude: -4.02 },
};
const CODES_ZONES = Object.keys(CENTRES);

/** Détails plausibles pour chaque type, tirés au hasard (graine fixe). */
function detailsAuHasard(type: TypeSignalement, r: () => number): Details {
  const un = <T,>(l: readonly T[]) => l[Math.floor(r() * l.length)];
  switch (type) {
    case 'ouvrage':
      return { type, details: { type_ouvrage: un(['caniveau', 'caniveau', 'dalot', 'canal'] as const), etat: un(['bouche', 'ordures', 'casse'] as const) } };
    case 'repere':
      return { type, details: { hauteur_classe: un(['cheville', 'genou', 'taille'] as const), duree: un(['heures', 'jour', 'jours'] as const), date_episode: '2026-06-14', date_precision: 'jour' } };
    case 'situation':
      return { type, details: { type_situation: un(['eau_rue', 'eau_maison', 'route_coupee', 'debordement'] as const), hauteur_classe: un(['cheville', 'genou'] as const) } };
    case 'assistance':
      return { type, details: { type_besoin: un(['abri', 'eau', 'evacuation'] as const), nb_personnes: 1 + Math.floor(r() * 6), personne_vulnerable: r() < 0.4 } };
  }
}

/**
 * Historique traité des 7 derniers jours, pour les graphiques. Plus de
 * signalements les jours de pluie, comme on peut s’y attendre en saison.
 */
function historique(maintenant: Date): Signalement[] {
  const r = aleatoire(2026);
  const types: TypeSignalement[] = ['ouvrage', 'ouvrage', 'ouvrage', 'repere', 'situation', 'situation', 'assistance'];
  const parJour = [6, 9, 4, 14, 18, 7, 5]; // il y a 7 jours → hier
  const sortie: Signalement[] = [];
  parJour.forEach((n, i) => {
    const joursAvant = 7 - i;
    for (let k = 0; k < n; k++) {
      const type = types[Math.floor(r() * types.length)];
      const cree = new Date(maintenant.getTime() - joursAvant * 86_400_000 + Math.floor(r() * 20) * 3_600_000);
      const delaiH = 0.5 + r() * 9;
      const valide = r() < 0.82;
      const zone = CODES_ZONES[Math.floor(r() * r() * CODES_ZONES.length)]; // quelques quartiers plus touchés
      const id = `h${i}-${k}`;
      const details = detailsAuHasard(type, r);
      const transmis = valide && (type === 'assistance' || type === 'situation');
      const fin = new Date(cree.getTime() + (delaiH + 1) * 3_600_000).toISOString();
      sortie.push({
        ...details,
        ...(transmis ? { service: serviceSuggere(details), suivi: 'resolu' as const, transmis_le: fin, transmis_par: 'moderateur', suivi_maj_le: fin } : {}),
        id,
        position: CENTRES[zone],
        zone_id: zone,
        cree_le: cree.toISOString(),
        appareil: `demo-${Math.floor(r() * 40)}`,
        photo: r() < 0.5 ? `photos/${id}.jpg` : null,
        confirmations: Math.floor(r() * 4),
        statut: valide ? 'valide' : 'rejete',
        traite_le: new Date(cree.getTime() + delaiH * 3_600_000).toISOString(),
        traite_par: 'moderateur',
      });
    }
  });
  return sortie;
}

export function etatDemo(maintenant = new Date()): Etat {
  const ilYa = (minutes: number) => new Date(maintenant.getTime() - minutes * 60_000).toISOString();
  const nouveau = (id: string, zone: string, minutes: number, confirmations: number, photo: boolean) => ({
    id,
    position: CENTRES[zone],
    zone_id: zone,
    cree_le: ilYa(minutes),
    appareil: `demo-${id}`,
    photo: photo ? `photos/${id}.jpg` : null,
    confirmations,
    statut: 'en_attente' as const,
  });
  return {
    signalements: [
      ...historique(maintenant),
      { ...nouveau('s1', 'gesco', 12, 1, true), type: 'ouvrage', details: { type_ouvrage: 'caniveau', etat: 'ordures' } },
      { ...nouveau('s2', 'gesco', 25, 0, false), type: 'situation', details: { type_situation: 'eau_maison', hauteur_classe: 'genou' } },
      { ...nouveau('s3', 'banco', 70, 2, true), type: 'repere', details: { hauteur_classe: 'taille', duree: 'jours', date_episode: '2026-11-11', date_precision: 'jour' } },
      { ...nouveau('s4', 'banco', 95, 0, false), type: 'situation', details: { type_situation: 'glissement' } },
      { ...nouveau('s5', 'riviera', 180, 3, false), type: 'ouvrage', details: { type_ouvrage: 'dalot', etat: 'casse' } },
      { ...nouveau('s6', 'gesco', 8, 0, false), type: 'assistance', details: { type_besoin: 'evacuation', nb_personnes: 5, personne_vulnerable: true } },
      // Déjà validée et transmise aux pompiers, en attente de prise en charge.
      {
        ...nouveau('s7', 'banco', 40, 1, false),
        statut: 'valide',
        traite_le: ilYa(30),
        traite_par: 'moderateur',
        type: 'assistance',
        details: { type_besoin: 'abri', nb_personnes: 3, personne_vulnerable: false },
        service: 'mairie',
        suivi: 'transmis',
        transmis_le: ilYa(28),
        transmis_par: 'moderateur',
        suivi_maj_le: ilYa(28),
      },
      {
        ...nouveau('s8', 'banco', 55, 2, false),
        statut: 'valide',
        traite_le: ilYa(45),
        traite_par: 'moderateur',
        type: 'situation',
        details: { type_situation: 'glissement' },
        service: 'gspm',
        suivi: 'transmis',
        transmis_le: ilYa(42),
        transmis_par: 'moderateur',
        suivi_maj_le: ilYa(42),
      },
    ],
    vigilances: [],
    // Démonstration : un bulletin tel que l'agent IA le dépose (sans référence).
    brouillons: [
      {
        id: 'brouillon-demo',
        niveau: 'orange',
        phenomene: 'Fortes pluies et orages',
        zones: ['Cocody', 'Yopougon', 'Bassam'],
        debut: ilYa(60),
        fin: new Date(maintenant.getTime() + 23 * 3_600_000).toISOString(),
        reference_bulletin: '',
        source: 'Image reçue sur Telegram',
        extrait: 'Vigilance orange : fortes pluies et orages sur Cocody, Yopougon et Grand-Bassam.',
        statut: 'a_valider',
        cree_le: ilYa(5),
      },
    ],
    journal: [],
    ...capteursDemo(maintenant),
    ouvrages: ouvragesDemo(maintenant),
    ponderations: { ...PONDERATIONS_PROPOSEES },
    historiqueOuvrages: {},
    ...contenusDemo(maintenant),
  };
}
