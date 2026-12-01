import { GeoPoint, Timestamp } from 'firebase/firestore';
import { describe, expect, it } from 'vitest';
import type { Compte } from '../auth/comptes';
import { champsContenu, champsVigilance, contenuDepuisFirestore, ecriture, signalementDepuisFirestore, vigilanceDepuisFirestore } from '../donnees/synchro';
import { contenusDemo } from '../donnees/contenus';

const reel: Compte = { pseudo: 'habib', nom: 'Admin', role: 'administrateur', uid: 'uid-admin' };
const demo: Compte = { pseudo: 'dev', nom: 'Dev', role: 'administrateur' };

describe('Échange des signalements avec Firestore', () => {
  it('un document de l’app devient un signalement du tableau de bord', () => {
    const s = signalementDepuisFirestore('a1', {
      id: 'a1', type: 'assistance', details: { type_besoin: 'evacuation', nb_personnes: 5, personne_vulnerable: true },
      position: new GeoPoint(5.35, -4.07), zone_id: 'gesco', cree_le: Timestamp.fromDate(new Date('2026-11-20T08:00:00Z')),
      recu_le: null, appareil: 'uid-tel', photo: null, statut: 'en_attente', confirmations: 0,
    });
    expect(s).toMatchObject({ id: 'a1', type: 'assistance', zone_id: 'gesco', statut: 'en_attente', cree_le: '2026-11-20T08:00:00.000Z' });
    expect(s.position).toEqual({ latitude: 5.35, longitude: -4.07 });
    expect(s.service).toBeNull();
  });

  it('valider, transmettre, suivre : exactement les champs autorisés par les règles, au nom de l’uid', () => {
    expect(Object.keys(ecriture({ type: 'moderer', id: 'a1', statut: 'valide', auteur: reel })!.champs).sort()).toEqual(['statut', 'traite_le', 'traite_par']);
    const t = ecriture({ type: 'transmettre', id: 'a1', service: 'gspm', auteur: reel })!;
    expect(Object.keys(t.champs).sort()).toEqual(['service', 'suivi', 'transmis_le', 'transmis_par']);
    expect(t.champs.transmis_par).toBe('uid-admin');
    expect(Object.keys(ecriture({ type: 'suivre', id: 'a1', suivi: 'pris_en_charge', auteur: reel })!.champs).sort()).toEqual(['suivi', 'suivi_maj_le']);
  });

  it('en démonstration (pas d’uid) ou pour une autre action : rien n’est écrit', () => {
    expect(ecriture({ type: 'moderer', id: 'a1', statut: 'valide', auteur: demo })).toBeNull();
    expect(ecriture({ type: 'journaliser', action: 'x', detail: 'y', auteur: reel })).toBeNull();
    expect(ecriture({ type: 'chargerSignalements', signalements: [] })).toBeNull();
  });

  it('une vigilance publiée porte la référence du bulletin, des dates Firestore et l’uid de l’administrateur', () => {
    const saisie = { niveau: 'orange' as const, phenomene: ' ', zones: ['Yopougon', 'Abobo'], referenceBulletin: ' SODEXAM-2026-312 ',
      debut: new Date('2026-11-20T10:00:00Z'), fin: new Date('2026-11-21T10:00:00Z') };
    const c = champsVigilance({ type: 'publier', saisie, auteur: reel })!;
    expect(c).toMatchObject({ niveau: 'orange', phenomene: 'Fortes pluies', zones: ['Abobo', 'Yopougon'], reference_bulletin: 'SODEXAM-2026-312', auteur: 'uid-admin', auteur_nom: 'Admin' });
    expect(c.debut).toBeInstanceOf(Timestamp);
    expect(champsVigilance({ type: 'publier', saisie, auteur: demo })).toBeNull();
  });

  it('une vigilance lue dans Firestore garde ses dates', () => {
    const v = vigilanceDepuisFirestore('v1', { niveau: 'rouge', zones: ['Cocody'], reference_bulletin: 'S-1',
      debut: Timestamp.fromDate(new Date('2026-11-20T10:00:00Z')), fin: Timestamp.fromDate(new Date('2026-11-21T10:00:00Z')), publiee_le: null, auteur: 'u', auteur_nom: 'A' });
    expect(v).toMatchObject({ id: 'v1', niveau: 'rouge', debut: '2026-11-20T10:00:00.000Z', fin: '2026-11-21T10:00:00.000Z', phenomene: 'Fortes pluies' });
  });

  it('contenus : aller-retour avec Firestore sans perte (zones, consignes, numéros)', () => {
    const demo = contenusDemo(new Date());
    for (const c of ['zones', 'consignes', 'numeros_urgence'] as const) {
      for (const e of demo[c]) {
        const champs = champsContenu(c, e);
        expect(champs).not.toHaveProperty('id');
        expect(contenuDepuisFirestore(c, e.id, champs)).toEqual(e);
      }
    }
    expect(champsContenu('zones', demo.zones[0]).centre).toBeInstanceOf(GeoPoint);
    expect(champsContenu('numeros_urgence', demo.numeros_urgence[0]).verifie_le).toBeInstanceOf(Timestamp);
    expect(champsContenu('numeros_urgence', demo.numeros_urgence[1]).verifie_le).toBeNull();
  });
});
