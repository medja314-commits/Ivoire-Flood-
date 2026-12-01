import { Camera, Check, Download, MapPin, RotateCcw, Send } from 'lucide-react';
import { useMemo, useState, type FormEvent } from 'react';
import { lienCarte, nomZone, type Ouvrage } from '../contrat';
import { peutCurer, peutModerer, peutPublierVigilance } from '../auth/comptes';
import { useCompte } from '../auth/Session';
import { useMagasin } from '../donnees/Magasin';
import {
  classer,
  ETAT_OUVRAGE as ETAT,
  lignesCsv,
  STATUT_TRAITEMENT as STATUT,
  TYPE_OUVRAGE as TYPE,
  LIBELLE_CRITERE,
  ORDRE_CRITERES,
  PONDERATIONS_PROPOSEES,
  ponderationsValides,
  telechargerCsv,
  versCsv,
  type Ponderations,
} from '../donnees/ouvrages';
import { formatDate } from '../donnees/regles';

/**
 * Mode veille du tableau de bord (TR01) : les ouvrages à curer, classés par
 * un score aux critères et poids visibles (D14), exportables en CSV.
 */
export function Ouvrages() {
  const { etat } = useMagasin();
  const compte = useCompte();
  // Un agent de collectivité ne voit que les ouvrages de sa commune (TR06).
  const agent = compte.role === 'agent_collectivite';
  const perimetre = useMemo(
    () => (agent ? etat.ouvrages.filter((o) => compte.zones?.includes(o.zone_id)) : etat.ouvrages),
    [agent, etat.ouvrages, compte.zones],
  );
  const classement = useMemo(
    () => classer(perimetre, etat.signalements, etat.ponderations),
    [perimetre, etat.signalements, etat.ponderations],
  );
  const aVerifier = perimetre.filter((o) => o.statut_traitement === 'cure');

  return (
    <>
      <h1>{agent ? 'Ouvrages de ma commune' : 'Ouvrages à curer'}</h1>
      <p className="aide">
        {agent
          ? 'Les ouvrages transmis par la modération : faites-les curer, puis marquez-les « curés » avec une photo après travaux.'
          : 'Mode veille : les caniveaux à traiter en premier, avant la prochaine pluie. Le score additionne quatre critères ; leurs poids sont affichés ci-dessous.'}
      </p>
      <Ponderer modifiable={peutPublierVigilance(compte)} />
      <section className="carte" aria-labelledby="titre-classement" style={{ marginTop: 20 }}>
        <div className="graphique-tete">
          <div>
            <h2 id="titre-classement">Classement</h2>
            <p className="secondaire">
              {classement.length} ouvrage{classement.length > 1 ? 's' : ''} signalé{classement.length > 1 ? 's' : ''} ou transmis
            </p>
          </div>
          <button
            className="bouton valider"
            onClick={() => telechargerCsv(`ouvrages-a-curer-${new Date().toISOString().slice(0, 10)}.csv`, versCsv(lignesCsv(classement, etat.ponderations)))}
          >
            <Download size={16} aria-hidden /> Exporter en CSV
          </button>
        </div>
        <div className="defilement">
          <table className="tableau">
            <thead>
              <tr>
                <th scope="col" className="nombre">Rang</th>
                <th scope="col">Ouvrage</th>
                <th scope="col">Quartier</th>
                <th scope="col">État</th>
                <th scope="col">Statut</th>
                <th scope="col">Détail du score</th>
                <th scope="col" className="nombre">Score</th>
                <th scope="col">Action</th>
              </tr>
            </thead>
            <tbody>
              {classement.map((l) => (
                <tr key={l.ouvrage.id}>
                  <td className="nombre">{l.rang}</td>
                  <th scope="row">
                    {l.ouvrage.nom}
                    <div className="secondaire petit">
                      {TYPE[l.ouvrage.type]} · {l.ouvrage.confirmations} confirmation{l.ouvrage.confirmations > 1 ? 's' : ''} ·{' '}
                      curé {l.ouvrage.date_dernier_curage ? `le ${formatDate(l.ouvrage.date_dernier_curage).split(' à ')[0]}` : 'jamais'} ·{' '}
                      <a href={lienCarte(l.ouvrage.position)} target="_blank" rel="noreferrer" className="lien-carte">
                        <MapPin size={12} aria-hidden /> position
                      </a>
                    </div>
                  </th>
                  <td>{nomZone(l.ouvrage.zone_id)}</td>
                  <td>{ETAT[l.ouvrage.etat]}</td>
                  <td>{STATUT[l.ouvrage.statut_traitement]}</td>
                  <td className="detail-score">
                    {ORDRE_CRITERES.map((k) => (
                      <span key={k} title={LIBELLE_CRITERE[k].explication}>
                        {LIBELLE_CRITERE[k].titre} {l.points[k]}
                      </span>
                    ))}
                  </td>
                  <td className="nombre"><strong>{l.score}</strong></td>
                  <td><ActionOuvrage o={l.ouvrage} /></td>
                </tr>
              ))}
              {classement.length === 0 && (
                <tr><td colSpan={8} className="vide">Aucun ouvrage à curer.</td></tr>
              )}
            </tbody>
          </table>
        </div>
      </section>
      {aVerifier.length > 0 && (
        <section className="carte" aria-labelledby="titre-verifier" style={{ marginTop: 20 }}>
          <h2 id="titre-verifier">Curés, en attente de vérification</h2>
          <p className="secondaire">La modération vérifie sur place ou par la photo, et les habitants le confirment dans l'app.</p>
          <div className="liste">
            {aVerifier.map((o) => {
              const derniere = etat.historiqueOuvrages[o.id]?.at(-1);
              return (
                <div key={o.id} className="journal-ligne">
                  <span>
                    <strong>{o.nom}</strong> · {nomZone(o.zone_id)}
                    {o.date_dernier_curage && ` · curé le ${formatDate(o.date_dernier_curage)}`}
                    {derniere?.photo && <span className="secondaire"> · photo après travaux jointe</span>}
                  </span>
                  <ActionOuvrage o={o} />
                </div>
              );
            })}
          </div>
        </section>
      )}
    </>
  );
}

