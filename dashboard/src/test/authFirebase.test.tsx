import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it } from 'vitest';
import App from '../App';
import { compteDepuisDocument, creerAuth, type AccesAuth } from '../auth/authFirebase';
import { ConnexionIndisponible } from '../auth/comptes';
import { remplirConnexion } from './aide';

/** Faux Firebase : un seul compte, pour les tests. Aucun vrai mot de passe. */
const MDP = 'mdp-de-test';
function fauxFirebase(documents: Record<string, Record<string, unknown> | null>, erreur?: string) {
  const etat = { deconnexions: 0 };
  const acces: AccesAuth = {
    seConnecter: async (email, mdp) => {
      if (erreur) throw Object.assign(new Error(erreur), { code: erreur });
      if (mdp !== MDP || !(email in documents)) throw Object.assign(new Error('refus'), { code: 'auth/invalid-credential' });
      return `uid-${email}`;
    },
    lireCompte: async (uid) => documents[uid.slice(4)] ?? null,
    seDeconnecter: async () => {
      etat.deconnexions++;
    },
  };
  return { acces, etat };
}

const admin = { role: 'administrateur', actif: true, nom: 'Admin réel', pseudo: 'admin' };

describe('Connexion Firebase : le rôle vient de comptes/{uid} (§2.7)', () => {
  it('un document valide devient un compte', () => {
    expect(compteDepuisDocument(admin)).toEqual({ pseudo: 'admin', nom: 'Admin réel', role: 'administrateur', service: undefined, zones: undefined, site_id: undefined });
    expect(compteDepuisDocument({ role: 'service_partenaire', actif: true, nom: 'GSPM', service: 'gspm' })?.service).toBe('gspm');
    expect(compteDepuisDocument({ role: 'agent_collectivite', actif: true, nom: 'A', zones: ['gesco', 3] })?.zones).toEqual(['gesco']);
  });

  it('sans document, désactivé, rôle inconnu ou « actif » en texte : aucun droit', () => {
    expect(compteDepuisDocument(null)).toBeNull();
    expect(compteDepuisDocument({ ...admin, actif: false })).toBeNull();
    expect(compteDepuisDocument({ ...admin, actif: 'true' })).toBeNull();
    expect(compteDepuisDocument({ ...admin, role: 'Administrateur' })).toBeNull();
  });

  it('bons identifiants et document valide : connecté', async () => {
    const { acces } = fauxFirebase({ 'a@test.ci': admin });
    expect(await creerAuth(acces).connecter('a@test.ci', MDP)).toMatchObject({ role: 'administrateur' });
  });

  it('mauvais mot de passe : refus simple (essai compté)', async () => {
    const { acces } = fauxFirebase({ 'a@test.ci': admin });
    expect(await creerAuth(acces).connecter('a@test.ci', 'faux')).toBeNull();
  });

  it('authentifié mais sans compte dans la base : refusé et session refermée', async () => {
    const { acces, etat } = fauxFirebase({ 'b@test.ci': null });
    expect(await creerAuth(acces).connecter('b@test.ci', MDP)).toBeNull();
    expect(etat.deconnexions).toBe(1);
  });

  it('réseau coupé ou trop d’essais : message clair, pas un faux « mot de passe incorrect »', async () => {
    await expect(creerAuth(fauxFirebase({}, 'auth/network-request-failed').acces).connecter('a@test.ci', MDP)).rejects.toBeInstanceOf(ConnexionIndisponible);
    await expect(creerAuth(fauxFirebase({}, 'auth/too-many-requests').acces).connecter('a@test.ci', MDP)).rejects.toThrow(/Trop d’essais/);
  });
});

describe('Écran de connexion avec Firebase', () => {
  beforeEach(() => {
    window.location.hash = '';
    sessionStorage.clear();
  });

  it('demande un e-mail ; à la déconnexion, la session Firebase est fermée', async () => {
    const u = userEvent.setup();
    const { acces, etat } = fauxFirebase({ 'a@test.ci': admin });
    render(<App serviceAuth={creerAuth(acces)} />);
    expect(await screen.findByLabelText('E-mail')).toHaveAttribute('type', 'email');

    await u.type(screen.getByLabelText('E-mail'), 'a@test.ci');
    await u.type(screen.getByLabelText('Mot de passe'), 'faux');
    await u.click(screen.getByRole('button', { name: /Se connecter/ }));
    expect(await screen.findByRole('alert')).toHaveTextContent('E-mail ou mot de passe incorrect.');

    await u.type(screen.getByLabelText('Mot de passe'), MDP);
    await u.click(screen.getByRole('button', { name: /Se connecter/ }));
    await u.click(await screen.findByRole('button', { name: 'Se déconnecter' }));
    expect(etat.deconnexions).toBe(1);
  }, 30000);

  it('sans Firebase, l’écran demande toujours un pseudo', async () => {
    render(<App />);
    await remplirConnexion(userEvent.setup(), 'admin', 'x');
    expect(await screen.findByRole('alert')).toBeInTheDocument();
  });
});
