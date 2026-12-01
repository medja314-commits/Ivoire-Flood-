import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it } from 'vitest';
import App from '../App';
import { MDP_TEST, remplirConnexion, seConnecter, serviceTest } from './aide';

beforeEach(() => {
  window.location.hash = '';
  sessionStorage.clear();
});

describe('Connexion (TR05)', () => {
  it('sans compte connecté, toute page renvoie vers la connexion', () => {
    window.location.hash = '#/vigilances';
    render(<App />);
    expect(screen.getByRole('heading', { name: 'Connexion' })).toBeInTheDocument();
    expect(screen.queryByRole('link', { name: 'Vigilances' })).not.toBeInTheDocument();
  });

  it('tant que la base n’est pas branchée, la connexion le dit clairement', async () => {
    render(<App />);
    await remplirConnexion(userEvent.setup(), 'admin', 'nimporte');
    expect(await screen.findByRole('alert')).toHaveTextContent('pas encore reliée à la base de données');
  });

  it('avec un service branché : mauvais mot de passe refusé, message vague', async () => {
    render(<App serviceAuth={serviceTest} />);
    await remplirConnexion(userEvent.setup(), 'admin', 'pas-le-bon');
    expect(await screen.findByRole('alert')).toHaveTextContent('Pseudo ou mot de passe incorrect.');
    expect(screen.getByLabelText('Mot de passe')).toHaveValue('');
    expect(screen.queryByRole('button', { name: 'Se déconnecter' })).not.toBeInTheDocument();
  });

  it('avec un service branché : bon mot de passe, retour à la page demandée, connexion journalisée', async () => {
    window.location.hash = '#/journal';
    render(<App serviceAuth={serviceTest} />);
    await remplirConnexion(userEvent.setup(), 'admin', MDP_TEST);
    expect(await screen.findByRole('heading', { name: 'Journal des actions' })).toBeInTheDocument();
    expect(within(screen.getByRole('main')).getByText('Connexion')).toBeInTheDocument(); // RM07
    expect(screen.getByText('Administratrice test')).toBeInTheDocument();
  });

  it('5 essais ratés : bloqué un moment, même avec le bon mot de passe', async () => {
    const u = userEvent.setup();
    render(<App serviceAuth={serviceTest} />);
    for (let i = 0; i < 5; i++) await remplirConnexion(u, 'admin', `faux-${i}`);
    expect(await screen.findByRole('alert')).toHaveTextContent(/Trop d'essais/);
    await remplirConnexion(u, 'admin', MDP_TEST);
    expect(await screen.findByRole('alert')).toHaveTextContent(/Trop d'essais/);
    expect(screen.queryByRole('button', { name: 'Se déconnecter' })).not.toBeInTheDocument();
  });

  it('déconnexion : retour à la connexion, session effacée, journalisée', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    await u.click(screen.getByRole('button', { name: 'Se déconnecter' }));
    expect(screen.getByRole('heading', { name: 'Connexion' })).toBeInTheDocument();
    expect(sessionStorage.getItem('floodci.session')).toBeNull();

    await seConnecter(u);
    await u.click(screen.getByRole('link', { name: 'Journal' }));
    expect(within(screen.getByRole('main')).getByText('Déconnexion')).toBeInTheDocument();
  });

  it('T27 : un modérateur ne voit pas le formulaire de publication des vigilances', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u, 'moderateur');
    await u.click(screen.getByRole('link', { name: 'Vigilances' }));
    expect(screen.getByRole('heading', { name: 'Publication réservée' })).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /Publier la vigilance/ })).not.toBeInTheDocument();
  });
});
