import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it } from 'vitest';
import App from '../App';
import type { Compte } from '../auth/comptes';
import type { Consigne } from '../contrat';
import { erreursContenu } from '../donnees/contenus';
import { etatDemo, reducteur } from '../donnees/etat';
import { seConnecter } from './aide';

const admin: Compte = { pseudo: 'admin', nom: 'Admin test', role: 'administrateur' };
const moderateur: Compte = { pseudo: 'moderateur', nom: 'Modérateur test', role: 'moderateur' };

const fiche: Consigne = {
  id: 'c9', phase: 'pendant', titre: 'Monter en hauteur', texte: 'Rejoindre un étage ou un lieu élevé.',
  source: 'ONPC, guide 2025', version: '2026-11-17T09:00:00Z', audio: null,
};

describe('Contenus modifiables (TR07)', () => {
  it('un administrateur ajoute une consigne, c’est journalisé', () => {
    const e = reducteur(etatDemo(), { type: 'enregistrerContenu', collection: 'consignes', element: fiche, auteur: admin });
    expect(e.consignes.at(-1)).toEqual(fiche);
    expect(e.journal[0]).toMatchObject({ action: 'Consignes : ajouté', detail: 'Monter en hauteur' });
  });

  it('un modérateur ne modifie rien', () => {
    const avant = etatDemo();
    expect(reducteur(avant, { type: 'enregistrerContenu', collection: 'consignes', element: fiche, auteur: moderateur })).toBe(avant);
    expect(reducteur(avant, { type: 'supprimerContenu', collection: 'numeros_urgence', id: 'n1', auteur: moderateur })).toBe(avant);
  });

  it('une consigne sans source officielle est refusée (PR07, T07)', () => {
    const avant = etatDemo();
    expect(reducteur(avant, { type: 'enregistrerContenu', collection: 'consignes', element: { ...fiche, source: ' ' }, auteur: admin })).toBe(avant);
  });

  it('un abri sans autorité qui l’a désigné est refusé (RM08, T19)', () => {
    const a = etatDemo().abris[0];
    expect(erreursContenu('abris', { ...a, designe_par: '' }, [])).toContain('L’autorité qui a désigné le site est obligatoire.');
  });

  it('un numéro vide ne peut pas être vérifié ; un code de zone est unique', () => {
    expect(erreursContenu('numeros_urgence', { service: 'ONPC', numero: '', source: 'x', verifie_le: '2026-11-17' }, []).length).toBe(1);
    const zones = etatDemo().zones;
    expect(erreursContenu('zones', { ...zones[1], id: 'autre', code: 'gesco' }, zones)).toContain('Ce code de zone existe déjà.');
  });

  it('modifier remplace l’élément sans le dupliquer', () => {
    const e0 = etatDemo();
    const n = e0.numeros_urgence.find((x) => x.id === 'n2')!;
    const e1 = reducteur(e0, { type: 'enregistrerContenu', collection: 'numeros_urgence', element: { ...n, verifie_le: '2026-11-17T09:00:00Z', source: 'SAMU, ministère de la Santé' }, auteur: admin });
    expect(e1.numeros_urgence).toHaveLength(e0.numeros_urgence.length);
    expect(e1.numeros_urgence.find((x) => x.id === 'n2')!.verifie_le).not.toBeNull();
  });
});

describe('Écran Contenus', () => {
  beforeEach(() => {
    window.location.hash = '';
    sessionStorage.clear();
  });

  it('l’administrateur ajoute une consigne ; sans source, un message l’en empêche', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    await u.click(await screen.findByRole('link', { name: /Contenus/ }));
    await u.click(await screen.findByRole('button', { name: /Ajouter/ }));
    const form = screen.getByRole('form', { name: 'Ajouter' });
    await u.selectOptions(within(form).getByLabelText('Phase'), 'pendant');
    await u.type(within(form).getByLabelText('Titre'), 'Monter en hauteur');
    await u.type(within(form).getByLabelText('Texte'), 'Rejoindre un étage.');
    await u.click(within(form).getByRole('button', { name: 'Enregistrer' }));
    expect(within(form).getByRole('alert')).toHaveTextContent('La source officielle est obligatoire.');

    await u.type(within(form).getByLabelText('Source officielle', { exact: false }), 'ONPC');
    await u.click(within(form).getByRole('button', { name: 'Enregistrer' }));
    expect(screen.getByRole('article', { name: 'Pendant · Monter en hauteur' })).toBeInTheDocument();
  }, 30000);

  it('le modérateur lit les contenus sans pouvoir les modifier', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u, 'moderateur');
    await u.click(await screen.findByRole('link', { name: /Contenus/ }));
    expect(await screen.findByText(/Seul un administrateur peut modifier/)).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /Ajouter/ })).not.toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /Modifier :/ })).not.toBeInTheDocument();
  }, 20000);
});
