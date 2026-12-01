import {
  addDoc,
  collection,
  deleteDoc,
  doc,
  GeoPoint,
  onSnapshot,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  type DocumentData,
  type Firestore,
  type Query,
} from 'firebase/firestore';
import type { Compte } from '../auth/comptes';
import type { BrouillonVigilance, Signalement, Vigilance } from '../contrat';
import type { CollectionContenu, ElementContenu } from './contenus';
import type { Action } from './etat';

/**
 * Échange avec Firestore : signalements (contrat §2.1, §2.9) et vigilances
 * (§2.3). Les autres données (ouvrages, abris, contenus…) restent de
 * démonstration pour l'instant.
 */

/** Timestamp Firestore → ISO 8601 ; null ou absent → null. */
function iso(v: unknown): string | null {
  if (v instanceof Timestamp) return v.toDate().toISOString();
  if (typeof v === 'string') return v;
  return null;
}

/** Document Firestore → Signalement du tableau de bord. */
export function signalementDepuisFirestore(id: string, d: DocumentData): Signalement {
  const p = d.position instanceof GeoPoint ? d.position : { latitude: 0, longitude: 0 };
  return {
    id,
    type: d.type,
    details: d.details ?? {},
    position: { latitude: p.latitude, longitude: p.longitude },
    zone_id: d.zone_id ?? '',
    // Pendant l'écriture, recu_le peut être encore vide : on prend l'heure de saisie.
    cree_le: iso(d.cree_le) ?? iso(d.recu_le) ?? new Date().toISOString(),
    recu_le: iso(d.recu_le) ?? undefined,
    appareil: d.appareil ?? '',
    photo: d.photo ?? null,
    statut: d.statut ?? 'en_attente',
    confirmations: typeof d.confirmations === 'number' ? d.confirmations : 0,
    parent_id: d.parent_id ?? null,
    traite_le: iso(d.traite_le),
    traite_par: d.traite_par ?? null,
    episode_id: d.episode_id ?? null,
    service: d.service ?? null,
    suivi: d.suivi ?? null,
    transmis_le: iso(d.transmis_le),
    transmis_par: d.transmis_par ?? null,
    suivi_maj_le: iso(d.suivi_maj_le),
  } as Signalement;
}

/**
 * Ce que chaque rôle a le droit de lire (règles Firestore) : la requête doit
 * le dire, sinon Firestore la refuse en entier.
 */
export function requeteSignalements(db: Firestore, c: Compte): Query | null {
  const col = collection(db, 'signalements');
  switch (c.role) {
    case 'administrateur':
    case 'moderateur':
    case 'agent_collectivite':
      return col;
    case 'gestionnaire_site':
      return query(col, where('type', '==', 'assistance'));
    case 'service_partenaire':
      return c.service ? query(col, where('service', '==', c.service)) : null;
  }
}

/** L'écriture Firestore qui correspond à une action du tableau de bord, ou null. */
export function ecriture(a: Action): { id: string; champs: DocumentData } | null {
  const uid = 'auteur' in a ? a.auteur.uid : undefined;
  if (!uid) return null;
  switch (a.type) {
    case 'moderer':
      return { id: a.id, champs: { statut: a.statut, traite_le: serverTimestamp(), traite_par: uid } };
    case 'transmettre':
      return { id: a.id, champs: { service: a.service, suivi: 'transmis', transmis_le: serverTimestamp(), transmis_par: uid } };
    case 'suivre':
      return { id: a.id, champs: { suivi: a.suivi, suivi_maj_le: serverTimestamp() } };
    default:
      return null;
  }
}

/** S'abonne aux signalements visibles par ce compte. Renvoie la fonction d'arrêt. */
export function ecouterSignalements(
  db: Firestore,
  c: Compte,
  recevoir: (s: Signalement[]) => void,
  erreur: (message: string) => void,
): () => void {
  const q = requeteSignalements(db, c);
  if (!q) {
    recevoir([]);
    return () => undefined;
  }
  return onSnapshot(
    q,
    (snap) => recevoir(snap.docs.map((d) => signalementDepuisFirestore(d.id, d.data()))),
    (e) => erreur(e.code === 'permission-denied' ? 'Accès refusé par la base pour ce compte.' : 'Connexion à la base interrompue.'),
  );
}

