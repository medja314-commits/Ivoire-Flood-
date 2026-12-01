// Tests des règles Firestore sur l'émulateur local (jamais sur la vraie base).
// Lancer depuis firebase/ : firebase emulators:exec --only firestore "npm --prefix tests test"
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { doc, GeoPoint, getDoc, getDocs, collection, query, where, serverTimestamp, setDoc, updateDoc, Timestamp } from 'firebase/firestore';
import { readFileSync } from 'node:fs';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';

let env;

const COMPTES = {
  admin: { role: 'administrateur', actif: true },
  modo: { role: 'moderateur', actif: true },
  agent: { role: 'agent_collectivite', actif: true, zones: ['gesco'] },
  gest: { role: 'gestionnaire_site', actif: true, site_id: 'a1' },
  pompiers: { role: 'service_partenaire', actif: true, service: 'gspm' },
  mairie: { role: 'service_partenaire', actif: true, service: 'mairie' },
  ancien: { role: 'administrateur', actif: false },
  hermes: { role: 'agent_import', actif: true },
};

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

const nouveau = (id, uid, extra = {}) => ({
  id, type: 'situation', details: { type_situation: 'eau_rue', hauteur_classe: 'genou' },
  position: new GeoPoint(5.35, -4.07), zone_id: 'gesco', cree_le: Timestamp.now(), recu_le: serverTimestamp(),
  appareil: uid, photo: null, statut: 'en_attente', confirmations: 0, ...extra,
});

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-floodci',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8080 },
  });
});

afterAll(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (c) => {
    const f = c.firestore();
    for (const [uid, data] of Object.entries(COMPTES)) await setDoc(doc(f, 'comptes', uid), data);
    const base = { position: new GeoPoint(5.35, -4.07), zone_id: 'gesco', cree_le: Timestamp.now(), recu_le: Timestamp.now(), photo: null, confirmations: 0 };
    await setDoc(doc(f, 'signalements', 'publie'), { ...base, id: 'publie', type: 'situation', details: {}, appareil: 'autre', statut: 'valide' });
    await setDoc(doc(f, 'signalements', 'attente'), { ...base, id: 'attente', type: 'situation', details: {}, appareil: 'autre', statut: 'en_attente' });
    await setDoc(doc(f, 'signalements', 'aide'), { ...base, id: 'aide', type: 'assistance', details: {}, appareil: 'hab1', statut: 'valide' });
    await setDoc(doc(f, 'signalements', 'transmise'), { ...base, id: 'transmise', type: 'assistance', details: {}, appareil: 'hab1', statut: 'valide', service: 'gspm', suivi: 'transmis' });
    await setDoc(doc(f, 'ouvrages', 'o1'), { nom: 'Caniveau', zone_id: 'gesco', etat: 'bouche', statut_traitement: 'transmis' });
    await setDoc(doc(f, 'ouvrages', 'o2'), { nom: 'Canal', zone_id: 'riviera', etat: 'bouche', statut_traitement: 'transmis' });
    await setDoc(doc(f, 'abris', 'a1'), { nom: 'École', designe_par: 'Mairie', ouvert: true, capacite: 120, occupation: 10 });
    await setDoc(doc(f, 'abris', 'a2'), { nom: 'Gymnase', designe_par: 'Mairie', ouvert: true, capacite: 200, occupation: 0 });
    await setDoc(doc(f, 'alertes', 'al1'), { statut: 'a_valider', zone_id: 'gesco' });
    await setDoc(doc(f, 'alertes', 'al2'), { statut: 'publiee', zone_id: 'gesco' });
  });
});

