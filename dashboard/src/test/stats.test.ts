import { describe, expect, it } from 'vitest';
import type { Signalement } from '../contrat';
import { etatDemo } from '../donnees/etat';
import { formatDuree, indicateurs, parJour, parQuartier } from '../donnees/stats';

const maintenant = new Date('2026-11-12T12:00:00');
const sig = (modifs: Partial<Signalement>): Signalement =>
  ({
    id: Math.random().toString(),
    type: 'ouvrage',
    details: { type_ouvrage: 'caniveau', etat: 'bouche' },
    position: { latitude: 5.35, longitude: -4.07 },
    zone_id: 'gesco',
    cree_le: '2026-11-12T09:00:00',
    appareil: 'test',
    photo: null,
    confirmations: 0,
    statut: 'en_attente',
    ...modifs,
  }) as Signalement;

describe('Statistiques du tableau de bord', () => {
  it('parJour : 7 jours, aujourd’hui en dernier, comptés par type', () => {
    const lignes = parJour(
      [sig({}), sig({ type: 'situation' }), sig({ cree_le: '2026-11-10T22:00:00' }), sig({ cree_le: '2026-11-01T10:00:00' })],
      maintenant,
    );
    expect(lignes).toHaveLength(7);
    expect(lignes[6]).toMatchObject({ jour: 'jeu. 12/11', ouvrage: 1, situation: 1, total: 2 });
    expect(lignes[4]).toMatchObject({ ouvrage: 1, total: 1 }); // 10/11
    expect(lignes.reduce((n, l) => n + l.total, 0)).toBe(3); // le 01/11 est hors période
  });

  it('parQuartier : du plus touché au moins touché', () => {
    const q = parQuartier([sig({}), sig({}), sig({ zone_id: 'banco' })]);
    expect(q).toEqual([
      { quartier: 'Gesco (Yopougon)', total: 2 },
      { quartier: 'Banco (Attécoubé)', total: 1 },
    ]);
  });

  it('indicateurs : taux de validation et délai moyen sur les signalements traités', () => {
    const i = indicateurs(
      [
        sig({}),
        sig({ statut: 'valide', traite_le: '2026-11-12T11:00:00' }), // 2 h
        sig({ statut: 'rejete', traite_le: '2026-11-12T13:00:00' }), // 4 h
      ],
      maintenant,
    );
    expect(i).toEqual({ aValider: 1, recus7j: 3, tauxValidation: 50, delaiMoyenH: 3 });
  });

  it('formatDuree', () => {
    expect(formatDuree(0.75)).toBe('45 min');
    expect(formatDuree(3)).toBe('3 h');
    expect(formatDuree(3.34)).toBe('3 h 20');
  });

  it('la démo est identique à chaque ouverture', () => {
    expect(etatDemo(maintenant).signalements).toEqual(etatDemo(maintenant).signalements);
  });
});
