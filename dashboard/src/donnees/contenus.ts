import type { Abri, Consigne, NumeroUrgence, ZoneContenu } from '../contrat';
import { VALEURS, ZONES } from '../contrat';
import { abrisDemo } from './ouvrages';
import { QUARTIERS } from './quartiers';

/**
 * Contenus modifiables sans nouvelle version de l'app (TR07, contrat §2.5 et §2.6) :
 * zones, consignes, numéros d'urgence et sites d'abri. Seul l'administrateur
 * les modifie ; chaque modification est journalisée (RM07).
 */

export type CollectionContenu = 'zones' | 'consignes' | 'numeros_urgence' | 'abris';

export interface Contenus {
  zones: ZoneContenu[];
  consignes: Consigne[];
  numeros_urgence: NumeroUrgence[];
  abris: Abri[];
}

export type ElementContenu = ZoneContenu | Consigne | NumeroUrgence | Abri;

export const LIBELLE_COLLECTION: Record<CollectionContenu, string> = {
  zones: 'Zones',
  consignes: 'Consignes',
  numeros_urgence: "Numéros d'urgence",
  abris: "Sites d'abri",
};

const vide = (v: unknown) => typeof v !== 'string' || v.trim() === '';
const nombre = (v: unknown) => typeof v === 'number' && Number.isFinite(v);

/** Erreurs de saisie ; une liste vide veut dire que l'élément peut être enregistré. */
export function erreursContenu(collection: CollectionContenu, e: Record<string, unknown>, existants: { id: string }[]): string[] {
  const erreurs: string[] = [];
  switch (collection) {
    case 'zones':
      if (vide(e.code) || !/^[a-z][a-z0-9_]*$/.test(String(e.code))) erreurs.push('Code : lettres minuscules, chiffres et « _ » (ex. abobo_baoule).');
      else if (existants.some((x) => x.id === e.code && x.id !== e.id)) erreurs.push('Ce code de zone existe déjà.');
      if (vide(e.nom)) erreurs.push('Le nom est obligatoire.');
      if (vide(e.commune)) erreurs.push('La commune est obligatoire.');
      if (!nombre(e.seuil_pluie_24h_mm) || (e.seuil_pluie_24h_mm as number) <= 0) erreurs.push('Le seuil de pluie doit être un nombre positif (mm en 24 h).');
      break;
    case 'consignes':
      if (!VALEURS.phase_consigne.includes(e.phase as never)) erreurs.push('Phase : avant, pendant ou après.');
      if (vide(e.titre)) erreurs.push('Le titre est obligatoire.');
      if (vide(e.texte)) erreurs.push('Le texte est obligatoire.');
      // PR07, T07 : chaque fiche cite une source officielle.
      if (vide(e.source)) erreurs.push('La source officielle est obligatoire.');
      break;
    case 'numeros_urgence':
      if (vide(e.service)) erreurs.push('Le service est obligatoire.');
      if (!vide(e.numero) && !/^[0-9 +]{2,20}$/.test(String(e.numero))) erreurs.push('Numéro : chiffres seulement.');
      if (vide(e.source)) erreurs.push('La source est obligatoire.');
      if (e.verifie_le && vide(e.numero)) erreurs.push('Un numéro vide ne peut pas être marqué vérifié.');
      break;
    case 'abris':
      if (vide(e.nom)) erreurs.push('Le nom est obligatoire.');
      // RM08, T19 : aucun lieu non désigné par une autorité n'est présenté comme abri.
      if (vide(e.designe_par)) erreurs.push('L’autorité qui a désigné le site est obligatoire.');
      if (!nombre(e.capacite) || (e.capacite as number) < 1 || !Number.isInteger(e.capacite)) erreurs.push('La capacité doit être un entier positif.');
      if (nombre(e.occupation) && nombre(e.capacite) && (e.occupation as number) > (e.capacite as number)) erreurs.push('La capacité ne peut pas être inférieure à l’occupation actuelle.');
      if (!nombre((e.position as { latitude?: number })?.latitude) || !nombre((e.position as { longitude?: number })?.longitude)) erreurs.push('La position (latitude, longitude) est obligatoire.');
      if (vide(e.zone_id)) erreurs.push('La zone est obligatoire.');
      break;
  }
  return erreurs;
}