describe('Signalements : habitants anonymes', () => {
  it('un habitant crée son signalement en attente', async () => {
    await assertSucceeds(setDoc(doc(db('hab1'), 'signalements', 'n1'), nouveau('n1', 'hab1')));
  });

  it('il ne peut ni se faire passer pour un autre appareil, ni se valider lui-même', async () => {
    await assertFails(setDoc(doc(db('hab1'), 'signalements', 'n2'), nouveau('n2', 'hab2')));
    await assertFails(setDoc(doc(db('hab1'), 'signalements', 'n3'), nouveau('n3', 'hab1', { statut: 'valide' })));
    await assertFails(setDoc(doc(db('hab1'), 'signalements', 'n4'), nouveau('n4', 'hab1', { confirmations: 5 })));
    await assertFails(setDoc(doc(db('hab1'), 'signalements', 'n5'), nouveau('n5', 'hab1', { service: 'gspm' })));
  });

  it('sans connexion, rien', async () => {
    await assertFails(setDoc(doc(db(null), 'signalements', 'n6'), nouveau('n6', 'x')));
    await assertFails(getDoc(doc(db(null), 'signalements', 'publie')));
  });

  it('il lit les signalements validés et les siens, jamais la demande d’aide d’un autre (RM05)', async () => {
    await assertSucceeds(getDoc(doc(db('hab2'), 'signalements', 'publie')));
    await assertFails(getDoc(doc(db('hab2'), 'signalements', 'attente')));
    await assertFails(getDoc(doc(db('hab2'), 'signalements', 'aide')));
    await assertSucceeds(getDoc(doc(db('hab1'), 'signalements', 'aide')));
  });

  it('les requêtes de l’application passent : les publics, puis les miens', async () => {
    const f = db('hab1');
    const publics = await assertSucceeds(getDocs(query(collection(f, 'signalements'), where('statut', '==', 'valide'), where('type', 'in', ['ouvrage', 'repere', 'situation']))));
    expect(publics.docs.map((d) => d.id)).toEqual(['publie']);
    const miens = await assertSucceeds(getDocs(query(collection(f, 'signalements'), where('appareil', '==', 'hab1'))));
    expect(miens.size).toBe(2);
    await assertFails(getDocs(collection(f, 'signalements')));
  });

  it('il ne modifie pas son signalement une fois envoyé', async () => {
    await assertFails(updateDoc(doc(db('hab1'), 'signalements', 'aide'), { statut: 'en_attente' }));
  });

  it('une confirmation par appareil, sur un signalement validé d’un autre (T02)', async () => {
    const f = db('hab2');
    await assertSucceeds(setDoc(doc(f, 'signalements', 'publie', 'confirmations', 'hab2'), { cree_le: serverTimestamp() }));
    await assertFails(setDoc(doc(f, 'signalements', 'publie', 'confirmations', 'hab3'), { cree_le: serverTimestamp() }));
    await assertFails(setDoc(doc(f, 'signalements', 'attente', 'confirmations', 'hab2'), { cree_le: serverTimestamp() }));
    await assertFails(setDoc(doc(db('autre'), 'signalements', 'publie', 'confirmations', 'autre'), { cree_le: serverTimestamp() }));
  });
});

