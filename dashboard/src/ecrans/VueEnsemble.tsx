import { CheckCircle2, Inbox, Megaphone, Timer } from 'lucide-react';
import { GraphiqueParJour, GraphiqueQuartiers } from '../composants/graphiques';
import { TableauSignalements } from '../composants/TableauSignalements';
import { Tuile } from '../composants/Tuile';
import { LIBELLE_NIVEAU } from '../contrat';
import { useMagasin } from '../donnees/Magasin';
import { estEnCours, formatDate } from '../donnees/regles';
import { formatDuree, indicateurs, parJour, parQuartier } from '../donnees/stats';

/** Vue d'ensemble (TR01) : les chiffres clés, l'évolution, et le détail en tableau. */
export function VueEnsemble() {
  const { etat } = useMagasin();
  const ind = indicateurs(etat.signalements);
  const vigilance = etat.vigilances.find((v) => estEnCours(v.debut, v.fin));

  return (
    <>
      <h1>Vue d'ensemble</h1>
      <p className="aide">La situation des quartiers suivis, mise à jour à chaque action.</p>

      <div className="tuiles">
        <Tuile
          icone={Inbox}
          libelle="À valider"
          valeur={ind.aValider}
          detail={ind.aValider === 0 ? 'Rien en attente' : 'Ouvrir la liste de modération'}
          accent="var(--orange)"
          lien="/signalements"
        />
        <Tuile icone={Megaphone} libelle="Reçus en 7 jours" valeur={ind.recus7j} detail="Tous types confondus" />
        <Tuile
          icone={CheckCircle2}
          libelle="Taux de validation"
          valeur={ind.tauxValidation === null ? '—' : `${ind.tauxValidation} %`}
          detail="Des signalements traités"
          accent="var(--calme)"
        />
        <Tuile
          icone={Timer}
          libelle="Délai moyen de traitement"
          valeur={ind.delaiMoyenH === null ? '—' : formatDuree(ind.delaiMoyenH)}
          detail="Entre réception et décision"
        />
      </div>

      <div className={`bandeau-vigilance ${vigilance ? vigilance.niveau : 'aucune'}`}>
        {vigilance ? (
          <>
            <strong>Vigilance {LIBELLE_NIVEAU[vigilance.niveau].toLowerCase()} en cours</strong> · {vigilance.zones.join(', ')} ·
            jusqu'au {formatDate(vigilance.fin)} · bulletin {vigilance.reference_bulletin}
          </>
        ) : (
          <>Aucune vigilance en cours.</>
        )}
      </div>

      <div className="grille-graphiques">
        <GraphiqueParJour donnees={parJour(etat.signalements)} />
        <GraphiqueQuartiers donnees={parQuartier(etat.signalements)} />
      </div>

      <TableauSignalements signalements={etat.signalements} />
    </>
  );
}
