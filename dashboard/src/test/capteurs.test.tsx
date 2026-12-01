import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it } from 'vitest';
import App from '../App';
import type { Compte } from '../auth/comptes';
import type { Capteur } from '../contrat';
import { derniereMesure, messageParDefaut, niveauMesure, statutCapteur } from '../donnees/capteurs';
import { etatDemo, reducteur } from '../donnees/etat';
import { seConnecter } from './aide';

const admin: Compte = { pseudo: 'admin', nom: 'Admin test', role: 'administrateur' };
const moderateur: Compte = { pseudo: 'moderateur', nom: 'Modérateur test', role: 'moderateur' };

describe('Règles des capteurs (RM13 à RM16)', () => {
  const maintenant = new Date('2026-11-13T15:00:00Z');
  const capteur = (minutes: number, statut: Capteur['statut'] = 'actif'): Capteur => ({
    ...etatDemo(maintenant).capteurs[0],
    statut,
    dernier_message_le: new Date(maintenant.getTime() - minutes * 60_000).toISOString(),
  });

  it('seuils : normal, alerte, critique', () => {
    const c = { seuil_alerte_cm: 30, seuil_critique_cm: 45 };
    expect(niveauMesure(c, 29)).toBeNull();
    expect(niveauMesure(c, 30)).toBe('alerte');
    expect(niveauMesure(c, 45)).toBe('critique');
  });

  it('un capteur silencieux plus de 30 min est muet ; hors service le reste', () => {
    expect(statutCapteur(capteur(10), maintenant)).toBe('actif');
    expect(statutCapteur(capteur(31), maintenant)).toBe('muet');
    expect(statutCapteur(capteur(1, 'hors_service'), maintenant)).toBe('hors_service');
  });

  it('une mesure aberrante est ignorée', () => {
    const e = etatDemo(maintenant);
    expect(e.mesures['cap-riviera-01'][0].valeur).toBe(312);
    expect(derniereMesure(e.mesures['cap-riviera-01'])!.valeur).toBeLessThan(20);
  });

  it('le message proposé est une « Information », jamais une alerte officielle (RM02)', () => {
    const a = etatDemo(maintenant).alertes[0];
    expect(messageParDefaut(a)).toMatch(/^Information FloodCi/);
    expect(messageParDefaut(a)).not.toMatch(/vigilance|officiel/i);
  });

  it('tous les capteurs de démonstration sont marqués simulés (RM16)', () => {
    expect(etatDemo(maintenant).capteurs.every((c) => c.simule)).toBe(true);
  });
});

describe('Décision sur une alerte', () => {
  it('l’administrateur publie avec un message, une seule fois', () => {
    const e = reducteur(etatDemo(), { type: 'publierAlerte', id: 'al-1', message: 'Information : test', auteur: admin });
    expect(e.alertes.find((a) => a.id === 'al-1')).toMatchObject({ statut: 'publiee', message: 'Information : test', traite_par: 'admin' });
    expect(e.journal[0].action).toBe('Information publiée');
    expect(reducteur(e, { type: 'ecarterAlerte', id: 'al-1', auteur: admin })).toBe(e);
  });

  it('un modérateur ne publie pas, et un message vide ne part pas', () => {
    const avant = etatDemo();
    expect(reducteur(avant, { type: 'publierAlerte', id: 'al-1', message: 'x', auteur: moderateur })).toBe(avant);
    expect(reducteur(avant, { type: 'publierAlerte', id: 'al-1', message: '  ', auteur: admin })).toBe(avant);
  });
});

describe('Écran Capteurs', () => {
  beforeEach(() => {
    window.location.hash = '';
    sessionStorage.clear();
  });

  it('publier une alerte critique la retire de la liste à valider', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    await u.click(await screen.findByRole('link', { name: /Capteurs/ }));
    const critique = await screen.findByRole('article', { name: /Alerte Critique/ });
    await u.click(within(critique).getByRole('button', { name: "Publier l'information" }));
    expect(screen.queryByRole('article', { name: /Alerte Critique/ })).not.toBeInTheDocument();
    expect(screen.getByText('Information publiée')).toBeInTheDocument();
    expect(screen.getByRole('cell', { name: /Muet/ })).toBeInTheDocument();
  }, 20000);

  it('le modérateur voit les alertes mais ne décide pas', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u, 'moderateur');
    await u.click(await screen.findByRole('link', { name: /Capteurs/ }));
    const critique = await screen.findByRole('article', { name: /Alerte Critique/ });
    expect(within(critique).queryByRole('button', { name: "Publier l'information" })).not.toBeInTheDocument();
    expect(within(critique).getByText('Seul un administrateur publie ou écarte une alerte.')).toBeInTheDocument();
  }, 20000);
});
