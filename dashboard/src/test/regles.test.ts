import { describe, expect, it } from 'vitest';
import type { Compte } from '../auth/comptes';
import { etatDemo, reducteur } from '../donnees/etat';
import { erreursPublication, estEnCours, type SaisieVigilance } from '../donnees/regles';

const admin: Compte = { pseudo: 'admin', nom: 'Administrateur de veille', role: 'administrateur' };
const moderateur: Compte = { pseudo: 'moderateur', nom: 'Modérateur', role: 'moderateur' };

const debut = new Date('2026-11-12T08:00:00');
const saisie = (modifs: Partial<SaisieVigilance> = {}): SaisieVigilance => ({
  niveau: 'orange',
  phenomene: 'Fortes pluies',
  zones: ['Yopougon'],
  debut,
  fin: new Date('2026-11-13T08:00:00'),
  referenceBulletin: 'SODEXAM-2026-311',
  ...modifs,
});

describe('Publication d’une vigilance (RM01, RM03, RM04)', () => {
  it('T10 : refusée sans référence de bulletin', () => {
    expect(erreursPublication(saisie({ referenceBulletin: '   ' }))).toContain(
      'La référence du bulletin SODEXAM est obligatoire.',
    );
  });

  it('refusée sans commune ou sans fin valable', () => {
    expect(erreursPublication(saisie({ zones: [] }))).toContain('Choisissez au moins une commune.');
    expect(erreursPublication(saisie({ fin: debut }))).toContain('La fin doit être après le début.');
  });

  it('acceptée quand tout est rempli', () => {
    expect(erreursPublication(saisie())).toEqual([]);
  });

  it('le réducteur ne publie jamais une saisie invalide, même appelé directement', () => {
    const avant = etatDemo();
    const apres = reducteur(avant, { type: 'publier', saisie: saisie({ referenceBulletin: '' }), auteur: admin });
    expect(apres).toBe(avant);
  });

  it('GE21, RM07 : une publication va dans l’historique et le journal, avec son auteur', () => {
    const apres = reducteur(etatDemo(), { type: 'publier', saisie: saisie(), auteur: admin });
    expect(apres.vigilances).toHaveLength(1);
    expect(apres.vigilances[0].reference_bulletin).toBe('SODEXAM-2026-311');
    expect(apres.vigilances[0].auteur).toBe('admin');
    expect(apres.vigilances[0].auteur_nom).toBe('Administrateur de veille');
    expect(apres.journal[0].action).toBe('Vigilance publiée');
  });

  it('T27 / RM03 : un modérateur ne peut pas publier de vigilance', () => {
    const avant = etatDemo();
    expect(reducteur(avant, { type: 'publier', saisie: saisie(), auteur: moderateur })).toBe(avant);
  });

  it('RM04 : une vigilance n’est plus en cours après sa fin', () => {
    expect(estEnCours('2026-11-12T08:00:00', '2026-11-13T08:00:00', new Date('2026-11-12T20:00:00'))).toBe(true);
    expect(estEnCours('2026-11-12T08:00:00', '2026-11-13T08:00:00', new Date('2026-11-13T08:00:00'))).toBe(false);
  });
});

describe('Modération des signalements (TR02, RM07)', () => {
  it('valider change le statut et journalise une seule fois', () => {
    const e1 = reducteur(etatDemo(), { type: 'moderer', id: 's1', statut: 'valide', auteur: moderateur });
    expect(e1.signalements.find((s) => s.id === 's1')?.statut).toBe('valide');
    expect(e1.journal).toHaveLength(1);
    expect(e1.journal[0].auteur_nom).toBe('Modérateur'); // le journal sait qui a agi
    expect(e1.signalements.find((s) => s.id === 's1')?.traite_par).toBe('moderateur');
    // Un signalement déjà traité ne peut pas l'être une deuxième fois.
    const e2 = reducteur(e1, { type: 'moderer', id: 's1', statut: 'rejete', auteur: moderateur });
    expect(e2).toBe(e1);
  });
});
