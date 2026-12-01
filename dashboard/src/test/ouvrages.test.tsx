import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it } from 'vitest';
import App from '../App';
import type { Compte } from '../auth/comptes';
import { etatDemo, reducteur } from '../donnees/etat';
import { classer, criteres, lignesCsv, ouvragesDemo, PONDERATIONS_PROPOSEES, versCsv } from '../donnees/ouvrages';
import { seConnecter } from './aide';

const maintenant = new Date('2026-11-17T10:00:00Z');
const admin: Compte = { pseudo: 'admin', nom: 'Admin test', role: 'administrateur' };
const moderateur: Compte = { pseudo: 'moderateur', nom: 'Modérateur test', role: 'moderateur' };

describe('Score de priorisation (TR01, D14)', () => {
  const e = etatDemo(maintenant);

  it('seuls les ouvrages signalés ou transmis sont classés', () => {
    const ids = classer(e.ouvrages, e.signalements, PONDERATIONS_PROPOSEES, maintenant).map((l) => l.ouvrage.id);
    expect(ids).not.toContain('o9'); // curé
    expect(ids).not.toContain('o10'); // vérifié
    expect(ids).toHaveLength(8);
  });

  it('le classement est reproductible et le score est la somme des points', () => {
    const a = classer(e.ouvrages, e.signalements, PONDERATIONS_PROPOSEES, maintenant);
    const b = classer([...e.ouvrages].reverse(), e.signalements, PONDERATIONS_PROPOSEES, maintenant);
    expect(a.map((l) => l.ouvrage.id)).toEqual(b.map((l) => l.ouvrage.id));
    for (const l of a) {
      const somme = Object.values(l.points).reduce((s, v) => s + v, 0);
      expect(Math.abs(l.score - somme)).toBeLessThan(0.3);
    }
    // Caniveau bouché, confirmé, dans le bas-fond, jamais curé depuis 14 mois : en tête.
    expect(a[0].ouvrage.id).toBe('o1');
  });

  it('chaque critère va de 0 à 1', () => {
    const o = ouvragesDemo(maintenant)[0];
    const c = criteres(o, e.signalements, maintenant);
    expect(c.obstruction).toBe(1);
    expect(c.exposition).toBe(1);
    expect(c.curage).toBe(1);
    for (const v of Object.values(c)) expect(v).toBeGreaterThanOrEqual(0);
  });

  it('changer un poids change le classement', () => {
    const curage = { obstruction: 0, exposition: 0, reperes: 0, curage: 100 };
    const l = classer(e.ouvrages, e.signalements, curage, maintenant);
    // Le plus récemment curé (il y a 1 mois) passe en dernier ; à égalité, l'identifiant départage.
    expect(l.at(-1)!.ouvrage.id).toBe('o7');
    expect(l.slice(0, 3).map((x) => x.ouvrage.id)).toEqual(['o1', 'o4', 'o8']);
  });
});

describe('Pondérations (T24)', () => {
  it('un administrateur les modifie, et c’est journalisé', () => {
    const p = { obstruction: 10, exposition: 10, reperes: 10, curage: 70 };
    const apres = reducteur(etatDemo(), { type: 'ponderer', ponderations: p, auteur: admin });
    expect(apres.ponderations).toEqual(p);
    expect(apres.journal[0].action).toBe('Pondérations modifiées');
  });

  it('un modérateur ne peut pas, ni un poids hors de 0 à 100', () => {
    const avant = etatDemo();
    expect(reducteur(avant, { type: 'ponderer', ponderations: { ...PONDERATIONS_PROPOSEES, curage: 5 }, auteur: moderateur })).toBe(avant);
    expect(reducteur(avant, { type: 'ponderer', ponderations: { ...PONDERATIONS_PROPOSEES, curage: 150 }, auteur: admin })).toBe(avant);
  });
});

describe('Export CSV', () => {
  it('échappe les « ; », les guillemets et les retours à la ligne', () => {
    expect(versCsv([['a;b', 'dit "oui"', 'ligne\n2', 3, null]])).toBe('"a;b";"dit ""oui""";"ligne\n2";3;');
  });

  it('contient les poids et une ligne par ouvrage classé', () => {
    const e = etatDemo(maintenant);
    const classement = classer(e.ouvrages, e.signalements, e.ponderations, maintenant);
    const lignes = lignesCsv(classement, e.ponderations, maintenant);
    expect(lignes[1].join(' ')).toContain('Obstruction = 40');
    expect(lignes).toHaveLength(4 + classement.length);
    expect(lignes[4][1]).toBe('o1');
  });
});

describe('Écran Ouvrages à curer', () => {
  beforeEach(() => {
    window.location.hash = '';
    sessionStorage.clear();
  });

  it('l’administrateur change un poids : le classement suit', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    await u.click(await screen.findByRole('link', { name: /Ouvrages à curer/ }));
    const tableau = await screen.findByRole('table');
    expect(within(within(tableau).getAllByRole('row')[1]).getByText('Caniveau du marché de Gesco')).toBeInTheDocument();

    for (const [champ, valeur] of [['Obstruction', '0'], ['Exposition en aval', '0'], ['Marques de crue proches', '0'], ['Dernier curage', '100']]) {
      const input = screen.getByLabelText(champ, { exact: false });
      await u.clear(input);
      await u.type(input, valeur);
    }
    await u.click(screen.getByRole('button', { name: 'Appliquer' }));
    expect(screen.getByRole('status')).toHaveTextContent('le classement est recalculé');
    const lignes = within(screen.getByRole('table')).getAllByRole('row');
    expect(within(lignes.at(-1)!).getByText('Caniveau de la Riviera 2')).toBeInTheDocument();
    expect(within(lignes[2]).getByText('Canal de Niangon Sud')).toBeInTheDocument();
  }, 30000);

  it('le modérateur voit les poids mais ne peut pas les changer', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u, 'moderateur');
    await u.click(await screen.findByRole('link', { name: /Ouvrages à curer/ }));
    expect(await screen.findByText(/Seul un administrateur peut les modifier/)).toBeInTheDocument();
    expect(screen.getByLabelText('Obstruction', { exact: false })).toBeDisabled();
    expect(screen.queryByRole('button', { name: 'Appliquer' })).not.toBeInTheDocument();
  }, 20000);
});
