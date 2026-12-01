import { createContext, useCallback, useContext, useReducer, useRef, type ReactNode } from 'react';
import { etatDemo, reducteur, type Action, type Etat } from './etat';

/** Reçoit chaque action après la mise à jour locale (écriture dans Firestore). */
export type Ecrivain = (a: Action) => void;

interface ContexteMagasin {
  etat: Etat;
  envoyer: (a: Action) => void;
  /** Branche (ou débranche avec null) l'écriture vers la base de données. */
  brancherEcriture: (e: Ecrivain | null) => void;
}

const Contexte = createContext<ContexteMagasin | null>(null);

/** Fournit l'état du tableau de bord à tous les écrans. */
export function Magasin({ children, initial }: { children: ReactNode; initial?: Etat }) {
  // useReducer associe un état à des actions : le réducteur calcule l'état suivant.
  const [etat, appliquer] = useReducer(reducteur, initial ?? etatDemo());
  const ecrivain = useRef<Ecrivain | null>(null);
  // L'écran voit le changement tout de suite ; la base confirme ensuite (ou le refuse).
  const envoyer = useCallback((a: Action) => {
    appliquer(a);
    ecrivain.current?.(a);
  }, []);
  const brancherEcriture = useCallback((e: Ecrivain | null) => {
    ecrivain.current = e;
  }, []);
  return <Contexte.Provider value={{ etat, envoyer, brancherEcriture }}>{children}</Contexte.Provider>;
}

// eslint-disable-next-line react-refresh/only-export-components
export function useMagasin() {
  const c = useContext(Contexte);
  if (!c) throw new Error('useMagasin doit être utilisé dans <Magasin>');
  return c;
}
