import { MapPin } from 'lucide-react';
import { useState } from 'react';
import { LIBELLE_SERVICE, LIBELLE_SUIVI, LIBELLE_TYPE, lienCarte, nomZone, resumer, SUIVI_SUIVANT, type Signalement, type Suivi } from '../contrat';
import { useCompte } from '../auth/Session';
import { useMagasin } from '../donnees/Magasin';
import { formatDate } from '../donnees/regles';

const FILTRES: { suivi: Suivi; libelle: string }[] = [
  { suivi: 'transmis', libelle: 'Nouvelles' },
  { suivi: 'pris_en_charge', libelle: 'En cours' },
  { suivi: 'resolu', libelle: 'Résolues' },
];

const BOUTON: Record<Suivi, string> = { transmis: '', pris_en_charge: 'Prendre en charge', resolu: 'Marquer résolue' };

/**
 * Espace d'un service partenaire (pompiers, protection civile, mairie…) :
 * seulement les demandes validées qui lui ont été transmises (contrat §2.9).
 * Chaque étape est visible par l'habitant dans l'app.
 */
export function Demandes() {
  const { etat } = useMagasin();
  const compte = useCompte();
  const [filtre, setFiltre] = useState<Suivi>('transmis');
  const miennes = etat.signalements.filter((s) => s.statut === 'valide' && !!compte.service && s.service === compte.service);
  const liste = miennes
    .filter((s) => s.suivi === filtre)
    .sort((a, b) => (a.transmis_le ?? '').localeCompare(b.transmis_le ?? ''));

  return (
    <>
      <h1>Demandes reçues</h1>
      <p className="aide">
        {compte.service ? LIBELLE_SERVICE[compte.service] : 'Service'} · demandes vérifiées par la modération. Indiquez quand
        vous les prenez en charge : l'habitant le voit dans son application.
      </p>
      <div className="puces" role="group" aria-label="Filtrer par suivi">
        {FILTRES.map((f) => (
          <button key={f.suivi} className="puce" aria-pressed={filtre === f.suivi} onClick={() => setFiltre(f.suivi)}>
            {f.libelle} ({miennes.filter((s) => s.suivi === f.suivi).length})
          </button>
        ))}
      </div>
      {liste.length === 0 ? (
        <p className="vide">Aucune demande dans cette liste.</p>
      ) : (
        <div className="liste">
          {liste.map((s) => (
            <LigneDemande key={s.id} s={s} />
          ))}
        </div>
      )}
    </>
  );
}

function LigneDemande({ s }: { s: Signalement }) {
  const { envoyer } = useMagasin();
  const auteur = useCompte();
  const suivant = s.suivi ? SUIVI_SUIVANT[s.suivi] : null;
  return (
    <article className="carte signalement" aria-label={`${LIBELLE_TYPE[s.type]} : ${resumer(s)}`}>
      <div className="infos">
        <div>
          <div className="titre-ligne">{LIBELLE_TYPE[s.type]} · {resumer(s)}</div>
          <div className="secondaire">
            {nomZone(s.zone_id)} · signalé le {formatDate(s.cree_le)}
            {s.transmis_le ? ` · transmis le ${formatDate(s.transmis_le)}` : ''}
          </div>
          <a href={lienCarte(s.position)} target="_blank" rel="noreferrer" className="lien-carte">
            <MapPin size={14} aria-hidden /> Voir la position ({s.position.latitude.toFixed(5)}, {s.position.longitude.toFixed(5)})
          </a>
        </div>
      </div>
      {suivant ? (
        <button className="bouton valider" onClick={() => envoyer({ type: 'suivre', id: s.id, suivi: suivant, auteur })}>
          {BOUTON[suivant]}
        </button>
      ) : (
        <span className="etiquette etiquette-ok">{s.suivi ? LIBELLE_SUIVI[s.suivi] : ''}</span>
      )}
    </article>
  );
}
