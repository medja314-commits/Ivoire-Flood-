/**
 * Comptes et connexion.
 *
 * Aucun compte ni mot de passe n'est défini ici : la vérification sera faite
 * par la base de données (travail d'Eliezer). Il suffira de fournir un
 * `ServiceAuth` à l'application (voir `App` et le README) ; l'écran de
 * connexion, la session, les rôles et le journal ne changeront pas.
 * Les droits devront aussi être contrôlés côté serveur (ENF05).
 */

import type { Ouvrage, Service, Signalement } from '../contrat';

/**
 * Rôles du cahier des charges (TR05, TR06) et, depuis le contrat 0.2,
 * les services partenaires (pompiers, protection civile…) qui reçoivent
 * les demandes validées.
 */
export type Role = 'administrateur' | 'moderateur' | 'agent_collectivite' | 'gestionnaire_site' | 'service_partenaire';

export interface Compte {
  pseudo: string;
  nom: string;
  role: Role;
  /** Service du compte : seulement pour le rôle service_partenaire. */
  service?: Service;
  /** Périmètre d'un agent de collectivité : codes des quartiers de sa commune (TR06). */
  zones?: string[];
  /** Site d'abri géré par un gestionnaire de site (TR06). */
  site_id?: string;
  /** Identifiant Firebase : présent seulement quand on est connecté à la vraie base. */
  uid?: string;
}

export const LIBELLE_ROLE: Record<Role, string> = {
  administrateur: 'Administrateur',
  moderateur: 'Modérateur',
  agent_collectivite: 'Agent de collectivité',
  gestionnaire_site: 'Gestionnaire de site',
  service_partenaire: 'Service partenaire',
};

/**
 * Ce que la base de données doit fournir.
 * `connecter` renvoie le compte si le pseudo et le mot de passe sont corrects,
 * `null` sinon. Elle lève `ConnexionIndisponible` si le serveur ne répond pas.
 */
export interface ServiceAuth {
  connecter(pseudo: string, motDePasse: string): Promise<Compte | null>;
  /** Ferme la session côté serveur (Firebase), si le service en a une. */
  deconnecter?(): Promise<void>;
  /** Ce que la personne saisit pour se connecter : un pseudo (par défaut) ou un e-mail. */
  identifiant?: 'pseudo' | 'email';
}

export class ConnexionIndisponible extends Error {
  constructor(message = 'La connexion n’est pas encore reliée à la base de données.') {
    super(message);
  }
}

/** En attendant la base de données : aucune connexion possible. */
export const authNonReliee: ServiceAuth = {
  connecter: async () => {
    throw new ConnexionIndisponible();
  },
};

/** Droits par rôle : seul un administrateur publie une vigilance (RM03, test T27). */
export const peutPublierVigilance = (c: Compte) => c.role === 'administrateur';

/** Valider et transmettre à un service : administrateur ou modérateur (§2.9). */
export const peutModerer = (c: Compte) => c.role === 'administrateur' || c.role === 'moderateur';

/** Un service ne fait avancer que les demandes qui lui ont été transmises. */
export const peutSuivre = (c: Compte, s: Signalement) =>
  c.role === 'service_partenaire' && !!c.service && s.service === c.service && s.statut === 'valide';

/** Un agent de collectivité ne fait curer que les ouvrages de sa commune (TR06, T27). */
export const peutCurer = (c: Compte, o: Ouvrage) =>
  c.role === 'administrateur' || (c.role === 'agent_collectivite' && !!c.zones?.includes(o.zone_id));

/** Un gestionnaire de site ne modifie que son site (TR06, T27). */
export const peutModifierAbri = (c: Compte, abriId: string) =>
  c.role === 'administrateur' || (c.role === 'gestionnaire_site' && c.site_id === abriId);

/** Page d'arrivée de chaque rôle. */
export function accueil(c: Compte): string {
  switch (c.role) {
    case 'service_partenaire':
      return '/demandes';
    case 'agent_collectivite':
      return '/ouvrages';
    case 'gestionnaire_site':
      return '/abris';
    default:
      return '/apercu';
  }
}
