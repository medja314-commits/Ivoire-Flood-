import 'leaflet/dist/leaflet.css';
import { AlertTriangle, Home, Inbox, Waves } from 'lucide-react';
import { useMemo } from 'react';
import { CircleMarker, MapContainer, TileLayer, Tooltip } from 'react-leaflet';
import { Link } from 'react-router-dom';
import { LIBELLE_TYPE, nomZone, resumer, type Signalement } from '../contrat';
import { COULEUR_TYPE } from '../composants/couleurs';
import { Tuile } from '../composants/Tuile';
import { AVANCE_EPISODE_H, episodeEnCours, gravite, observationsEpisode, pointsASurveiller, secteurs } from '../donnees/crise';
import { useMagasin } from '../donnees/Magasin';
import { LIBELLE_CRITERE, ORDRE_CRITERES } from '../donnees/ouvrages';
import { formatDate } from '../donnees/regles';

const LIBELLE_SITUATION = { eau_rue: 'eau dans la rue', eau_maison: 'eau dans les maisons', route_coupee: 'route coupée', debordement: 'débordement', glissement: 'glissement' } as const;
const CENTRE_ABIDJAN: [number, number] = [5.36, -4.03];

/**
 * Mode crise du tableau de bord (TR01, GE07, GE08) : la carte des
 * observations de l'épisode en cours, les secteurs prioritaires, les demandes,
 * les abris et les points à surveiller. Hors épisode, rien ne s'affiche :
 * les observations expirent à la clôture (RM12, T14).
 */
