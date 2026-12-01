import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it } from 'vitest';
import App from '../App';
import type { Compte } from '../auth/comptes';
import { serviceSuggere } from '../contrat';
import { etatDemo, reducteur } from '../donnees/etat';

const moderateur: Compte = { pseudo: 'moderateur', nom: 'Modérateur test', role: 'moderateur' };
const pompiers: Compte = { pseudo: 'gspm', nom: 'Pompiers test', role: 'service_partenaire', service: 'gspm' };
const mairie: Compte = { pseudo: 'mairie', nom: 'Mairie test', role: 'service_partenaire', service: 'mairie' };

const trouver = (e: ReturnType<typeof etatDemo>, id: string) => e.signalements.find((s) => s.id === id)!;

describe('Circuit des demandes (contrat §2.9)', () => {
  it('valider, transmettre, prendre en charge, résoudre', () => {
    let e = reducteur(etatDemo(), { type: 'moderer', id: 's6', statut: 'valide', auteur: moderateur });
    e = reducteur(e, { type: 'transmettre', id: 's6', service: 'gspm', auteur: moderateur });
    expect(trouver(e, 's6')).toMatchObject({ service: 'gspm', suivi: 'transmis', transmis_par: 'moderateur' });
    expect(e.journal[0].action).toBe('Demande transmise');

    e = reducteur(e, { type: 'suivre', id: 's6', suivi: 'pris_en_charge', auteur: pompiers });
    e = reducteur(e, { type: 'suivre', id: 's6', suivi: 'resolu', auteur: pompiers });
    expect(trouver(e, 's6').suivi).toBe('resolu');
  });

  it('on ne transmet pas un signalement qui n’est pas encore validé', () => {
    const avant = etatDemo();
    expect(reducteur(avant, { type: 'transmettre', id: 's6', service: 'gspm', auteur: moderateur })).toBe(avant);
  });

  it('un service ne transmet pas, et ne touche pas aux demandes d’un autre service', () => {
    const avant = reducteur(etatDemo(), { type: 'moderer', id: 's6', statut: 'valide', auteur: moderateur });
    expect(reducteur(avant, { type: 'transmettre', id: 's6', service: 'gspm', auteur: pompiers })).toBe(avant);
    expect(reducteur(avant, { type: 'moderer', id: 's1', statut: 'valide', auteur: pompiers })).toBe(avant);
    // s7 est transmise à la mairie : les pompiers ne peuvent pas la suivre.
    expect(reducteur(avant, { type: 'suivre', id: 's7', suivi: 'pris_en_charge', auteur: pompiers })).toBe(avant);
    expect(trouver(reducteur(avant, { type: 'suivre', id: 's7', suivi: 'pris_en_charge', auteur: mairie }), 's7').suivi).toBe('pris_en_charge');
  });

  it('pas de saut d’étape : « résolu » demande d’abord « pris en charge »', () => {
    const avant = etatDemo();
    expect(reducteur(avant, { type: 'suivre', id: 's8', suivi: 'resolu', auteur: pompiers })).toBe(avant);
  });

  it('service proposé : évacuation et glissement aux pompiers, abri à la mairie', () => {
    expect(serviceSuggere({ type: 'assistance', details: { type_besoin: 'evacuation', nb_personnes: 2, personne_vulnerable: false } })).toBe('gspm');
    expect(serviceSuggere({ type: 'assistance', details: { type_besoin: 'abri', nb_personnes: 2, personne_vulnerable: false } })).toBe('mairie');
    expect(serviceSuggere({ type: 'situation', details: { type_situation: 'glissement' } })).toBe('gspm');
  });
});

describe('Écrans du circuit', () => {
  beforeEach(() => {
    window.location.hash = '';
    sessionStorage.clear();
  });

  it('le modérateur valide une demande d’aide puis la transmet aux pompiers', async () => {
    const u = userEvent.setup();
    render(<App />);
    await u.click(await screen.findByRole('button', { name: 'Modérateur' }));
    await u.click(await screen.findByRole('link', { name: /Signalements/ }));

    // Les demandes d'aide sont en tête de la liste à valider.
    const demande = await screen.findByRole('article', { name: /Aider à partir · 5 personnes/ });
    await u.click(within(demande).getByRole('button', { name: /Valider/ }));

    await u.click(screen.getByRole('button', { name: /À transmettre/ }));
    const aTransmettre = screen.getByRole('article', { name: /Aider à partir · 5 personnes/ });
    expect(within(aTransmettre).getByLabelText('Service qui prend en charge')).toHaveValue('gspm');
    await u.click(within(aTransmettre).getByRole('button', { name: /Transmettre/ }));

    await u.click(screen.getByRole('button', { name: /^Transmis/ }));
    const transmise = screen.getByRole('article', { name: /Aider à partir · 5 personnes/ });
    expect(within(transmise).getByText(/Transmis à Sapeurs-pompiers \(GSPM\)/)).toBeInTheDocument();
  }, 20000);

  it('le service ne voit que ses demandes et les prend en charge', async () => {
    const u = userEvent.setup();
    render(<App />);
    await u.click(await screen.findByRole('button', { name: 'Service (pompiers)' }));
    expect(await screen.findByRole('heading', { name: 'Demandes reçues' })).toBeInTheDocument();
    expect(screen.queryByRole('link', { name: /Signalements/ })).not.toBeInTheDocument();

    const glissement = screen.getByRole('article', { name: /Glissement de terrain/ });
    expect(screen.queryByRole('article', { name: /Un abri/ })).not.toBeInTheDocument(); // transmise à la mairie
    expect(within(glissement).getByRole('link', { name: /Voir la position/ })).toHaveAttribute('href', expect.stringContaining('openstreetmap.org'));
    await u.click(within(glissement).getByRole('button', { name: 'Prendre en charge' }));

    await u.click(screen.getByRole('button', { name: /En cours/ }));
    await u.click(within(screen.getByRole('article', { name: /Glissement de terrain/ })).getByRole('button', { name: 'Marquer résolue' }));
    await u.click(screen.getByRole('button', { name: /Résolues/ }));
    expect(screen.getByRole('article', { name: /Glissement de terrain/ })).toBeInTheDocument();

    // L'espace de modération lui reste fermé.
    window.location.hash = '#/signalements';
    expect(await screen.findByRole('heading', { name: 'Demandes reçues' })).toBeInTheDocument();
  }, 20000);
});
