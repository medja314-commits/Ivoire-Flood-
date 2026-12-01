import { MapPin, Send } from 'lucide-react';
import { useState } from 'react';
import {
  aTransmettre,
  LIBELLE_SERVICE,
  LIBELLE_SUIVI,
  LIBELLE_TYPE,
  lienCarte,
  nomZone,
  resumer,
  serviceSuggere,
  SEUIL_CONFIRMATIONS,
  VALEURS,
  type Service,
  type Signalement,
  type TypeSignalement,
} from '../contrat';
import { useCompte } from '../auth/Session';
import { useMagasin } from '../donnees/Magasin';
import { formatDate } from '../donnees/regles';

type Filtre = 'en_attente' | 'a_transmettre' | 'transmis' | 'valide' | 'rejete';

const FILTRES: { filtre: Filtre; libelle: string; garde: (s: Signalement) => boolean }[] = [
  { filtre: 'en_attente', libelle: 'À valider', garde: (s) => s.statut === 'en_attente' },
  { filtre: 'a_transmettre', libelle: 'À transmettre', garde: aTransmettre },
  { filtre: 'transmis', libelle: 'Transmis', garde: (s) => s.statut === 'valide' && !!s.service },
  { filtre: 'valide', libelle: 'Autres validés', garde: (s) => s.statut === 'valide' && !s.service && !aTransmettre(s) },
  { filtre: 'rejete', libelle: 'Rejetés', garde: (s) => s.statut === 'rejete' },
];

const ICONE: Record<TypeSignalement, string> = { ouvrage: '🚧', repere: '📏', situation: '🌊', assistance: '🤝' };

/** Les demandes d'aide passent devant : des personnes attendent. */
const urgence = (s: Signalement) => (s.type === 'assistance' ? 0 : s.type === 'situation' ? 1 : 2);

/**
 * Modération et transmission (TR02, RM07, contrat §2.9) : rien n'apparaît
 * sur la carte publique avant d'être validé ici ; une fois validé, le
 * signalement est transmis au service qui le prendra en charge.
 * Le danger immédiat n'arrive jamais ici : l'habitant appelle le 180.
 */
export function Signalements() {
  const { etat } = useMagasin();
  const [filtre, setFiltre] = useState<Filtre>('en_attente');
  const garde = FILTRES.find((f) => f.filtre === filtre)!.garde;
  const liste = etat.signalements
    .filter(garde)
    .sort((a, b) => urgence(a) - urgence(b) || a.cree_le.localeCompare(b.cree_le));

  return (
    <>
      <h1>Signalements des habitants</h1>
      <p className="aide">
        Validez, puis transmettez au service qui doit agir. Rien n'apparaît sur la carte publique avant d'être validé.
      </p>
      <div className="puces" role="group" aria-label="Filtrer par étape">
        {FILTRES.map((f) => (
          <button key={f.filtre} className="puce" aria-pressed={filtre === f.filtre} onClick={() => setFiltre(f.filtre)}>
            {f.libelle} ({etat.signalements.filter(f.garde).length})
          </button>
        ))}
      </div>
      {liste.length === 0 ? (
        <p className="vide">Aucun signalement dans cette liste.</p>
      ) : (
        <div className="liste">
          {liste.map((s) => (
            <LigneSignalement key={s.id} s={s} />
          ))}
        </div>
      )}
    </>
  );
}

function LigneSignalement({ s }: { s: Signalement }) {
  const { envoyer } = useMagasin();
  const auteur = useCompte();
  const [service, setService] = useState<Service>(() => serviceSuggere(s));
  const fiable = s.confirmations >= SEUIL_CONFIRMATIONS;
  return (
    <article className="carte signalement" aria-label={`${LIBELLE_TYPE[s.type]} : ${resumer(s)}`}>
      <div className="infos">
        <div className="icone-type" aria-hidden>{ICONE[s.type]}</div>
        <div>
          <div className="titre-ligne">{LIBELLE_TYPE[s.type]} · {resumer(s)}</div>
          <div className="secondaire">
            {nomZone(s.zone_id)} · reçu le {formatDate(s.cree_le)}{s.photo ? ' · avec photo' : ''} ·{' '}
            <a href={lienCarte(s.position)} target="_blank" rel="noreferrer" className="lien-carte">
              <MapPin size={14} aria-hidden /> position
            </a>
          </div>
          <div className={fiable ? 'fiable' : 'a-verifier'}>
            {fiable
              ? `${s.confirmations} confirmations d'habitants : fiable`
              : `${s.confirmations} confirmation${s.confirmations > 1 ? 's' : ''} : à vérifier`}
          </div>
          {s.service && (
            <div className="secondaire">
              Transmis à {LIBELLE_SERVICE[s.service]}{s.transmis_le ? ` le ${formatDate(s.transmis_le)}` : ''}
            </div>
          )}
        </div>
      </div>
      {s.statut === 'en_attente' ? (
        <div className="actions">
          <button className="bouton rejeter" onClick={() => envoyer({ type: 'moderer', id: s.id, statut: 'rejete', auteur })}>
            ✕ Rejeter
          </button>
          <button className="bouton valider" onClick={() => envoyer({ type: 'moderer', id: s.id, statut: 'valide', auteur })}>
            ✓ Valider
          </button>
        </div>
      ) : aTransmettre(s) ? (
        <div className="actions">
          <select value={service} onChange={(e) => setService(e.target.value as Service)} aria-label="Service qui prend en charge">
            {VALEURS.service.map((x) => (
              <option key={x} value={x}>{LIBELLE_SERVICE[x]}</option>
            ))}
          </select>
          <button className="bouton valider" onClick={() => envoyer({ type: 'transmettre', id: s.id, service, auteur })}>
            <Send size={16} aria-hidden /> Transmettre
          </button>
        </div>
      ) : (
        <span className={`etiquette${s.suivi === 'resolu' ? ' etiquette-ok' : ''}`}>
          {s.suivi ? LIBELLE_SUIVI[s.suivi] : s.statut === 'valide' ? 'Validé' : s.statut === 'fusionne' ? 'Fusionné' : 'Rejeté'}
        </span>
      )}
    </article>
  );
}
