import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it } from 'vitest';
import App from '../App';
import { seConnecter } from './aide';

beforeEach(() => {
  window.location.hash = '';
  sessionStorage.clear();
});

describe('Tableau de bord', () => {
  it('après connexion, s’ouvre sur la vue d’ensemble : indicateurs, graphiques et tableau', async () => {
    render(<App />);
    await seConnecter(userEvent.setup());
    expect(await screen.findByRole('heading', { name: "Vue d'ensemble" }, { timeout: 5000 })).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /À valider\s*6/ })).toHaveAttribute('href', '#/signalements');
    expect(screen.getByRole('heading', { name: 'Signalements reçus par jour' })).toBeInTheDocument();
    expect(screen.getByRole('heading', { name: 'Quartiers les plus touchés' })).toBeInTheDocument();
    expect(screen.getByRole('heading', { name: 'Tous les signalements' })).toBeInTheDocument();
  });

  it('chaque graphique a une vue tableau (accessibilité)', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    const section = (await screen.findByRole('heading', { name: 'Signalements reçus par jour' })).closest('section')!;
    await u.click(within(section).getByRole('button', { name: 'Tableau' }));
    const tableau = within(section).getByRole('table');
    expect(within(tableau).getAllByRole('row')).toHaveLength(8); // en-tête + 7 jours
  });

  it('le tableau filtre par statut et trie par confirmations', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    const section = (await screen.findByRole('heading', { name: 'Tous les signalements' })).closest('section')!;
    await u.selectOptions(within(section).getByLabelText('Statut'), 'en_attente');
    expect(within(section).getByText('6 résultats')).toBeInTheDocument();

    await u.click(within(section).getByRole('button', { name: /Confirmations/ }));
    const premiere = within(section).getAllByRole('row')[1];
    expect(within(premiere).getByText('Dalot cassé')).toBeInTheDocument(); // 3 confirmations, le plus haut
  });

  it('valider un signalement le retire de « À valider » et l’inscrit au journal', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    await u.click(screen.getByRole('link', { name: /Signalements/ }));
    const ligne = screen.getByRole('article', { name: /Caniveau : Caniveau plein d'ordures/ });
    await u.click(within(ligne).getByRole('button', { name: /Valider/ }));
    expect(screen.queryByRole('article', { name: /Caniveau plein d'ordures/ })).not.toBeInTheDocument();
    expect(screen.getByRole('button', { name: /À valider \(5\)/ })).toBeInTheDocument();

    await u.click(screen.getByRole('link', { name: 'Journal' }));
    expect(screen.getByText('Signalement validé')).toBeInTheDocument();
  });

  it('publier sans référence affiche l’erreur ; avec référence, la vigilance est en cours', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    await u.click(screen.getByRole('link', { name: 'Vigilances' }));

    await u.click(screen.getByRole('button', { name: /Publier la vigilance/ }));
    expect(screen.getByRole('alert')).toHaveTextContent('La référence du bulletin SODEXAM est obligatoire.');

    await u.click(screen.getByRole('button', { name: 'Orange' }));
    await u.click(screen.getByRole('button', { name: 'Yopougon' }));
    await u.type(screen.getByLabelText(/Référence du bulletin SODEXAM/), 'SODEXAM-2026-311');
    await u.click(screen.getByRole('button', { name: /Publier la vigilance/ }));

    expect(screen.getByRole('status')).toHaveTextContent('Vigilance publiée');
    expect(screen.getAllByText(/Bulletin SODEXAM-2026-311/)).toHaveLength(2); // en cours + historique

    await u.click(screen.getByRole('link', { name: /Vue d'ensemble/ }));
    expect(screen.getByText(/Vigilance orange en cours/)).toBeInTheDocument();
  });

  it('un bulletin lu par l’agent IA pré-remplit le formulaire, mais rien ne part sans référence', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    await u.click(screen.getByRole('link', { name: 'Vigilances' }));

    const brouillons = screen.getByRole('region', { name: "Bulletins lus par l'agent IA" });
    expect(within(brouillons).getByText('Référence du bulletin à compléter')).toBeInTheDocument();
    await u.click(within(brouillons).getByRole('button', { name: 'Vérifier et publier' }));

    // Pré-rempli : niveau, communes connues, période ; la commune inconnue est signalée.
    expect(screen.getByRole('button', { name: 'Orange' })).toHaveAttribute('aria-pressed', 'true');
    expect(screen.getByRole('button', { name: 'Cocody' })).toHaveAttribute('aria-pressed', 'true');
    expect(screen.getByRole('button', { name: 'Yopougon' })).toHaveAttribute('aria-pressed', 'true');
    expect(screen.getByText(/hors des 13 communes : Bassam/)).toBeInTheDocument();
    expect(screen.getByText('Période du bulletin')).toBeInTheDocument();

    // Sans référence, la publication est refusée.
    await u.click(screen.getByRole('button', { name: /Publier la vigilance/ }));
    expect(screen.getByRole('alert')).toHaveTextContent('La référence du bulletin SODEXAM est obligatoire.');

    await u.type(screen.getByLabelText(/Référence du bulletin SODEXAM/), 'SODEXAM-2026-320');
    await u.click(screen.getByRole('button', { name: /Publier la vigilance/ }));
    expect(screen.getAllByText(/Bulletin SODEXAM-2026-320/)).toHaveLength(2);
    expect(screen.queryByRole('region', { name: "Bulletins lus par l'agent IA" })).not.toBeInTheDocument();

    await u.click(screen.getByRole('link', { name: 'Journal' }));
    expect(screen.getByText('Brouillon IA publié')).toBeInTheDocument();
  });

  it('un bulletin de l’agent IA peut être écarté', async () => {
    const u = userEvent.setup();
    render(<App />);
    await seConnecter(u);
    await u.click(screen.getByRole('link', { name: 'Vigilances' }));
    await u.click(screen.getByRole('button', { name: 'Écarter' }));
    expect(screen.queryByRole('region', { name: "Bulletins lus par l'agent IA" })).not.toBeInTheDocument();
    expect(screen.getByText('Aucune vigilance en cours.')).toBeInTheDocument();
  });
});
