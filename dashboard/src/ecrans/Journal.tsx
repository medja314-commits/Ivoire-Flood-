import { useMagasin } from '../donnees/Magasin';
import { formatDate } from '../donnees/regles';

/** Journal des actions (RM07, TR05) : qui a fait quoi, et quand. */
export function Journal() {
  const { etat } = useMagasin();
  return (
    <>
      <h1>Journal des actions</h1>
      <p className="aide">Chaque publication, validation ou rejet est enregistré avec son auteur et son heure.</p>
      {etat.journal.length === 0 ? (
        <p className="vide">Aucune action pour l'instant.</p>
      ) : (
        <div className="liste">
          {etat.journal.map((e) => (
            <div key={e.id} className="carte journal-ligne">
              <div>
                <div className="titre-ligne">{e.action}</div>
                <div className="secondaire">{e.detail}</div>
              </div>
              <div className="secondaire" style={{ textAlign: 'right' }}>
                {formatDate(e.date)}<br />{e.auteur_nom}
              </div>
            </div>
          ))}
        </div>
      )}
    </>
  );
}
