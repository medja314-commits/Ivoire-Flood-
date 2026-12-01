import { createContext, useCallback, useContext, useRef, useState, type ReactNode } from 'react';
import { useMagasin } from '../donnees/Magasin';
import { authNonReliee, ConnexionIndisponible, LIBELLE_ROLE, type Compte, type Role, type ServiceAuth } from './comptes';

const CLE = 'floodci.session';
const ESSAIS_MAX = 5;
const BLOCAGE_MS = 30_000;

type Resultat = { ok: true } | { ok: false; message: string };

interface ContexteSession {
  compte: Compte | null;
  connecter: (pseudo: string, motDePasse: string) => Promise<Resultat>;
  deconnecter: () => void;
  /** Ce que l'écran de connexion demande : pseudo ou e-mail. */
  identifiant: 'pseudo' | 'email';
  /** Vrai quand une vraie connexion (base de données) est branchée. */
  relie: boolean;
  /** Entrée sans mot de passe, pour développer en attendant la base (npm run dev seulement). */
  entrerModeDev: ((role: Role) => void) | null;
}

const Contexte = createContext<ContexteSession | null>(null);

/** Le compte (jamais le mot de passe) est gardé le temps de l'onglet. */
function lireSession(): Compte | null {
  try {
    const brut = sessionStorage.getItem(CLE);
    return brut ? (JSON.parse(brut) as Compte) : null;
  } catch {
    return null;
  }
}

function ecrireSession(c: Compte | null) {
  try {
    if (c) sessionStorage.setItem(CLE, JSON.stringify(c));
    else sessionStorage.removeItem(CLE);
  } catch {
    // Stockage indisponible (navigation privée) : la session reste en mémoire.
  }
}

export function Session({ children, service = authNonReliee }: { children: ReactNode; service?: ServiceAuth }) {
  const { envoyer } = useMagasin();
  const [compte, setCompte] = useState<Compte | null>(lireSession);
  const echecs = useRef(0);
  const bloqueJusqua = useRef(0);
  const identifiant = service.identifiant ?? 'pseudo';
  const mot = identifiant === 'email' ? 'e-mail' : 'pseudo';

  const ouvrir = useCallback(
    (c: Compte, action: string) => {
      ecrireSession(c);
      setCompte(c);
      envoyer({ type: 'journaliser', action, detail: `Compte « ${c.pseudo} »`, auteur: c });
    },
    [envoyer],
  );

  const entrerModeDev = useCallback(
    (role: Role) => {
      // Test direct sur import.meta.env.DEV : le compilateur retire ce code de la production.
      if (!import.meta.env.DEV) return;
      // Un service partenaire de démonstration : les sapeurs-pompiers.
      // Périmètres de démonstration : pompiers, commune de Yopougon, école de Gesco.
      const service = role === 'service_partenaire' ? ('gspm' as const) : undefined;
      const zones = role === 'agent_collectivite' ? ['gesco', 'niangon'] : undefined;
      const site_id = role === 'gestionnaire_site' ? 'a1' : undefined;
      ouvrir({ pseudo: `dev-${role}`, nom: `${LIBELLE_ROLE[role]} (développement)`, role, service, zones, site_id }, 'Connexion (mode développement)');
    },
    [ouvrir],
  );

  const connecter = useCallback(
    async (pseudo: string, motDePasse: string): Promise<Resultat> => {
      const reste = bloqueJusqua.current - Date.now();
      if (reste > 0) {
        return { ok: false, message: `Trop d'essais. Réessayez dans ${Math.ceil(reste / 1000)} s.` };
      }
      if (!pseudo.trim() || !motDePasse) return { ok: false, message: `Saisissez votre ${mot} et votre mot de passe.` };
      let c: Compte | null;
      try {
        c = await service.connecter(pseudo.trim(), motDePasse);
      } catch (e) {
        if (e instanceof ConnexionIndisponible) return { ok: false, message: e.message };
        return { ok: false, message: 'Le serveur ne répond pas. Réessayez dans un instant.' };
      }
      if (!c) {
        echecs.current++;
        if (echecs.current >= ESSAIS_MAX) {
          echecs.current = 0;
          bloqueJusqua.current = Date.now() + BLOCAGE_MS;
          return { ok: false, message: 'Trop d\'essais. Réessayez dans 30 s.' };
        }
        // Message volontairement vague : on ne dit pas si c'est le pseudo ou le mot de passe.
        return { ok: false, message: `${identifiant === 'email' ? 'E-mail' : 'Pseudo'} ou mot de passe incorrect.` };
      }
      echecs.current = 0;
      ouvrir(c, 'Connexion');
      return { ok: true };
    },
    [service, ouvrir, mot, identifiant],
  );

  const deconnecter = useCallback(() => {
    if (compte) envoyer({ type: 'journaliser', action: 'Déconnexion', detail: `Compte « ${compte.pseudo} »`, auteur: compte });
    ecrireSession(null);
    setCompte(null);
    service.deconnecter?.().catch(() => undefined);
  }, [compte, envoyer, service]);

  return (
    <Contexte.Provider
      value={{
        compte,
        connecter,
        deconnecter,
        identifiant,
        relie: service !== authNonReliee,
        entrerModeDev: import.meta.env.DEV ? entrerModeDev : null,
      }}
    >
      {children}
    </Contexte.Provider>
  );
}

// eslint-disable-next-line react-refresh/only-export-components
export function useSession() {
  const c = useContext(Contexte);
  if (!c) throw new Error('useSession doit être utilisé dans <Session>');
  return c;
}

/** Le compte connecté, pour les pages protégées (toujours présent derrière la garde). */
// eslint-disable-next-line react-refresh/only-export-components
export function useCompte(): Compte {
  const { compte } = useSession();
  if (!compte) throw new Error('Aucun compte connecté');
  return compte;
}
