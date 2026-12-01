import type { NiveauVigilance } from '../contrat';

/** Ce que l'administrateur saisit pour publier une vigilance. */
export interface SaisieVigilance {
  niveau: NiveauVigilance;
  phenomene: string;
  zones: string[];
  debut: Date;
  fin: Date;
  referenceBulletin: string;
}

/**
 * Règles de publication (RM01, RM03, RM04) : référence du bulletin SODEXAM,
 * au moins une commune et une fin après le début. Renvoie les erreurs ;
 * une liste vide veut dire que la publication est possible.
 * Les mêmes règles seront appliquées côté serveur (règles Firestore).
 */
export function erreursPublication(s: SaisieVigilance): string[] {
  const erreurs: string[] = [];
  if (s.referenceBulletin.trim() === '') erreurs.push('La référence du bulletin SODEXAM est obligatoire.');
  if (s.zones.length === 0) erreurs.push('Choisissez au moins une commune.');
  if (s.fin.getTime() <= s.debut.getTime()) erreurs.push('La fin doit être après le début.');
  return erreurs;
}

/** Une vigilance est en cours entre son début (inclus) et sa fin (exclue). */
export function estEnCours(debut: string, fin: string, maintenant = new Date()): boolean {
  const t = maintenant.getTime();
  return t >= new Date(debut).getTime() && t < new Date(fin).getTime();
}

/** « 12/11 à 08h30 », comme dans l'app mobile. */
export function formatDate(iso: string): string {
  const d = new Date(iso);
  const deux = (n: number) => String(n).padStart(2, '0');
  return `${deux(d.getDate())}/${deux(d.getMonth() + 1)} à ${deux(d.getHours())}h${deux(d.getMinutes())}`;
}
