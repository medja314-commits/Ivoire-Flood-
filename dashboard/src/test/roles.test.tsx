import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it } from 'vitest';
import App from '../App';
import type { Compte } from '../auth/comptes';
import { etatDemo, reducteur } from '../donnees/etat';

const moderateur: Compte = { pseudo: 'moderateur', nom: 'Modérateur test', role: 'moderateur' };
const agentYop: Compte = { pseudo: 'agent-yop', nom: 'Agent Yopougon', role: 'agent_collectivite', zones: ['gesco', 'niangon'] };
const agentAtt: Compte = { pseudo: 'agent-att', nom: 'Agent Attécoubé', role: 'agent_collectivite', zones: ['banco', 'agban'] };
const gestA1: Compte = { pseudo: 'gest-a1', nom: 'Gestionnaire école', role: 'gestionnaire_site', site_id: 'a1' };

const ouvrage = (e: ReturnType<typeof etatDemo>, id: string) => e.ouvrages.find((o) => o.id === id)!;

describe('Cycle de traitement d’un ouvrage (PR03, RM06)', () => {
  it('signalé → transmis → curé → vérifié, chaque étape journalisée et visible dans l’historique', () => {
    let e = reducteur(etatDemo(), { type: 'traiterOuvrage', id: 'o1', statut: 'transmis', auteur: moderateur });
    e = reducteur(e, { type: 'traiterOuvrage', id: 'o1', statut: 'cure', photo: 'blob:apres', auteur: agentYop });
    expect(ouvrage(e, 'o1')).toMatchObject({ statut_traitement: 'cure', etat: 'bon' });
    expect(ouvrage(e, 'o1').date_dernier_curage).not.toBeNull();
    e = reducteur(e, { type: 'traiterOuvrage', id: 'o1', statut: 'verifie', auteur: moderateur });
    expect(ouvrage(e, 'o1').statut_traitement).toBe('verifie');
    expect(e.historiqueOuvrages.o1.map((h) => h.texte)).toEqual(['Transmis à la mairie', 'Curé par la commune', 'Curage vérifié']);
    expect(e.historiqueOuvrages.o1[1].photo).toBe('blob:apres');
    expect(e.journal.slice(0, 3).map((j) => j.action)).toEqual(['Ouvrage : vérifié', 'Ouvrage : curé', 'Ouvrage : transmis']);
  });

  it('pas de saut d’étape', () => {
    const avant = etatDemo();
    expect(reducteur(avant, { type: 'traiterOuvrage', id: 'o1', statut: 'cure', auteur: agentYop })).toBe(avant);
  });
});

describe('Périmètres (TR06, T27)', () => {
  it('un agent ne fait curer que les ouvrages de sa commune', () => {
    const avant = etatDemo(); // o3 (Gesco) et o7 (Riviera) sont transmis
    expect(reducteur(avant, { type: 'traiterOuvrage', id: 'o3', statut: 'cure', auteur: agentAtt })).toBe(avant);
    expect(ouvrage(reducteur(avant, { type: 'traiterOuvrage', id: 'o3', statut: 'cure', auteur: agentYop }), 'o3').statut_traitement).toBe('cure');
  });

  it('un agent ne transmet pas et ne vérifie pas', () => {
    const avant = etatDemo();
    expect(reducteur(avant, { type: 'traiterOuvrage', id: 'o1', statut: 'transmis', auteur: agentYop })).toBe(avant);
    expect(reducteur(avant, { type: 'traiterOuvrage', id: 'o9', statut: 'verifie', auteur: agentYop })).toBe(avant);
  });

  it('un gestionnaire ne modifie que son site, avec une occupation possible', () => {
    const avant = etatDemo();
    const apres = reducteur(avant, { type: 'majAbri', id: 'a1', ouvert: true, occupation: 45, besoins: [' Nattes', '', 'Eau '], auteur: gestA1 });
    expect(apres.abris.find((a) => a.id === 'a1')).toMatchObject({ ouvert: true, occupation: 45, besoins: ['Nattes', 'Eau'] });
    expect(reducteur(avant, { type: 'majAbri', id: 'a2', ouvert: true, occupation: 1, besoins: [], auteur: gestA1 })).toBe(avant);
    expect(reducteur(avant, { type: 'majAbri', id: 'a1', ouvert: true, occupation: 500, besoins: [], auteur: gestA1 })).toBe(avant);
    expect(reducteur(avant, { type: 'majAbri', id: 'a1', ouvert: true, occupation: 1, besoins: [], auteur: moderateur })).toBe(avant);
  });

  it('tout abri affiché est désigné par une autorité (T19)', () => {
    expect(etatDemo().abris.every((a) => a.designe_par.trim() !== '')).toBe(true);
  });
});

describe('Écrans par rôle', () => {
  beforeEach(() => {
    window.location.hash = '';
    sessionStorage.clear();
  });

  it('l’agent ne voit que les ouvrages de sa commune et marque un ouvrage curé', async () => {
    const u = userEvent.setup();
    render(<App />);
    await u.click(await screen.findByRole('button', { name: 'Agent (Yopougon)' }));
    expect(await screen.findByRole('heading', { name: 'Ouvrages de ma commune' })).toBeInTheDocument();
    expect(screen.queryByRole('link', { name: /Signalements/ })).not.toBeInTheDocument();
    expect(screen.queryByText('Caniveau de la Riviera 2')).not.toBeInTheDocument();
    expect(screen.getByLabelText('Obstruction', { exact: false })).toBeDisabled();

    const ligne = screen.getByRole('row', { name: /Caniveau de la gare de Gesco/ });
    await u.click(within(ligne).getByRole('button', { name: /Marquer curé/ }));
    expect(screen.queryByRole('row', { name: /Caniveau de la gare de Gesco/ })).not.toBeInTheDocument();
    expect(screen.getByRole('heading', { name: 'Curés, en attente de vérification' })).toBeInTheDocument();
  }, 30000);

  it('le gestionnaire ouvre son site et indique l’occupation', async () => {
    const u = userEvent.setup();
    render(<App />);
    await u.click(await screen.findByRole('button', { name: "Gestionnaire d'abri" }));
    expect(await screen.findByRole('heading', { name: "Mon site d'abri" })).toBeInTheDocument();
    expect(screen.getAllByRole('article')).toHaveLength(1);
    await u.selectOptions(screen.getByLabelText('Site ouvert'), 'oui');
    await u.clear(screen.getByLabelText('Personnes accueillies', { exact: false }));
    await u.type(screen.getByLabelText('Personnes accueillies', { exact: false }), '45');
    await u.click(screen.getByRole('button', { name: 'Enregistrer' }));
    expect(screen.getByRole('status')).toHaveTextContent('Enregistré');
    expect(screen.getByText(/Ouvert · 45\/120/)).toBeInTheDocument();
  }, 30000);
});
