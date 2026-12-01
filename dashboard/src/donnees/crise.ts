import type { HauteurClasse, Ouvrage, Signalement, TypeSituation, Vigilance, ZoneContenu } from '../contrat';
import { estEnCours } from './regles';
import { classer, type Classement, type Ponderations } from './ouvrages';

/**
 * Mode crise (GE07, GE08, TR01). Fonctions pures, testables.
 *
 * Épisode : il s'ouvre avec la première vigilance en cours et se clôt à sa fin
 * (RM12). Les observations de situation n'appartiennent qu'à l'épisode en
 * cours : elles disparaissent de la carte à la clôture (expiration, T14). On
 * garde aussi celles des 12 heures avant la publication, parce que la pluie
 * précède souvent le bulletin (règle à confirmer).
 */

export const AVANCE_EPISODE_H = 12;

export interface Episode {
  debut: string;
  fin: string;
  /** Communes en vigilance. */
  communes: string[];
  /** Codes des quartiers de ces communes. */
  zones: string[];
}

export function episodeEnCours(vigilances: Vigilance[], zones: ZoneContenu[], maintenant = new Date()): Episode | null {
  const actives = vigilances.filter((v) => estEnCours(v.debut, v.fin, maintenant));
  if (actives.length === 0) return null;
  const communes = [...new Set(actives.flatMap((v) => v.zones))].sort();
  return {
    debut: actives.map((v) => v.debut).sort()[0],
    fin: actives.map((v) => v.fin).sort().at(-1)!,
    communes,
    zones: zones.filter((z) => communes.includes(z.commune)).map((z) => z.code),
  };
}

/** Situations et demandes de l'épisode : rien en dehors (expiration à la clôture). */
export function observationsEpisode(signalements: Signalement[], ep: Episode | null): Signalement[] {
  if (!ep) return [];
  const depuis = new Date(ep.debut).getTime() - AVANCE_EPISODE_H * 3_600_000;
  const jusqua = new Date(ep.fin).getTime();
  return signalements.filter((s) => {
    const t = new Date(s.cree_le).getTime();
    return (s.type === 'situation' || s.type === 'assistance') && s.statut !== 'rejete' && t >= depuis && t <= jusqua;
  });
}

/** Gravité d'une observation (proposition) : ce qui menace des personnes pèse le plus. */
const GRAVITE: Record<TypeSituation, number> = { eau_maison: 3, glissement: 3, route_coupee: 2, debordement: 2, eau_rue: 1 };
const HAUTEUR: Record<HauteurClasse, number> = { cheville: 1, genou: 1.5, taille: 2, poitrine: 3, tete: 3 };

export function gravite(s: Signalement): number {
  if (s.type === 'assistance') return s.details.personne_vulnerable ? 4 : 3;
  if (s.type !== 'situation') return 0;
  const h = s.details.hauteur_classe ? HAUTEUR[s.details.hauteur_classe] : 1;
  // Une observation confirmée par d'autres habitants compte davantage (TR02).
  return GRAVITE[s.details.type_situation] * h * (s.confirmations >= 2 ? 1.5 : 1);
}

export interface Secteur {
  zone_id: string;
  observations: number;
  parType: Partial<Record<TypeSituation, number>>;
  demandes: number;
  hauteurMax: HauteurClasse | null;
  score: number;
  rang: number;
}

const ORDRE_HAUTEUR: HauteurClasse[] = ['cheville', 'genou', 'taille', 'poitrine', 'tete'];

/** Agrégation par quartier et classement des secteurs prioritaires (GE08). */
export function secteurs(observations: Signalement[]): Secteur[] {
  const parZone = new Map<string, Secteur>();
  for (const s of observations) {
    const sec = parZone.get(s.zone_id) ?? { zone_id: s.zone_id, observations: 0, parType: {}, demandes: 0, hauteurMax: null, score: 0, rang: 0 };
    if (s.type === 'assistance') sec.demandes++;
    else if (s.type === 'situation') {
      sec.observations++;
      sec.parType[s.details.type_situation] = (sec.parType[s.details.type_situation] ?? 0) + 1;
      const h = s.details.hauteur_classe;
      if (h && (!sec.hauteurMax || ORDRE_HAUTEUR.indexOf(h) > ORDRE_HAUTEUR.indexOf(sec.hauteurMax))) sec.hauteurMax = h;
    }
    sec.score += gravite(s);
    parZone.set(s.zone_id, sec);
  }
  return [...parZone.values()]
    .map((s) => ({ ...s, score: Math.round(s.score * 10) / 10 }))
    .sort((a, b) => b.score - a.score || a.zone_id.localeCompare(b.zone_id))
    .map((s, i) => ({ ...s, rang: i + 1 }));
}

/**
 * Points à surveiller (GE07) : dès qu'une vigilance est active, les ouvrages
 * obstrués des quartiers en vigilance, classés par le score de priorisation,
 * avec leurs critères. Aucun point hors des zones en vigilance (T13).
 */
export function pointsASurveiller(
  ouvrages: Ouvrage[],
  signalements: Signalement[],
  poids: Ponderations,
  ep: Episode | null,
  maintenant = new Date(),
): Classement[] {
  if (!ep) return [];
  const concernes = ouvrages.filter((o) => ep.zones.includes(o.zone_id) && o.etat !== 'bon');
  return classer(concernes, signalements, poids, maintenant);
}
