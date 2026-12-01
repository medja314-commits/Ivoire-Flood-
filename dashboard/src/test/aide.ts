import { screen } from '@testing-library/react';
import type userEvent from '@testing-library/user-event';
import type { Compte, ServiceAuth } from '../auth/comptes';

type Utilisateur = ReturnType<typeof userEvent.setup>;

/**
 * Faux service de connexion, pour les TESTS uniquement : il imite ce que la
 * base de données d'Eliezer fera. Il n'existe pas dans l'application.
 */
export const MDP_TEST = 'mdp-de-test';
const COMPTES_TEST: Record<string, Compte> = {
  admin: { pseudo: 'admin', nom: 'Administratrice test', role: 'administrateur' },
  moderateur: { pseudo: 'moderateur', nom: 'Modérateur test', role: 'moderateur' },
};
export const serviceTest: ServiceAuth = {
  connecter: async (pseudo, mdp) => (mdp === MDP_TEST ? COMPTES_TEST[pseudo.toLowerCase()] ?? null : null),
};

export async function remplirConnexion(u: Utilisateur, pseudo: string, mdp: string) {
  await u.clear(await screen.findByLabelText('Pseudo'));
  await u.type(screen.getByLabelText('Pseudo'), pseudo);
  await u.clear(screen.getByLabelText('Mot de passe'));
  if (mdp) await u.type(screen.getByLabelText('Mot de passe'), mdp);
  await u.click(screen.getByRole('button', { name: /Se connecter/ }));
}

/** Entre par le mode développement (présent pendant les tests, absent en production). */
export async function seConnecter(u: Utilisateur, role: 'administrateur' | 'moderateur' = 'administrateur') {
  await u.click(await screen.findByRole('button', { name: role === 'administrateur' ? 'Administrateur' : 'Modérateur' }));
  await screen.findByRole('button', { name: 'Se déconnecter' });
}
