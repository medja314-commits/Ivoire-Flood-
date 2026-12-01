import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it } from 'vitest';
import App from '../App';
import type { Signalement, Vigilance } from '../contrat';
import { episodeEnCours, observationsEpisode, pointsASurveiller, secteurs } from '../donnees/crise';
import { etatDemo } from '../donnees/etat';
import { seConnecter } from './aide';

const maintenant = new Date('2026-11-17T10:00:00Z');
const heure = (h: number) => new Date(maintenant.getTime() + h * 3_600_000).toISOString();

const vigilance: Vigilance = {
  id: 'v1', niveau: 'orange', phenomene: 'Fortes pluies', zones: ['Yopougon'], reference_bulletin: 'SODEXAM-1',
  debut: heure(-2), fin: heure(24), publiee_le: heure(-2), auteur: 'admin', auteur_nom: 'Admin',
};

const situation = (id: string, zone: string, h: number, type: 'eau_maison' | 'eau_rue', conf = 0): Signalement => ({
  id, type: 'situation', details: { type_situation: type, hauteur_classe: 'genou' }, position: { latitude: 5.35, longitude: -4.07 },
  zone_id: zone, cree_le: heure(h), appareil: 'x', photo: null, statut: 'en_attente', confirmations: conf,
});

describe('Épisode et expiration (GE08, RM12, T14)', () => {
  const zones = etatDemo(maintenant).zones;

  it('pas de vigilance, pas d’épisode, aucune observation affichée', () => {
    expect(episodeEnCours([], zones, maintenant)).toBeNull();
    expect(observationsEpisode([situation('a', 'gesco', -1, 'eau_rue')], null)).toEqual([]);
  });

  it('l’épisode couvre les quartiers des communes en vigilance', () => {
    const ep = episodeEnCours([vigilance], zones, maintenant)!;
    expect(ep.zones.sort()).toEqual(['gesco', 'niangon']);
  });

  it('les observations anciennes ou postérieures à la clôture sont exclues', () => {
    const ep = episodeEnCours([vigilance], zones, maintenant)!;
    const obs = observationsEpisode(
      [situation('dans', 'gesco', -1, 'eau_rue'), situation('avance', 'gesco', -13, 'eau_rue'), situation('vieille', 'gesco', -20, 'eau_rue'), situation('apres', 'gesco', 30, 'eau_rue')],
      ep,
    );
    expect(obs.map((s) => s.id)).toEqual(['dans', 'avance']);
  });

  it('les secteurs sont classés par gravité ; une confirmation compte davantage', () => {
    const s = secteurs([situation('1', 'niangon', -1, 'eau_rue'), situation('2', 'gesco', -1, 'eau_maison'), situation('3', 'niangon', -1, 'eau_rue', 2)]);
    expect(s.map((x) => x.zone_id)).toEqual(['gesco', 'niangon']);
    expect(s[0]).toMatchObject({ rang: 1, observations: 1, hauteurMax: 'genou' });
    expect(s[1].observations).toBe(2);
  });
});

describe('Points à surveiller (GE07, T13)', () => {
  it('produits dès la vigilance, jamais hors des zones en vigilance', () => {
    const e = etatDemo(maintenant);
    const ep = episodeEnCours([vigilance], e.zones, maintenant);
    const points = pointsASurveiller(e.ouvrages, e.signalements, e.ponderations, ep, maintenant);
    expect(points.length).toBeGreaterThan(0);
    expect(points.every((p) => ['gesco', 'niangon'].includes(p.ouvrage.zone_id))).toBe(true);
    expect(points.every((p) => p.ouvrage.etat !== 'bon')).toBe(true);
    expect(pointsASurveiller(e.ouvrages, e.signalements, e.ponderations, null, maintenant)).toEqual([]);
  });
});

describe('Écran Situation de crise', () => {
  beforeEach(() => {
    window.location.hash = '';
    sessionStorage.clear();
  });

  it('sans vigilance : aucun épisode ; après publication : secteurs et points à surveiller', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    await u.click(await screen.findByRole('link', { name: /Situation de crise/ }));
    expect(await screen.findByRole('heading', { name: 'Aucun épisode en cours' })).toBeInTheDocument();

    await u.click(screen.getByRole('link', { name: 'Vigilances' }));
    await u.click(screen.getByRole('button', { name: 'Orange' }));
    await u.click(screen.getByRole('button', { name: 'Yopougon' }));
    await u.type(screen.getByLabelText(/Référence du bulletin SODEXAM/), 'SODEXAM-2026-312');
    await u.click(screen.getByRole('button', { name: /Publier la vigilance/ }));

    await u.click(screen.getByRole('link', { name: /Situation de crise/ }));
    const secteursTable = within(screen.getByRole('heading', { name: 'Secteurs prioritaires' }).closest('section')!).getByRole('table');
    expect(within(secteursTable).getByRole('rowheader', { name: 'Gesco (Yopougon)' })).toBeInTheDocument();
    expect(within(secteursTable).queryByRole('rowheader', { name: 'Riviera (Cocody)' })).not.toBeInTheDocument();
    const points = screen.getByRole('heading', { name: 'Points à surveiller' }).closest('section')!;
    expect(within(points).getByText(/Caniveau du marché de Gesco/)).toBeInTheDocument();
    expect(within(points).queryByText(/Riviera/)).not.toBeInTheDocument();
  }, 30000);
});
