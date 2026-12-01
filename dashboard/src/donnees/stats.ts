import { nomZone, type Signalement, type TypeSignalement } from '../contrat';

/** Ordre fixe des types : la couleur suit le type, jamais son rang. */
export const ORDRE_TYPES: TypeSignalement[] = ['ouvrage', 'situation', 'repere', 'assistance'];

const JOURS = ['dim.', 'lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.'];
const debutJour = (d: Date) => new Date(d.getFullYear(), d.getMonth(), d.getDate());

export type LigneJour = { jour: string; total: number } & Record<TypeSignalement, number>;

/** Signalements reçus par jour et par type, sur les `n` derniers jours (aujourd'hui inclus). */
export function parJour(signalements: Signalement[], maintenant = new Date(), n = 7): LigneJour[] {
  const aujourdhui = debutJour(maintenant).getTime();
  const lignes: LigneJour[] = [];
  for (let i = n - 1; i >= 0; i--) {
    const d = new Date(aujourdhui - i * 86_400_000);
    lignes.push({
      jour: `${JOURS[d.getDay()]} ${String(d.getDate()).padStart(2, '0')}/${String(d.getMonth() + 1).padStart(2, '0')}`,
      total: 0,
      ouvrage: 0,
      situation: 0,
      repere: 0,
      assistance: 0,
    });
  }
  for (const s of signalements) {
    const i = n - 1 - Math.round((aujourdhui - debutJour(new Date(s.cree_le)).getTime()) / 86_400_000);
    if (i < 0 || i >= n) continue;
    lignes[i][s.type]++;
    lignes[i].total++;
  }
  return lignes;
}

/** Nombre de signalements par quartier, du plus touché au moins touché. */
export function parQuartier(signalements: Signalement[]): { quartier: string; total: number }[] {
  const compte = new Map<string, number>();
  for (const s of signalements) compte.set(nomZone(s.zone_id), (compte.get(nomZone(s.zone_id)) ?? 0) + 1);
  return [...compte.entries()]
    .map(([quartier, total]) => ({ quartier, total }))
    .sort((a, b) => b.total - a.total || a.quartier.localeCompare(b.quartier));
}

export interface Indicateurs {
  aValider: number;
  recus7j: number;
  /** Part des signalements traités qui ont été validés, en %. */
  tauxValidation: number | null;
  /** Délai moyen entre réception et décision, en heures. */
  delaiMoyenH: number | null;
}

export function indicateurs(signalements: Signalement[], maintenant = new Date()): Indicateurs {
  const depuis = maintenant.getTime() - 7 * 86_400_000;
  const traites = signalements.filter((s) => s.statut !== 'en_attente');
  const avecDelai = traites.filter((s) => s.traite_le);
  const delais = avecDelai.map((s) => (new Date(s.traite_le!).getTime() - new Date(s.cree_le).getTime()) / 3_600_000);
  return {
    aValider: signalements.filter((s) => s.statut === 'en_attente').length,
    recus7j: signalements.filter((s) => new Date(s.cree_le).getTime() >= depuis).length,
    tauxValidation: traites.length ? Math.round((100 * traites.filter((s) => s.statut === 'valide').length) / traites.length) : null,
    delaiMoyenH: delais.length ? delais.reduce((a, b) => a + b, 0) / delais.length : null,
  };
}

/** « 3 h 20 » ou « 45 min ». */
export function formatDuree(heures: number): string {
  const min = Math.round(heures * 60);
  if (min < 60) return `${min} min`;
  const h = Math.floor(min / 60);
  const m = min % 60;
  return m === 0 ? `${h} h` : `${h} h ${String(m).padStart(2, '0')}`;
}
