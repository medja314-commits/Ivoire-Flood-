import type { EtatOuvrage, Ouvrage, Position, Signalement, StatutTraitement, TypeOuvrage } from '../contrat';
import { nomZone } from '../contrat';

/**
 * Score de priorisation des ouvrages (TR01, D14 : proposition à valider).
 * Il additionne quatre critères pondérés et visibles (cahier §3.2) :
 * obstruction signalée et confirmée, exposition en aval, marques de crue à
 * proximité, temps écoulé depuis le dernier curage. Chaque critère vaut de
 * 0 à 1 ; le score est la somme des critères multipliés par leur poids.
 * Fonctions pures : le même état donne toujours le même classement (T24).
 */

export type Critere = 'obstruction' | 'exposition' | 'reperes' | 'curage';

export type Ponderations = Record<Critere, number>;

/** Proposition de départ (D14), réglable par l'administrateur. Somme 100 : le score va de 0 à 100. */
export const PONDERATIONS_PROPOSEES: Ponderations = { obstruction: 40, exposition: 25, reperes: 20, curage: 15 };

export const LIBELLE_CRITERE: Record<Critere, { titre: string; explication: string }> = {
  obstruction: { titre: 'Obstruction', explication: 'bouché ou plein d’ordures, et confirmé par au moins 2 habitants' },
  exposition: { titre: 'Exposition en aval', explication: 'ouvrage dans un bas-fond ou une zone exposée' },
  reperes: { titre: 'Marques de crue proches', explication: 'marques validées à moins de 200 m (3 et plus = maximum)' },
  curage: { titre: 'Dernier curage', explication: 'mois écoulés depuis le dernier curage (12 et plus, ou jamais = maximum)' },
};

export const ORDRE_CRITERES: Critere[] = ['obstruction', 'exposition', 'reperes', 'curage'];

const POIDS_ETAT: Record<EtatOuvrage, number> = { bouche: 1, ordures: 0.8, casse: 0.5, bon: 0 };

/** Bas-fonds et zones exposées de la démo (à remplacer par les zones HDX et le HAND, PR01). */
export const ZONES_EXPOSEES: { nom: string; centre: Position; rayonM: number }[] = [
  { nom: 'Bas-fond de Gesco', centre: { latitude: 5.3539, longitude: -4.0758 }, rayonM: 250 },
  { nom: 'Ravin du Banco', centre: { latitude: 5.3425, longitude: -4.0381 }, rayonM: 300 },
  { nom: 'Cuvette de la Riviera', centre: { latitude: 5.3600, longitude: -3.9650 }, rayonM: 200 },
];

/** Distance en mètres entre deux positions (formule de haversine). */
export function distanceM(a: Position, b: Position): number {
  const R = 6_371_000;
  const rad = (d: number) => (d * Math.PI) / 180;
  const dLat = rad(b.latitude - a.latitude);
  const dLon = rad(b.longitude - a.longitude);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.latitude)) * Math.cos(rad(b.latitude)) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(h));
}

export interface Classement {
  ouvrage: Ouvrage;
  criteres: Record<Critere, number>;
  /** Points apportés par chaque critère (critère × poids). */
  points: Record<Critere, number>;
  score: number;
  rang: number;
}

export function criteres(o: Ouvrage, signalements: Signalement[], maintenant: Date): Record<Critere, number> {
  const obstruction = POIDS_ETAT[o.etat] * (o.confirmations >= 2 ? 1 : 0.6);
  const exposition = ZONES_EXPOSEES.some((z) => distanceM(o.position, z.centre) <= z.rayonM) ? 1 : 0;
  const reperes = signalements.filter(
    (s) => s.type === 'repere' && s.statut === 'valide' && distanceM(o.position, s.position) <= 200,
  ).length;
  const mois = o.date_dernier_curage
    ? (maintenant.getTime() - new Date(o.date_dernier_curage).getTime()) / (30.44 * 86_400_000)
    : 12;
  return {
    obstruction,
    exposition,
    reperes: Math.min(reperes, 3) / 3,
    curage: Math.min(Math.max(mois, 0), 12) / 12,
  };
}