/* ---------------------------------------------------------- démonstration */

const SEUILS: Record<string, number> = { gesco: 60, niangon: 70, banco: 50, agban: 50, riviera: 80, abobo_baoule: 60 };
const CENTRES: Record<string, [number, number]> = {
  gesco: [5.352, -4.074], niangon: [5.335, -4.095], banco: [5.342, -4.038],
  agban: [5.335, -4.032], riviera: [5.36, -3.965], abobo_baoule: [5.43, -4.02],
};

export function contenusDemo(maintenant: Date): Contenus {
  const version = new Date('2026-11-10T09:00:00Z').toISOString();
  const consigne = (id: string, phase: Consigne['phase'], titre: string, texte: string): Consigne => ({
    id, phase, titre, texte, source: 'Texte provisoire : source officielle à fournir par Mira', version, audio: null,
  });
  return {
    zones: Object.entries(ZONES).map(([code, libelle]) => {
      const [nom, commune] = libelle.replace(')', '').split(' (');
      return {
        id: code, code, nom, commune,
        centre: { latitude: CENTRES[code][0], longitude: CENTRES[code][1] },
        seuil_pluie_24h_mm: SEUILS[code] ?? 60,
        pilote: ['gesco', 'banco', 'riviera'].includes(code),
      };
    }),
    consignes: [
      consigne('c1', 'avant', 'Préparer un sac d’urgence', 'Papiers dans un sachet étanche, lampe, eau, médicaments, chargeur.'),
      consigne('c2', 'avant', 'Garder les caniveaux libres', 'Ne pas y jeter d’ordures ; signaler un ouvrage bouché dans « Je signale ».'),
      consigne('c3', 'pendant', 'Ne pas traverser l’eau', 'Quelques centimètres d’eau qui coule suffisent à emporter une personne.'),
      consigne('c4', 'pendant', 'Couper le courant', 'Si l’eau entre dans le logement et que c’est sans danger.'),
      consigne('c5', 'apres', 'Attendre l’autorisation', 'Ne revenir chez soi que lorsque les autorités l’indiquent.'),
      consigne('c6', 'apres', 'Eau potable', 'Ne pas boire l’eau du robinet avant confirmation.'),
    ],
    numeros_urgence: [
      { id: 'n1', service: 'Sapeurs-pompiers (GSPM)', numero: '180', source: 'GSPM', verifie_le: new Date('2026-11-10T09:00:00Z').toISOString() },
      { id: 'n2', service: 'SAMU (urgences médicales)', numero: '185', source: 'À vérifier', verifie_le: null },
      { id: 'n3', service: 'Police secours', numero: '170', source: 'À vérifier', verifie_le: null },
      { id: 'n4', service: 'Protection civile (ONPC)', numero: '', source: 'À compléter', verifie_le: null },
    ],
    abris: abrisDemo(maintenant),
  };
}

/**
 * Zones à charger dans la base au départ : tous les quartiers d'Abidjan
 * (OpenStreetMap). Les six de la démonstration sont marqués « pilote » et
 * gardent leur position et leur seuil de pluie.
 */
export function zonesDepart(): ZoneContenu[] {
  return QUARTIERS.map((q) => ({
    id: q.code,
    code: q.code,
    nom: q.nom,
    commune: q.commune,
    centre: CENTRES[q.code] ? { latitude: CENTRES[q.code][0], longitude: CENTRES[q.code][1] } : { latitude: q.lat, longitude: q.lon },
    seuil_pluie_24h_mm: SEUILS[q.code] ?? 60,
    pilote: ['gesco', 'banco', 'riviera'].includes(q.code),
  }));
}
