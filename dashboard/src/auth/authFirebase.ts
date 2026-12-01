import { browserSessionPersistence, setPersistence, signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { doc, getDoc } from 'firebase/firestore';
import type { Service } from '../contrat';
import type { ServicesFirebase } from '../firebase';
import { ConnexionIndisponible, LIBELLE_ROLE, type Compte, type Role, type ServiceAuth } from './comptes';

/**
 * Connexion du personnel par Firebase Auth (e-mail + mot de passe). Le rôle
 * vient du document `comptes/{uid}` (contrat §2.7) : un compte Auth sans ce
 * document, ou désactivé, n'entre pas. Aucun mot de passe n'est gardé ici.
 */

/** Ce dont la connexion a besoin ; séparé de Firebase pour être testé. */
export interface AccesAuth {
  /** Renvoie l'uid si l'e-mail et le mot de passe sont bons. */
  seConnecter(email: string, motDePasse: string): Promise<string>;
  lireCompte(uid: string): Promise<Record<string, unknown> | null>;
  seDeconnecter(): Promise<void>;
}

const ROLES = Object.keys(LIBELLE_ROLE) as Role[];

/** Le document `comptes/{uid}` devient un Compte, ou null s'il n'ouvre aucun droit. */
export function compteDepuisDocument(d: Record<string, unknown> | null): Compte | null {
  if (!d || d.actif !== true || !ROLES.includes(d.role as Role)) return null;
  const texte = (v: unknown) => (typeof v === 'string' && v.trim() ? v.trim() : undefined);
  const role = d.role as Role;
  const pseudo = texte(d.pseudo) ?? texte(d.nom) ?? 'compte';
  return {
    pseudo,
    nom: texte(d.nom) ?? pseudo,
    role,
    service: role === 'service_partenaire' ? (texte(d.service) as Service | undefined) : undefined,
    zones: Array.isArray(d.zones) ? d.zones.filter((z): z is string => typeof z === 'string') : undefined,
    site_id: texte(d.site_id),
  };
}

/** Codes Firebase qui veulent dire « mauvais identifiants » : message vague, essai compté. */
const REFUS = ['auth/invalid-credential', 'auth/wrong-password', 'auth/user-not-found', 'auth/invalid-email', 'auth/user-disabled'];

export function creerAuth(acces: AccesAuth): ServiceAuth {
  return {
    identifiant: 'email',
    async connecter(email, motDePasse) {
      let uid: string;
      try {
        uid = await acces.seConnecter(email, motDePasse);
      } catch (e) {
        const code = (e as { code?: string }).code ?? '';
        if (REFUS.includes(code)) return null;
        if (code === 'auth/too-many-requests') {
          throw new ConnexionIndisponible('Trop d’essais sur ce compte. Réessayez dans quelques minutes.');
        }
        throw new ConnexionIndisponible('Le serveur ne répond pas. Vérifiez la connexion Internet et réessayez.');
      }
      let compte: Compte | null;
      try {
        compte = compteDepuisDocument(await acces.lireCompte(uid));
      } catch {
        compte = null;
      }
      // Authentifié mais sans rôle valable : on referme la session aussitôt.
      if (!compte) {
        await acces.seDeconnecter().catch(() => undefined);
        return null;
      }
      return { ...compte, uid };
    },
    deconnecter: () => acces.seDeconnecter(),
  };
}

/** La connexion réelle, reliée au projet Firebase. */
export function authFirebase({ auth, db }: ServicesFirebase): ServiceAuth {
  // La session Firebase dure le temps de l'onglet, comme la session du tableau de bord.
  const pret = setPersistence(auth, browserSessionPersistence).catch(() => undefined);
  return creerAuth({
    async seConnecter(email, motDePasse) {
      await pret;
      return (await signInWithEmailAndPassword(auth, email, motDePasse)).user.uid;
    },
    async lireCompte(uid) {
      const d = await getDoc(doc(db, 'comptes', uid));
      return d.exists() ? d.data() : null;
    },
    seDeconnecter: () => signOut(auth),
  });
}