/** Ouvrages encore à traiter (signalé ou transmis), classés du plus prioritaire au moins prioritaire. */
export function classer(
  ouvrages: Ouvrage[],
  signalements: Signalement[],
  poids: Ponderations,
  maintenant = new Date(),
): Classement[] {
  const arrondi = (n: number) => Math.round(n * 10) / 10;
  return ouvrages
    .filter((o) => o.statut_traitement === 'signale' || o.statut_traitement === 'transmis')
    .map((o) => {
      const c = criteres(o, signalements, maintenant);
      const points = Object.fromEntries(ORDRE_CRITERES.map((k) => [k, arrondi(c[k] * poids[k])])) as Record<Critere, number>;
      return { ouvrage: o, criteres: c, points, score: arrondi(ORDRE_CRITERES.reduce((s, k) => s + c[k] * poids[k], 0)), rang: 0 };
    })
    // À score égal, l'identifiant départage : le classement est reproductible (T24).
    .sort((a, b) => b.score - a.score || a.ouvrage.id.localeCompare(b.ouvrage.id))
    .map((l, i) => ({ ...l, rang: i + 1 }));
}

/** Les poids doivent être des nombres de 0 à 100. */
export function ponderationsValides(p: Ponderations): boolean {
  return ORDRE_CRITERES.every((k) => Number.isFinite(p[k]) && p[k] >= 0 && p[k] <= 100);
}

/* ---------------------------------------------------------- démonstration */

export function ouvragesDemo(maintenant: Date): Ouvrage[] {
  const ilYaMois = (m: number) => new Date(maintenant.getTime() - m * 30.44 * 86_400_000).toISOString();
  const maj = new Date(maintenant.getTime() - 2 * 3_600_000).toISOString();
  const o = (
    id: string,
    nom: string,
    zone: string,
    position: Position,
    etat: EtatOuvrage,
    confirmations: number,
    curage: number | null,
    statut: Ouvrage['statut_traitement'] = 'signale',
    type: Ouvrage['type'] = 'caniveau',
  ): Ouvrage => ({
    id,
    type,
    nom,
    position,
    zone_id: zone,
    etat,
    statut_traitement: statut,
    confirmations,
    score_priorite: null,
    date_dernier_curage: curage === null ? null : ilYaMois(curage),
    source: 'Signalement d’habitant',
    maj_le: maj,
  });
  return [
    o('o1', 'Caniveau du marché de Gesco', 'gesco', { latitude: 5.3537, longitude: -4.0761 }, 'bouche', 3, 14),
    o('o2', 'Dalot de la rue des Écoles', 'gesco', { latitude: 5.3492, longitude: -4.0712 }, 'ordures', 1, 5, 'signale', 'dalot'),
    o('o3', 'Caniveau de la gare de Gesco', 'gesco', { latitude: 5.3571, longitude: -4.0688 }, 'casse', 2, 8, 'transmis'),
    o('o4', 'Canal de Niangon Sud', 'niangon', { latitude: 5.3355, longitude: -4.0950 }, 'ordures', 4, null, 'signale', 'canal'),
    o('o5', 'Caniveau du ravin du Banco', 'banco', { latitude: 5.3428, longitude: -4.0384 }, 'bouche', 2, 3),
    o('o6', 'Sortie d’eau d’Agban', 'agban', { latitude: 5.3352, longitude: -4.0322 }, 'bouche', 0, 11, 'signale', 'exutoire'),
    o('o7', 'Caniveau de la Riviera 2', 'riviera', { latitude: 5.3603, longitude: -3.9652 }, 'ordures', 2, 1, 'transmis'),
    o('o8', 'Dalot d’Abobo Baoulé', 'abobo_baoule', { latitude: 5.4302, longitude: -4.0205 }, 'casse', 1, 20, 'signale', 'dalot'),
    o('o9', 'Caniveau de la mairie de Yopougon', 'gesco', { latitude: 5.3460, longitude: -4.0790 }, 'bon', 1, 2, 'cure'),
    o('o10', 'Canal du Banco Nord', 'banco', { latitude: 5.3470, longitude: -4.0400 }, 'bon', 2, 1, 'verifie', 'canal'),
  ];
}

/* ---------------------------------------------------------------- CSV */

