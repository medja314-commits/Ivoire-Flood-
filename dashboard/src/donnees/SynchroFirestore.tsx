import { useEffect, useState } from 'react';
import { useSession } from '../auth/Session';
import type { ServicesFirebase } from '../firebase';
import { useMagasin } from './Magasin';
import { CONTENUS_SYNCHRONISES, ecouterBrouillons, ecouterContenus, ecouterSignalements, ecouterVigilances, ecrire } from './synchro';

/**
 * Relie le tableau de bord à Firestore quand le compte vient de la vraie
 * connexion (il porte un uid) : les signalements arrivent en direct, et la
 * validation, la transmission et le suivi sont écrits dans la base. En mode
 * démonstration (boutons de développement, tests), rien ne change.
 */
export function SynchroFirestore({ services }: { services: ServicesFirebase | null }) {
  const { compte, deconnecter } = useSession();
  const { envoyer, brancherEcriture } = useMagasin();
  // Erreur de lecture : effacée dès que les données reviennent.
  const [erreur, setErreur] = useState<string | null>(null);
  // Erreur d'écriture : reste affichée jusqu'à ce qu'on la ferme. Firestore
  // annule l'action à l'écran, ce qui renvoie aussitôt des données : sans
  // cela, le message disparaîtrait avant d'être lu.
  const [refus, setRefus] = useState<string | null>(null);
  const uid = compte?.uid;

  useEffect(() => {
    if (!services || !compte || !uid) return;
    let arreter: (() => void) | null = null;
    let fini = false;
    const { auth, db } = services;

    // La session Firebase est restaurée de façon asynchrone après un rechargement.
    auth.authStateReady().then(() => {
      if (fini) return;
      if (auth.currentUser?.uid !== uid) {
        // Session Firebase expirée : on repasse par l'écran de connexion.
        deconnecter();
        return;
      }
      const arretSignalements = ecouterSignalements(
        db,
        compte,
        (signalements) => {
          setErreur(null);
          envoyer({ type: 'chargerSignalements', signalements });
        },
        setErreur,
      );
      const arretVigilances = ecouterVigilances(db, (vigilances) => envoyer({ type: 'chargerVigilances', vigilances }), setErreur);
      const arretsContenus = CONTENUS_SYNCHRONISES.map((c) =>
        ecouterContenus(db, c, (elements) => envoyer({ type: 'chargerContenus', collection: c, elements }), setErreur),
      );
      // Brouillons de l'agent IA : lisibles par l'administrateur seul.
      const arretBrouillons =
        compte.role === 'administrateur'
          ? ecouterBrouillons(db, (brouillons) => envoyer({ type: 'chargerBrouillons', brouillons }), setErreur)
          : () => undefined;
      arreter = () => {
        arretSignalements();
        arretVigilances();
        arretBrouillons();
        arretsContenus.forEach((f) => f());
      };
    });

    brancherEcriture((a) => {
      ecrire(db, a).catch((e: { code?: string; message?: string }) => {
        console.error(`Écriture refusée (${a.type})`, e.code, e.message);
        setRefus(
          (e.code === 'permission-denied'
            ? 'La base a refusé cette action : elle a été annulée.'
            : 'Action non enregistrée : la connexion à la base est coupée.') + ` (${a.type} · ${e.code ?? 'erreur'})`,
        );
      });
    });

    return () => {
      fini = true;
      arreter?.();
      brancherEcriture(null);
    };
    // compte change d'objet à chaque rendu de session ; uid et rôle suffisent.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [services, uid, compte?.role, compte?.service]);

  if (!services || !uid) return null;
  const message = refus ?? erreur;
  return (
    <div className={`bandeau-synchro${message ? ' erreur' : ''}`} role={message ? 'alert' : 'status'}>
      {message ?? 'Base FloodCi connectée : signalements, vigilances, zones, consignes et numéros en direct. Abris, ouvrages, capteurs et journal : encore en démonstration.'}
      {refus && (
        <button type="button" className="fermer-bandeau" onClick={() => setRefus(null)}>
          Fermer
        </button>
      )}
    </div>
  );
}