/** Document `vigilances/{id}` → Vigilance du tableau de bord. */
export function vigilanceDepuisFirestore(id: string, d: DocumentData): Vigilance {
  const debut = iso(d.debut) ?? new Date().toISOString();
  return {
    id,
    niveau: d.niveau,
    phenomene: d.phenomene ?? 'Fortes pluies',
    zones: Array.isArray(d.zones) ? d.zones : [],
    reference_bulletin: d.reference_bulletin ?? '',
    debut,
    fin: iso(d.fin) ?? debut,
    // Heure du serveur : vide un instant juste après la publication.
    publiee_le: iso(d.publiee_le) ?? new Date().toISOString(),
    auteur: d.auteur ?? '',
    auteur_nom: d.auteur_nom ?? '',
  };
}

/** Champs d'une vigilance publiée, tels que les règles les acceptent (RM01, RM03, RM04). */
export function champsVigilance(a: Extract<Action, { type: 'publier' }>): DocumentData | null {
  const uid = a.auteur.uid;
  if (!uid) return null;
  const s = a.saisie;
  return {
    niveau: s.niveau,
    phenomene: s.phenomene.trim() || 'Fortes pluies',
    zones: [...s.zones].sort(),
    reference_bulletin: s.referenceBulletin.trim(),
    debut: Timestamp.fromDate(s.debut),
    fin: Timestamp.fromDate(s.fin),
    publiee_le: serverTimestamp(),
    auteur: uid,
    auteur_nom: a.auteur.nom,
  };
}

/** S'abonne à toutes les vigilances (historique compris, GE21). */
export function ecouterVigilances(db: Firestore, recevoir: (v: Vigilance[]) => void, erreur: (message: string) => void): () => void {
  return onSnapshot(
    collection(db, 'vigilances'),
    (snap) => recevoir(snap.docs.map((d) => vigilanceDepuisFirestore(d.id, d.data()))),
    () => erreur('Connexion à la base interrompue.'),
  );
}

/** Document `brouillons_vigilance/{id}` → brouillon de l'agent IA. */
export function brouillonDepuisFirestore(id: string, d: DocumentData): BrouillonVigilance {
  const debut = iso(d.debut) ?? new Date().toISOString();
  const texte = (v: unknown) => (typeof v === 'string' ? v : '');
  return {
    id,
    niveau: d.niveau,
    phenomene: texte(d.phenomene) || 'Fortes pluies',
    zones: Array.isArray(d.zones) ? d.zones.filter((z: unknown): z is string => typeof z === 'string') : [],
    debut,
    fin: iso(d.fin) ?? debut,
    reference_bulletin: texte(d.reference_bulletin),
    source: texte(d.source),
    extrait: texte(d.extrait),
    statut: d.statut === 'publie' || d.statut === 'ecarte' ? d.statut : 'a_valider',
    cree_le: iso(d.cree_le) ?? new Date().toISOString(),
  };
}

/** S'abonne aux brouillons encore à valider (administrateur seulement, règles). */
export function ecouterBrouillons(db: Firestore, recevoir: (b: BrouillonVigilance[]) => void, erreur: (message: string) => void): () => void {
  return onSnapshot(
    query(collection(db, 'brouillons_vigilance'), where('statut', '==', 'a_valider')),
    (snap) => recevoir(snap.docs.map((d) => brouillonDepuisFirestore(d.id, d.data()))),
    () => erreur('Connexion à la base interrompue.'),
  );
}

/* ------------------------------------------------ contenus (TR07, §2.6) */

/** Contenus déjà reliés à Firestore. Les abris suivront (gestionnaires de site). */
export const CONTENUS_SYNCHRONISES: CollectionContenu[] = ['zones', 'consignes', 'numeros_urgence'];