/** Texte CSV (séparateur « ; » pour Excel en français, guillemets doublés). */
export function versCsv(lignes: (string | number | null)[][]): string {
  const cellule = (v: string | number | null) => {
    const t = v === null ? '' : String(v);
    return /[;"\n\r]/.test(t) ? `"${t.replace(/"/g, '""')}"` : t;
  };
  return lignes.map((l) => l.map(cellule).join(';')).join('\r\n');
}

/** Fait télécharger un fichier CSV lisible par Excel (UTF-8 avec BOM). */
export function telechargerCsv(nom: string, contenu: string) {
  const blob = new Blob(['﻿' + contenu], { type: 'text/csv;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = nom;
  a.click();
  URL.revokeObjectURL(url);
}

/* ------------------------------------------------------------ libellés et export */

export const TYPE_OUVRAGE: Record<TypeOuvrage, string> = { caniveau: 'Caniveau', dalot: 'Dalot', canal: 'Canal', exutoire: "Sortie d'eau" };
export const ETAT_OUVRAGE: Record<EtatOuvrage, string> = { bouche: 'Bouché', ordures: "Plein d'ordures", casse: 'Cassé', bon: 'Bon état' };
export const STATUT_TRAITEMENT: Record<StatutTraitement, string> = { signale: 'Signalé', transmis: 'Transmis', cure: 'Curé', verifie: 'Vérifié' };

/** Lignes du fichier CSV : tout le classement, avec les poids utilisés (T24 : export complet). */
export function lignesCsv(classement: Classement[], poids: Ponderations, maintenant = new Date()): (string | number | null)[][] {
  return [
    [`Classement des ouvrages à curer — FloodCi — ${maintenant.toISOString()}`],
    ['Pondérations', ...ORDRE_CRITERES.map((k) => `${LIBELLE_CRITERE[k].titre} = ${poids[k]}`)],
    [],
    ['Rang', 'Identifiant', 'Ouvrage', 'Type', 'Quartier', 'État', 'Statut', 'Confirmations', 'Dernier curage',
      ...ORDRE_CRITERES.map((k) => `${LIBELLE_CRITERE[k].titre} (points)`), 'Score', 'Latitude', 'Longitude'],
    ...classement.map((l) => [
      l.rang,
      l.ouvrage.id,
      l.ouvrage.nom,
      TYPE_OUVRAGE[l.ouvrage.type],
      nomZone(l.ouvrage.zone_id),
      ETAT_OUVRAGE[l.ouvrage.etat],
      STATUT_TRAITEMENT[l.ouvrage.statut_traitement],
      l.ouvrage.confirmations,
      l.ouvrage.date_dernier_curage ? l.ouvrage.date_dernier_curage.slice(0, 10) : 'jamais',
      ...ORDRE_CRITERES.map((k) => l.points[k]),
      l.score,
      l.ouvrage.position.latitude,
      l.ouvrage.position.longitude,
    ]),
  ];
}


/** Sites d'abri de la démo : les mêmes que dans l'app, désignés par les mairies (RM08). */
export function abrisDemo(maintenant: Date): import('../contrat').Abri[] {
  const maj = new Date(maintenant.getTime() - 40 * 60_000).toISOString();
  return [
    { id: 'a1', nom: 'École primaire de Gesco', position: { latitude: 5.3555, longitude: -4.0725 }, zone_id: 'gesco',
      designe_par: 'Mairie de Yopougon', ouvert: false, capacite: 120, occupation: 0, besoins: [], gestionnaire: 'gestionnaire-a1', maj_le: maj },
    { id: 'a2', nom: 'Centre social de Yopougon', position: { latitude: 5.344, longitude: -4.0805 }, zone_id: 'niangon',
      designe_par: 'Mairie de Yopougon', ouvert: false, capacite: 60, occupation: 0, besoins: [], gestionnaire: 'gestionnaire-a2', maj_le: maj },
    { id: 'a3', nom: 'Gymnase du Banco', position: { latitude: 5.3405, longitude: -4.036 }, zone_id: 'banco',
      designe_par: "Mairie d'Attécoubé", ouvert: false, capacite: 200, occupation: 0, besoins: [], gestionnaire: null, maj_le: maj },
  ];
}