/** Le bouton de l'étape suivante, seulement pour qui a le droit de la franchir (PR03, TR06). */
function ActionOuvrage({ o }: { o: Ouvrage }) {
  const { envoyer } = useMagasin();
  const auteur = useCompte();
  const [photo, setPhoto] = useState<string | null>(null);
  if (o.statut_traitement === 'signale' && peutModerer(auteur)) {
    return (
      <button className="puce" onClick={() => envoyer({ type: 'traiterOuvrage', id: o.id, statut: 'transmis', auteur })}>
        <Send size={14} aria-hidden /> Transmettre à la mairie
      </button>
    );
  }
  if (o.statut_traitement === 'transmis' && peutCurer(auteur, o)) {
    return (
      <span className="actions">
        <label className="puce" title="Photo après travaux (facultative)">
          <Camera size={14} aria-hidden /> {photo ? 'Photo prête' : 'Photo après'}
          <input
            type="file"
            accept="image/*"
            className="visuellement-cache"
            aria-label={`Photo après travaux : ${o.nom}`}
            onChange={(e) => {
              const f = e.target.files?.[0];
              // En démonstration la photo reste dans le navigateur ; avec Firebase elle ira dans Storage.
              if (f) setPhoto(URL.createObjectURL(f));
            }}
          />
        </label>
        <button className="bouton valider" onClick={() => envoyer({ type: 'traiterOuvrage', id: o.id, statut: 'cure', photo, auteur })}>
          <Check size={14} aria-hidden /> Marquer curé
        </button>
      </span>
    );
  }
  if (o.statut_traitement === 'cure' && peutModerer(auteur)) {
    return (
      <button className="puce" onClick={() => envoyer({ type: 'traiterOuvrage', id: o.id, statut: 'verifie', auteur })}>
        <Check size={14} aria-hidden /> Confirmer la vérification
      </button>
    );
  }
  return <span className="secondaire petit">{o.statut_traitement === 'transmis' ? 'Chez la mairie' : '—'}</span>;
}

/** Les quatre poids : modifiables par l'administrateur, lisibles par tous. */
function Ponderer({ modifiable }: { modifiable: boolean }) {
  const { etat, envoyer } = useMagasin();
  const auteur = useCompte();
  const [saisie, setSaisie] = useState<Record<string, string>>(() =>
    Object.fromEntries(ORDRE_CRITERES.map((k) => [k, String(etat.ponderations[k])])),
  );
  const [message, setMessage] = useState<string | null>(null);
  const proposition = Object.fromEntries(ORDRE_CRITERES.map((k) => [k, Number(saisie[k])])) as Ponderations;
  const valide = ponderationsValides(proposition) && ORDRE_CRITERES.every((k) => saisie[k].trim() !== '');

  function appliquer(e: FormEvent) {
    e.preventDefault();
    if (!valide) return;
    envoyer({ type: 'ponderer', ponderations: proposition, auteur });
    setMessage('Pondérations appliquées : le classement est recalculé.');
  }

  function retablir() {
    setSaisie(Object.fromEntries(ORDRE_CRITERES.map((k) => [k, String(PONDERATIONS_PROPOSEES[k])])));
    setMessage(null);
  }

  return (
    <form className="carte" onSubmit={appliquer} aria-labelledby="titre-poids">
      <h2 id="titre-poids">Pondérations du score</h2>
      <p className="secondaire">
        Proposition de départ (décision D14 à valider).{' '}
        {modifiable ? 'Chaque modification est inscrite au journal.' : 'Seul un administrateur peut les modifier.'}
      </p>
      <div className="grille-poids">
        {ORDRE_CRITERES.map((k) => (
          <label key={k} className="champ">
            <span className="libelle">{LIBELLE_CRITERE[k].titre}</span>
            <input
              type="number"
              min={0}
              max={100}
              value={saisie[k]}
              disabled={!modifiable}
              onChange={(e) => { setSaisie({ ...saisie, [k]: e.target.value }); setMessage(null); }}
            />
            <small>{LIBELLE_CRITERE[k].explication}</small>
          </label>
        ))}
      </div>
      {modifiable && (
        <>
          {!valide && <p className="erreurs" role="alert">Chaque poids doit être un nombre de 0 à 100.</p>}
          {message && <p className="confirmation" role="status">{message}</p>}
          <div className="actions">
            <button type="button" className="bouton rejeter" onClick={retablir}>
              <RotateCcw size={16} aria-hidden /> Valeurs proposées
            </button>
            <button type="submit" className="bouton valider" disabled={!valide}>Appliquer</button>
          </div>
        </>
      )}
    </form>
  );
}