/** Document Firestore → élément de contenu du tableau de bord. */
export function contenuDepuisFirestore(collectionContenu: CollectionContenu, id: string, d: DocumentData): ElementContenu {
  switch (collectionContenu) {
    case 'zones': {
      const c = d.centre instanceof GeoPoint ? d.centre : { latitude: 0, longitude: 0 };
      return { ...d, id, centre: { latitude: c.latitude, longitude: c.longitude } } as ElementContenu;
    }
    case 'consignes':
      return { ...d, id, version: iso(d.version) ?? new Date().toISOString(), audio: d.audio ?? null } as ElementContenu;
    case 'numeros_urgence':
      return { ...d, id, verifie_le: iso(d.verifie_le) } as ElementContenu;
    default:
      return { ...d, id } as ElementContenu;
  }
}

/** Élément du tableau de bord → champs du document (sans l'id, qui nomme le document). */
export function champsContenu(collectionContenu: CollectionContenu, e: ElementContenu): DocumentData {
  const { id: _id, ...reste } = e as ElementContenu & Record<string, unknown>;
  void _id;
  const date = (v: unknown) => (typeof v === 'string' && v ? Timestamp.fromDate(new Date(v)) : null);
  switch (collectionContenu) {
    case 'zones': {
      const c = (reste as { centre: { latitude: number; longitude: number } }).centre;
      return { ...reste, centre: new GeoPoint(c.latitude, c.longitude) };
    }
    case 'consignes':
      return { ...reste, version: date((reste as { version?: string }).version) ?? serverTimestamp() };
    case 'numeros_urgence':
      return { ...reste, verifie_le: date((reste as { verifie_le?: string | null }).verifie_le) };
    default:
      return reste;
  }
}

/** S'abonne à une collection de contenus. */
export function ecouterContenus(
  db: Firestore,
  collectionContenu: CollectionContenu,
  recevoir: (elements: ElementContenu[]) => void,
  erreur: (message: string) => void,
): () => void {
  return onSnapshot(
    collection(db, collectionContenu),
    (snap) => recevoir(snap.docs.map((d) => contenuDepuisFirestore(collectionContenu, d.id, d.data()))),
    () => erreur('Connexion à la base interrompue.'),
  );
}

/** Publications de vigilance déjà envoyées pendant cette session. */
const vigilancesEnvoyees = new Set<string>();

/** Envoie l'écriture d'une action ; rejette si la base la refuse. */
export async function ecrire(db: Firestore, a: Action): Promise<void> {
  if ((a.type === 'enregistrerContenu' || a.type === 'supprimerContenu') && !a.auteur.uid) return;
  if (a.type === 'enregistrerContenu' && CONTENUS_SYNCHRONISES.includes(a.collection)) {
    await setDoc(doc(db, a.collection, a.element.id), champsContenu(a.collection, a.element));
    return;
  }
  if (a.type === 'supprimerContenu' && CONTENUS_SYNCHRONISES.includes(a.collection)) {
    await deleteDoc(doc(db, a.collection, a.id));
    return;
  }
  if (a.type === 'traiterBrouillon') {
    if (!a.auteur.uid) return;
    await updateDoc(doc(db, 'brouillons_vigilance', a.id), {
      statut: a.statut,
      traite_le: serverTimestamp(),
      traite_par: a.auteur.uid,
      ...(a.vigilanceId ? { vigilance_id: a.vigilanceId } : {}),
    });
    return;
  }
  if (a.type === 'publier') {
    const champs = champsVigilance(a);
    if (!champs) return;
    if (!a.id) {
      await addDoc(collection(db, 'vigilances'), champs);
      return;
    }
    // Idempotent : une publication déjà envoyée n'est jamais réécrite (un
    // doublon a été observé en test, avec deux appels pour un seul clic).
    if (vigilancesEnvoyees.has(a.id)) return;
    vigilancesEnvoyees.add(a.id);
    await setDoc(doc(db, 'vigilances', a.id), champs);
    return;
  }
  const e = ecriture(a);
  if (e) await updateDoc(doc(db, 'signalements', e.id), e.champs);
}
