import type { Alerte, Capteur, Mesure, NiveauAlerte, Position } from '../contrat';
import { nomZone } from '../contrat';

/**
 * Règles des capteurs de niveau d'eau (contrat §2.10 à §2.12, RM13 à RM16),
 * en fonctions pures. Côté serveur, les fonctions `recevoirMesure` et
 * `surveillerCapteurs` appliqueront les mêmes règles.
 */

/** Sans message depuis ce délai, un capteur est « muet » (RM14, à confirmer avec Nohon). */
export const DELAI_MUET_MIN = 30;

/** Seuil franchi par une hauteur d'eau, ou null si tout va bien. */
export function niveauMesure(c: Pick<Capteur, 'seuil_alerte_cm' | 'seuil_critique_cm'>, valeurCm: number): NiveauAlerte | null {
  if (valeurCm >= c.seuil_critique_cm) return 'critique';
  if (valeurCm >= c.seuil_alerte_cm) return 'alerte';
  return null;
}

/** Statut réel : un capteur « actif » qui ne parle plus depuis le délai est muet. */
export function statutCapteur(c: Capteur, maintenant = new Date()): Capteur['statut'] {
  if (c.statut === 'hors_service') return 'hors_service';
  if (!c.dernier_message_le) return 'muet';
  const silenceMin = (maintenant.getTime() - new Date(c.dernier_message_le).getTime()) / 60_000;
  return silenceMin > DELAI_MUET_MIN ? 'muet' : 'actif';
}

/** Dernière mesure utilisable : les mesures aberrantes sont exclues (RM15). */
export function derniereMesure(mesures: Mesure[] | undefined): Mesure | null {
  const valides = (mesures ?? []).filter((m) => m.qualite === 'valide');
  return valides.length ? valides.reduce((a, b) => (a.horodatage > b.horodatage ? a : b)) : null;
}

/**
 * Message proposé à l'administrateur. Intitulé « Information » : une mesure
 * de capteur n'est jamais une vigilance officielle (RM02, RM13).
 */
export function messageParDefaut(a: Alerte): string {
  const quartier = nomZone(a.zone_id);
  return a.niveau === 'critique'
    ? `Information FloodCi : un caniveau déborde à ${quartier}. Évitez le secteur et éloignez-vous des caniveaux.`
    : `Information FloodCi : l'eau monte dans un caniveau à ${quartier}. Restez attentifs.`;
}

/* ---------------------------------------------------------- démonstration */

interface Pose {
  id: string;
  zone: string;
  position: Position;
  ouvrage: string | null;
  alerte: number;
  critique: number;
  /** Profil de la hauteur d'eau sur 24 h, en cm. */
  courbe: (heuresAvant: number) => number;
  batterie: number;
  /** Minutes depuis le dernier message. */
  silence: number;
  horsService?: boolean;
}

const POSES: Pose[] = [
  { id: 'cap-gesco-01', zone: 'gesco', position: { latitude: 5.3537, longitude: -4.0761 }, ouvrage: 'o1', alerte: 30, critique: 45,
    courbe: (h) => (h < 3 ? 48 - h * 6 : h < 8 ? 22 + (8 - h) * 2 : 8), batterie: 82, silence: 4 },
  { id: 'cap-gesco-02', zone: 'gesco', position: { latitude: 5.3512, longitude: -4.0722 }, ouvrage: null, alerte: 30, critique: 45,
    courbe: (h) => (h < 4 ? 34 - h * 3 : 12), batterie: 64, silence: 6 },
  { id: 'cap-banco-01', zone: 'banco', position: { latitude: 5.3425, longitude: -4.0381 }, ouvrage: null, alerte: 25, critique: 40,
    courbe: () => 9, batterie: 18, silence: 95 },
  { id: 'cap-riviera-01', zone: 'riviera', position: { latitude: 5.3602, longitude: -3.9655 }, ouvrage: null, alerte: 35, critique: 50,
    courbe: (h) => 6 + (h % 5), batterie: 91, silence: 3 },
  { id: 'cap-niangon-01', zone: 'niangon', position: { latitude: 5.3351, longitude: -4.0953 }, ouvrage: null, alerte: 30, critique: 45,
    courbe: () => 0, batterie: 0, silence: 60 * 26, horsService: true },
];

/** Capteurs simulés (RM16 : marqués « simulé » partout), leurs mesures et alertes. */
export function capteursDemo(maintenant: Date): { capteurs: Capteur[]; mesures: Record<string, Mesure[]>; alertes: Alerte[] } {
  const ilYa = (min: number) => new Date(maintenant.getTime() - min * 60_000).toISOString();
  const capteurs: Capteur[] = [];
  const mesures: Record<string, Mesure[]> = {};
  for (const p of POSES) {
    capteurs.push({
      id: p.id,
      type: 'niveau_eau',
      position: p.position,
      zone_id: p.zone,
      ouvrage_id: p.ouvrage,
      hauteur_reference_cm: 80,
      seuil_alerte_cm: p.alerte,
      seuil_critique_cm: p.critique,
      statut: p.horsService ? 'hors_service' : 'actif',
      dernier_message_le: ilYa(p.silence),
      batterie_pct: p.batterie,
      simule: true,
      cle_empreinte: `sha256:demo-${p.id}`,
    });
    // Une mesure toutes les 15 min sur 24 h, jusqu'au dernier message.
    const liste: Mesure[] = [];
    for (let min = p.silence; min <= 24 * 60; min += 15) {
      liste.push({
        capteur_id: p.id,
        horodatage: ilYa(min),
        type: 'niveau_eau',
        valeur: Math.round(p.courbe(min / 60)),
        unite: 'cm',
        batterie_pct: p.batterie,
        qualite: 'valide',
      });
    }
    mesures[p.id] = liste;
  }
  // Un saut isolé, écarté par le serveur (RM15) : il ne compte pas.
  mesures['cap-riviera-01'].unshift({
    capteur_id: 'cap-riviera-01', horodatage: ilYa(1), type: 'niveau_eau', valeur: 312, unite: 'cm', batterie_pct: 91, qualite: 'aberrante',
  });

  const alertes: Alerte[] = [
    { id: 'al-1', origine: 'capteur', niveau: 'critique', capteur_id: 'cap-gesco-01', zone_id: 'gesco', valeur: 48, seuil: 45, statut: 'a_valider', cree_le: ilYa(4), traite_le: null, traite_par: null, message: null },
    { id: 'al-2', origine: 'capteur', niveau: 'alerte', capteur_id: 'cap-gesco-02', zone_id: 'gesco', valeur: 34, seuil: 30, statut: 'a_valider', cree_le: ilYa(9), traite_le: null, traite_par: null, message: null },
    { id: 'al-3', origine: 'seuil_pluie', niveau: 'alerte', capteur_id: null, zone_id: 'banco', valeur: 62, seuil: 50, statut: 'ecartee', cree_le: ilYa(600), traite_le: ilYa(580), traite_par: 'admin', message: null },
  ];
  return { capteurs, mesures, alertes };
}