export function Crise() {
  const { etat } = useMagasin();
  const ep = episodeEnCours(etat.vigilances, etat.zones);
  const observations = useMemo(() => observationsEpisode(etat.signalements, ep), [etat.signalements, ep]);
  const classement = secteurs(observations);
  const points = pointsASurveiller(etat.ouvrages, etat.signalements, etat.ponderations, ep);
  const demandesOuvertes = observations.filter((s) => s.type === 'assistance' && s.suivi !== 'resolu').length;
  const abrisOuverts = etat.abris.filter((a) => a.ouvert);
  const places = abrisOuverts.reduce((n, a) => n + a.capacite - a.occupation, 0);

  if (!ep) {
    return (
      <>
        <h1>Situation de crise</h1>
        <div className="carte">
          <h2>Aucun épisode en cours</h2>
          <p className="secondaire">
            Le mode crise s'ouvre avec la publication d'une vigilance SODEXAM et se ferme à sa fin. En attendant, le
            tableau de bord est en mode veille : <Link to="/ouvrages">ouvrages à curer</Link>.
          </p>
        </div>
      </>
    );
  }

  return (
    <>
      <h1>Situation de crise</h1>
      <p className="aide">
        Épisode en cours depuis le {formatDate(ep.debut)} jusqu'au {formatDate(ep.fin)} · {ep.communes.join(', ')}. Observations
        reçues partout depuis {AVANCE_EPISODE_H} h avant la vigilance ; elles disparaissent à la clôture.
      </p>

      <div className="tuiles">
        <Tuile icone={Waves} libelle="Observations" valeur={observations.length - observations.filter((s) => s.type === 'assistance').length} detail={`${classement.length} quartier(s) touché(s)`} accent="var(--orange)" />
        <Tuile icone={Inbox} libelle="Demandes en cours" valeur={demandesOuvertes} detail="Non résolues" lien="/signalements" accent="var(--urgence)" />
        <Tuile icone={Home} libelle="Abris ouverts" valeur={abrisOuverts.length} detail={`${places} places libres`} lien="/abris" accent="var(--calme)" />
        <Tuile icone={AlertTriangle} libelle="Points à surveiller" valeur={points.length} detail="Ouvrages obstrués en zone de vigilance" />
      </div>

      <section className="carte" aria-labelledby="titre-carte-crise">
        <h2 id="titre-carte-crise">Carte des observations</h2>
        <p className="secondaire">
          <span className="pastille-serie" style={{ background: COULEUR_TYPE.situation }} aria-hidden /> Situation ·{' '}
          <span className="pastille-serie" style={{ background: COULEUR_TYPE.assistance }} aria-hidden /> Demande d'aide · plus
          le cercle est grand, plus c'est grave. Le détail est dans le tableau ci-dessous.
        </p>
        <CarteObservations observations={observations} />
      </section>

      <section className="carte" aria-labelledby="titre-secteurs" style={{ marginTop: 20 }}>
        <h2 id="titre-secteurs">Secteurs prioritaires</h2>
        <div className="defilement">
          <table className="tableau">
            <thead>
              <tr>
                <th scope="col" className="nombre">Rang</th>
                <th scope="col">Quartier</th>
                <th scope="col">Observations</th>
                <th scope="col">Eau jusqu'à</th>
                <th scope="col" className="nombre">Demandes</th>
                <th scope="col" className="nombre">Gravité</th>
              </tr>
            </thead>
            <tbody>
              {classement.map((s) => (
                <tr key={s.zone_id}>
                  <td className="nombre">{s.rang}</td>
                  <th scope="row">
                    {nomZone(s.zone_id)}
                    {!ep.zones.includes(s.zone_id) && <div className="secondaire petit">hors zone de vigilance</div>}
                  </th>
                  <td className="detail-score">
                    {Object.entries(s.parType).map(([t, n]) => (
                      <span key={t}>{n} {LIBELLE_SITUATION[t as keyof typeof LIBELLE_SITUATION]}</span>
                    ))}
                    {s.observations === 0 && '—'}
                  </td>
                  <td>{s.hauteurMax ?? '—'}</td>
                  <td className="nombre">{s.demandes}</td>
                  <td className="nombre"><strong>{s.score}</strong></td>
                </tr>
              ))}
              {classement.length === 0 && (
                <tr><td colSpan={6} className="vide">Aucune observation depuis le début de l'épisode.</td></tr>
              )}
            </tbody>
          </table>
        </div>
      </section>

      <section className="carte" aria-labelledby="titre-points" style={{ marginTop: 20 }}>
        <h2 id="titre-points">Points à surveiller</h2>
        <p className="secondaire">
          Liste produite automatiquement : ouvrages obstrués des quartiers en vigilance, classés par le score de priorisation.
        </p>
        <div className="liste">
          {points.length === 0 && <p className="secondaire">Aucun ouvrage obstrué dans les quartiers en vigilance.</p>}
          {points.map((p) => (
            <div key={p.ouvrage.id} className="journal-ligne">
              <span>
                <strong>{p.rang}. {p.ouvrage.nom}</strong> · {nomZone(p.ouvrage.zone_id)}
                <div className="detail-score">
                  {ORDRE_CRITERES.filter((k) => p.points[k] > 0).map((k) => (
                    <span key={k}>{LIBELLE_CRITERE[k].titre} {p.points[k]}</span>
                  ))}
                </div>
              </span>
              <strong>{p.score}</strong>
            </div>
          ))}
        </div>
      </section>
    </>
  );
}

function CarteObservations({ observations }: { observations: Signalement[] }) {
  return (
    <div className="carte-crise">
      <MapContainer center={CENTRE_ABIDJAN} zoom={12} scrollWheelZoom={false} style={{ height: '100%', width: '100%' }}>
        <TileLayer
          url="https://tile.openstreetmap.org/{z}/{x}/{y}.png"
          attribution='&copy; les contributeurs d&apos;<a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'
        />
        {observations.map((s) => (
          <CircleMarker
            key={s.id}
            center={[s.position.latitude, s.position.longitude]}
            radius={6 + gravite(s) * 1.5}
            pathOptions={{ color: 'white', weight: 2, fillColor: COULEUR_TYPE[s.type], fillOpacity: 0.85 }}
          >
            <Tooltip>
              {LIBELLE_TYPE[s.type]} · {resumer(s)} · {nomZone(s.zone_id)} · {formatDate(s.cree_le)}
              {s.confirmations > 0 ? ` · ${s.confirmations} confirmation(s)` : ''}
            </Tooltip>
          </CircleMarker>
        ))}
      </MapContainer>
    </div>
  );
}