describe('Signalements : circuit jusqu’au service (§2.9)', () => {
  it('le modérateur valide et transmet aux pompiers', async () => {
    const f = db('modo');
    await assertSucceeds(updateDoc(doc(f, 'signalements', 'attente'), { statut: 'valide', traite_le: serverTimestamp(), traite_par: 'modo' }));
    await assertSucceeds(updateDoc(doc(f, 'signalements', 'aide'), { service: 'gspm', suivi: 'transmis', transmis_le: serverTimestamp(), transmis_par: 'modo' }));
  });

  it('valider puis transmettre la même demande, comme le tableau de bord', async () => {
    await env.withSecurityRulesDisabled(async (c) => {
      await setDoc(doc(c.firestore(), 'signalements', 'neuve'), { id: 'neuve', type: 'assistance', details: { type_besoin: 'abri', nb_personnes: 2, personne_vulnerable: true },
        position: new GeoPoint(5.35, -4.07), zone_id: 'gesco', cree_le: Timestamp.now(), recu_le: Timestamp.now(), appareil: 'hab1', photo: null, statut: 'en_attente', confirmations: 0 });
    });
    const f = db('admin');
    await assertSucceeds(updateDoc(doc(f, 'signalements', 'neuve'), { statut: 'valide', traite_le: serverTimestamp(), traite_par: 'admin' }));
    await assertSucceeds(updateDoc(doc(f, 'signalements', 'neuve'), { service: 'gspm', suivi: 'transmis', transmis_le: serverTimestamp(), transmis_par: 'admin' }));
  });

  it('le modérateur ne transmet pas une demande non validée, ni à un service inconnu, ni ne la clôt', async () => {
    const f = db('modo');
    await assertFails(updateDoc(doc(f, 'signalements', 'attente'), { service: 'gspm', suivi: 'transmis', transmis_le: serverTimestamp(), transmis_par: 'modo' }));
    await assertFails(updateDoc(doc(f, 'signalements', 'aide'), { service: 'armee', suivi: 'transmis', transmis_le: serverTimestamp(), transmis_par: 'modo' }));
    await assertFails(updateDoc(doc(f, 'signalements', 'transmise'), { suivi: 'resolu' }));
    await assertFails(updateDoc(doc(f, 'signalements', 'attente'), { appareil: 'modo' }));
  });

  it('les pompiers lisent leurs demandes, pas celles des autres', async () => {
    await assertSucceeds(getDoc(doc(db('pompiers'), 'signalements', 'transmise')));
    await assertFails(getDoc(doc(db('pompiers'), 'signalements', 'aide')));
    await assertFails(getDoc(doc(db('mairie'), 'signalements', 'transmise')));
    await assertSucceeds(getDocs(query(collection(db('pompiers'), 'signalements'), where('service', '==', 'gspm'))));
  });

  it('les pompiers font avancer le suivi dans l’ordre, et rien d’autre', async () => {
    const f = db('pompiers');
    await assertFails(updateDoc(doc(f, 'signalements', 'transmise'), { suivi: 'resolu', suivi_maj_le: serverTimestamp() }));
    await assertFails(updateDoc(doc(f, 'signalements', 'transmise'), { statut: 'rejete' }));
    await assertSucceeds(updateDoc(doc(f, 'signalements', 'transmise'), { suivi: 'pris_en_charge', suivi_maj_le: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(f, 'signalements', 'transmise'), { suivi: 'resolu', suivi_maj_le: serverTimestamp() }));
  });

  it('un compte désactivé n’a plus aucun droit', async () => {
    await assertFails(getDoc(doc(db('ancien'), 'signalements', 'attente')));
  });
});

describe('Ouvrages, vigilances, abris, alertes', () => {
  it('l’agent cure dans ses quartiers seulement (RM06)', async () => {
    const f = db('agent');
    const cure = { statut_traitement: 'cure', etat: 'bon', date_dernier_curage: serverTimestamp(), maj_le: serverTimestamp() };
    await assertSucceeds(updateDoc(doc(f, 'ouvrages', 'o1'), cure));
    await assertFails(updateDoc(doc(f, 'ouvrages', 'o2'), cure));
  });

  it('seul l’administrateur publie une vigilance, avec la référence du bulletin (RM03)', async () => {
    const v = { niveau: 'orange', phenomene: 'Fortes pluies', zones: ['Yopougon'], reference_bulletin: 'SODEXAM-1',
      debut: Timestamp.fromMillis(Date.now()), fin: Timestamp.fromMillis(Date.now() + 3_600_000), publiee_le: serverTimestamp(), auteur: 'admin', auteur_nom: 'Admin' };
    await assertSucceeds(setDoc(doc(db('admin'), 'vigilances', 'v1'), v));
    await assertFails(setDoc(doc(db('admin'), 'vigilances', 'v2'), { ...v, reference_bulletin: ' ' }));
    await assertFails(setDoc(doc(db('modo'), 'vigilances', 'v3'), { ...v, auteur: 'modo' }));
    await assertFails(setDoc(doc(db('hab1'), 'vigilances', 'v4'), { ...v, auteur: 'hab1' }));
    await assertSucceeds(getDoc(doc(db('hab1'), 'vigilances', 'v1')));
  });

  it('le gestionnaire met à jour son abri, pas un autre, sans dépasser la capacité', async () => {
    const f = db('gest');
    await assertSucceeds(updateDoc(doc(f, 'abris', 'a1'), { occupation: 80, maj_le: serverTimestamp() }));
    await assertFails(updateDoc(doc(f, 'abris', 'a1'), { occupation: 500 }));
    await assertFails(updateDoc(doc(f, 'abris', 'a1'), { capacite: 500 }));
    await assertFails(updateDoc(doc(f, 'abris', 'a2'), { occupation: 5 }));
  });

  it('les habitants ne voient que les alertes publiées ; l’administrateur publie (RM13)', async () => {
    await assertFails(getDoc(doc(db('hab1'), 'alertes', 'al1')));
    await assertSucceeds(getDoc(doc(db('hab1'), 'alertes', 'al2')));
    await assertFails(updateDoc(doc(db('modo'), 'alertes', 'al1'), { statut: 'publiee', traite_par: 'modo', message: 'Information', traite_le: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(db('admin'), 'alertes', 'al1'), { statut: 'publiee', traite_par: 'admin', message: 'Information FloodCi', traite_le: serverTimestamp() }));
  });

  it('une consigne sans source est refusée (PR07) ; un habitant n’écrit aucun contenu', async () => {
    await assertFails(setDoc(doc(db('admin'), 'consignes', 'c1'), { phase: 'pendant', titre: 'T', texte: 'x', source: '' }));
    await assertSucceeds(setDoc(doc(db('admin'), 'consignes', 'c2'), { phase: 'pendant', titre: 'T', texte: 'x', source: 'ONPC' }));
    await assertFails(setDoc(doc(db('hab1'), 'zones', 'z'), { code: 'z' }));
  });

  it('un capteur ne porte jamais l’empreinte de sa clé ; personne n’écrit de mesure', async () => {
    await assertFails(setDoc(doc(db('admin'), 'capteurs', 'c1'), { type: 'niveau_eau', cle_empreinte: 'abc' }));
    await assertSucceeds(setDoc(doc(db('admin'), 'capteurs', 'c1'), { type: 'niveau_eau' }));
    await assertFails(setDoc(doc(db('admin'), 'capteurs', 'c1', 'mesures', 'm1'), { valeur: 3 }));
  });
});

describe('Comptes et journal', () => {
  it('chacun lit son compte ; personne ne change son propre rôle', async () => {
    await assertSucceeds(getDoc(doc(db('modo'), 'comptes', 'modo')));
    await assertFails(getDoc(doc(db('modo'), 'comptes', 'admin')));
    await assertFails(updateDoc(doc(db('modo'), 'comptes', 'modo'), { role: 'administrateur' }));
    await assertFails(setDoc(doc(db('hab1'), 'comptes', 'hab1'), { role: 'administrateur', actif: true }));
  });

  it('le journal : ajout à son nom seulement, jamais de modification ; le service ne le lit pas', async () => {
    const ligne = { date: serverTimestamp(), auteur: 'modo', action: 'Validé', entite: 'signalements', entite_id: 'attente' };
    await assertSucceeds(setDoc(doc(db('modo'), 'journal', 'j1'), ligne));
    await assertFails(setDoc(doc(db('modo'), 'journal', 'j2'), { ...ligne, auteur: 'admin' }));
    await assertFails(updateDoc(doc(db('admin'), 'journal', 'j1'), { action: 'autre' }));
    await assertFails(setDoc(doc(db('hab1'), 'journal', 'j3'), { ...ligne, auteur: 'hab1' }));
    await assertSucceeds(getDoc(doc(db('admin'), 'journal', 'j1')));
    await assertFails(getDoc(doc(db('pompiers'), 'journal', 'j1')));
  });
});

describe('Brouillons de vigilance (agent IA)', () => {
  const brouillon = (uid, extra = {}) => ({
    niveau: 'orange', phenomene: 'Fortes pluies', zones: ['Cocody', 'Yopougon'],
    debut: Timestamp.fromDate(new Date('2026-11-28T06:00:00Z')), fin: Timestamp.fromDate(new Date('2026-11-29T06:00:00Z')),
    reference_bulletin: 'BMS-2026-112', source: 'Image reçue sur Telegram', extrait: 'Vigilance orange…',
    statut: 'a_valider', cree_le: serverTimestamp(), cree_par: uid, ...extra,
  });

  it("l'agent dépose un brouillon valide, mais ne le relit pas", async () => {
    await assertSucceeds(setDoc(doc(db('hermes'), 'brouillons_vigilance', 'b1'), brouillon('hermes')));
    await assertFails(getDoc(doc(db('hermes'), 'brouillons_vigilance', 'b1')));
  });

  it("l'agent ne dépose rien d'incomplet ni au nom d'un autre", async () => {
    await assertFails(setDoc(doc(db('hermes'), 'brouillons_vigilance', 'b2'), brouillon('admin')));
    await assertFails(setDoc(doc(db('hermes'), 'brouillons_vigilance', 'b3'), brouillon('hermes', { niveau: 'violet' })));
    await assertFails(setDoc(doc(db('hermes'), 'brouillons_vigilance', 'b4'), brouillon('hermes', { source: ' ' })));
    await assertFails(setDoc(doc(db('hermes'), 'brouillons_vigilance', 'b5'), brouillon('hermes', { statut: 'publie' })));
    await assertFails(setDoc(doc(db('hermes'), 'brouillons_vigilance', 'b6'), brouillon('hermes', { zones: [] })));
    await assertFails(setDoc(doc(db('hermes'), 'brouillons_vigilance', 'b7'), brouillon('hermes', { fin: Timestamp.fromDate(new Date('2026-11-27T00:00:00Z')) })));
    await assertFails(setDoc(doc(db('hermes'), 'brouillons_vigilance', 'b8'), brouillon('hermes', { publier: true })));
  });

  it("l'agent ne publie jamais, ne lit rien d'interne et n'écrit pas au journal", async () => {
    const v = { niveau: 'orange', reference_bulletin: 'X', zones: ['Cocody'], debut: Timestamp.now(),
      fin: Timestamp.fromDate(new Date(Date.now() + 86400000)), auteur: 'hermes' };
    await assertFails(setDoc(doc(db('hermes'), 'vigilances', 'v1'), v));
    await assertFails(getDoc(doc(db('hermes'), 'signalements', 'attente')));
    await assertFails(getDoc(doc(db('hermes'), 'alertes', 'al1')));
    await assertFails(setDoc(doc(db('hermes'), 'journal', 'j9'), { date: serverTimestamp(), auteur: 'hermes', action: 'x' }));
  });

  it("seul l'administrateur relit et traite un brouillon, une seule fois", async () => {
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'brouillons_vigilance', 'b1'), { ...brouillon('hermes'), cree_le: Timestamp.now() }));
    await assertFails(getDoc(doc(db('modo'), 'brouillons_vigilance', 'b1')));
    await assertFails(getDoc(doc(db('hab1'), 'brouillons_vigilance', 'b1')));
    await assertSucceeds(getDoc(doc(db('admin'), 'brouillons_vigilance', 'b1')));
    await assertFails(updateDoc(doc(db('modo'), 'brouillons_vigilance', 'b1'), { statut: 'ecarte', traite_le: serverTimestamp(), traite_par: 'modo' }));
    await assertFails(updateDoc(doc(db('admin'), 'brouillons_vigilance', 'b1'), { niveau: 'rouge', statut: 'publie', traite_le: serverTimestamp(), traite_par: 'admin' }));
    await assertSucceeds(updateDoc(doc(db('admin'), 'brouillons_vigilance', 'b1'), { statut: 'publie', vigilance_id: 'v1', traite_le: serverTimestamp(), traite_par: 'admin' }));
    await assertFails(updateDoc(doc(db('admin'), 'brouillons_vigilance', 'b1'), { statut: 'ecarte', traite_le: serverTimestamp(), traite_par: 'admin' }));
  });
});
