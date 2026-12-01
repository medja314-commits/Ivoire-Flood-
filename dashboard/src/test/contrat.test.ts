import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import { resumer, VALEURS, type Signalement } from '../contrat';
import { etatDemo } from '../donnees/etat';

/** Le même fichier que lisent les tests de l'app Flutter (../floodci). */
// Vitest se lance depuis le dossier dashboard ; floodci est le dossier voisin.
const chemin = resolve(process.cwd(), '../floodci/docs/contrat-valeurs.json');
const reference = JSON.parse(readFileSync(chemin, 'utf-8')) as Record<string, unknown>;

describe('INT01 : le tableau de bord suit exactement docs/contrat-valeurs.json', () => {
  for (const [cle, valeur] of Object.entries(VALEURS)) {
    it(cle, () => expect(valeur).toEqual(reference[cle]));
  }

  it('aucune clé du contrat n’est oubliée', () => {
    const attendues = Object.keys(reference).filter((k) => !k.startsWith('_'));
    expect(Object.keys(VALEURS).sort()).toEqual(attendues.sort());
  });

  it('les signalements de démonstration n’ont que les champs du contrat', () => {
    const autorises = new Set<string>([...VALEURS.champs_signalement, 'recu_le', 'parent_id', 'traite_le', 'traite_par', 'episode_id', 'service', 'suivi', 'transmis_le', 'transmis_par', 'suivi_maj_le']);
    for (const s of etatDemo().signalements) {
      for (const champ of Object.keys(s)) expect(autorises, `champ « ${champ} »`).toContain(champ);
    }
  });

  it('resumer fabrique la phrase à partir des détails', () => {
    const s = { type: 'assistance', details: { type_besoin: 'eau', nb_personnes: 4, personne_vulnerable: true } } as Signalement;
    expect(resumer(s)).toBe('Eau potable · 4 personnes · personne fragile');
  });
});
