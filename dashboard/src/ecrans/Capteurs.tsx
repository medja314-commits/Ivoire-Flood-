import { AlertTriangle, BatteryLow, CheckCircle2, CircleSlash, MapPin, Siren, WifiOff } from 'lucide-react';
import { useState } from 'react';
import { lienCarte, nomZone, type Alerte, type Capteur, type NiveauAlerte } from '../contrat';
import { peutPublierVigilance } from '../auth/comptes';
import { useCompte } from '../auth/Session';
import { derniereMesure, DELAI_MUET_MIN, messageParDefaut, niveauMesure, statutCapteur } from '../donnees/capteurs';
import { useMagasin } from '../donnees/Magasin';
import { formatDate } from '../donnees/regles';

const NIVEAU: Record<NiveauAlerte, { libelle: string; classe: string; icone: typeof Siren }> = {
  critique: { libelle: 'Critique', classe: 'statut-rejete', icone: Siren },
  alerte: { libelle: 'Alerte', classe: 'statut-attente', icone: AlertTriangle },
};

function PastilleNiveau({ niveau }: { niveau: NiveauAlerte | null }) {
  if (!niveau) {
    return (
      <span className="pastille-statut statut-valide">
        <CheckCircle2 size={14} aria-hidden /> Normal
      </span>
    );
  }
  const { libelle, classe, icone: Icone } = NIVEAU[niveau];
  return (
    <span className={`pastille-statut ${classe}`}>
      <Icone size={14} aria-hidden /> {libelle}
    </span>
  );
}

/** RM16 : une donnée simulée ne doit jamais passer pour une vraie mesure. */
const Simule = () => <span className="badge-simule">simulé</span>;

/**
 * Capteurs de niveau d'eau dans les caniveaux (IOT01 à IOT03, contrat §2.10 à §2.12).
 * Un dépassement de seuil crée une alerte « à valider » : rien n'est envoyé
 * aux habitants avant la décision de l'administrateur (RM13).
 */
export function Capteurs() {
  const { etat } = useMagasin();
  const aValider = etat.alertes.filter((a) => a.statut === 'a_valider').sort((a, b) => (a.niveau === b.niveau ? a.cree_le.localeCompare(b.cree_le) : a.niveau === 'critique' ? -1 : 1));
  const traitees = etat.alertes.filter((a) => a.statut !== 'a_valider').sort((a, b) => (b.traite_le ?? '').localeCompare(a.traite_le ?? ''));

  return (
    <>
      <h1>Capteurs et alertes</h1>
      <p className="aide">
        Quand l'eau d'un caniveau franchit un seuil, une alerte arrive ici. Rien n'est envoyé aux habitants avant votre décision.
      </p>

      <h2>Alertes à valider</h2>
      <div className="liste">
        {aValider.length === 0 && <div className="carte secondaire">Aucune alerte en attente.</div>}
        {aValider.map((a) => (
          <LigneAlerte key={a.id} a={a} capteur={etat.capteurs.find((c) => c.id === a.capteur_id)} />
        ))}
      </div>

      <h2 style={{ marginTop: 28 }}>Capteurs</h2>
      <TableauCapteurs />

      {traitees.length > 0 && (
        <>
          <h2 style={{ marginTop: 28 }}>Alertes traitées</h2>
          <div className="liste">
            {traitees.map((a) => (
              <div key={a.id} className="carte journal-ligne">
                <span>
                  <strong>{a.statut === 'publiee' ? 'Information publiée' : 'Écartée'}</strong> · {a.capteur_id ?? 'Pluie prévue'} · {nomZone(a.zone_id)} ·{' '}
                  {a.valeur} {a.origine === 'capteur' ? 'cm' : 'mm'} (seuil {a.seuil})
                  {a.message && <span className="secondaire"> — « {a.message} »</span>}
                </span>
                <span className="secondaire">
                  {a.traite_le ? formatDate(a.traite_le) : ''} · {a.traite_par}
                </span>
              </div>
            ))}
          </div>
        </>
      )}
    </>
  );
}

function LigneAlerte({ a, capteur }: { a: Alerte; capteur?: Capteur }) {
  const { envoyer } = useMagasin();
  const auteur = useCompte();
  const [message, setMessage] = useState(() => messageParDefaut(a));
  const peut = peutPublierVigilance(auteur);
  const unite = a.origine === 'capteur' ? 'cm' : 'mm';
  return (
    <article className={`carte alerte-capteur ${a.niveau}`} aria-label={`Alerte ${NIVEAU[a.niveau].libelle} : ${nomZone(a.zone_id)}`}>
      <div className="alerte-tete">
        <PastilleNiveau niveau={a.niveau} />
        <strong>{nomZone(a.zone_id)}</strong>
        {capteur?.simule && <Simule />}
      </div>
      <p>
        {a.origine === 'capteur' ? `Capteur ${a.capteur_id}` : 'Pluie prévue'} : <strong>{a.valeur} {unite}</strong> mesurés, seuil{' '}
        {NIVEAU[a.niveau].libelle.toLowerCase()} à {a.seuil} {unite} · {formatDate(a.cree_le)}
        {capteur && (
          <>
            {' · '}
            <a href={lienCarte(capteur.position)} target="_blank" rel="noreferrer" className="lien-carte">
              <MapPin size={14} aria-hidden /> position
            </a>
          </>
        )}
      </p>
      {peut ? (
        <>
          <label className="champ">
            <span className="libelle">Message aux habitants du quartier (intitulé « Information »)</span>
            <textarea rows={2} value={message} onChange={(e) => setMessage(e.target.value)} />
          </label>
          <div className="actions">
            <button className="bouton rejeter" onClick={() => envoyer({ type: 'ecarterAlerte', id: a.id, auteur })}>
              Écarter
            </button>
            <button
              className="bouton valider"
              disabled={!message.trim()}
              onClick={() => envoyer({ type: 'publierAlerte', id: a.id, message, auteur })}
            >
              Publier l'information
            </button>
          </div>
        </>
      ) : (
        <p className="secondaire">Seul un administrateur publie ou écarte une alerte.</p>
      )}
    </article>
  );
}

function TableauCapteurs() {
  const { etat } = useMagasin();
  return (
    <section className="carte">
      <div className="defilement">
        <table className="tableau">
          <thead>
            <tr>
              <th scope="col">Capteur</th>
              <th scope="col">Quartier</th>
              <th scope="col" className="nombre">Eau</th>
              <th scope="col">Niveau</th>
              <th scope="col">Liaison</th>
              <th scope="col" className="nombre">Batterie</th>
              <th scope="col">Dernier message</th>
            </tr>
          </thead>
          <tbody>
            {etat.capteurs.map((c) => {
              const m = derniereMesure(etat.mesures[c.id]);
              const statut = statutCapteur(c);
              return (
                <tr key={c.id}>
                  <th scope="row">
                    {c.id} {c.simule && <Simule />}
                  </th>
                  <td>{nomZone(c.zone_id)}</td>
                  <td className="nombre">
                    {m && statut !== 'hors_service' ? `${m.valeur} cm` : '—'}
                    <div className="secondaire petit">seuils {c.seuil_alerte_cm} / {c.seuil_critique_cm}</div>
                  </td>
                  <td>{m && statut === 'actif' ? <PastilleNiveau niveau={niveauMesure(c, m.valeur)} /> : <span className="secondaire">inconnu</span>}</td>
                  <td>
                    {statut === 'actif' ? (
                      <span className="pastille-statut statut-valide"><CheckCircle2 size={14} aria-hidden /> Actif</span>
                    ) : statut === 'muet' ? (
                      <span className="pastille-statut statut-attente" title={`Aucun message depuis plus de ${DELAI_MUET_MIN} min`}>
                        <WifiOff size={14} aria-hidden /> Muet
                      </span>
                    ) : (
                      <span className="pastille-statut statut-rejete"><CircleSlash size={14} aria-hidden /> Hors service</span>
                    )}
                  </td>
                  <td className="nombre">
                    {c.batterie_pct === null ? '—' : (
                      <span className={c.batterie_pct < 20 ? 'batterie-faible' : undefined}>
                        {c.batterie_pct < 20 && <BatteryLow size={14} aria-hidden />} {c.batterie_pct} %
                      </span>
                    )}
                  </td>
                  <td className="nombre-date">{c.dernier_message_le ? formatDate(c.dernier_message_le) : 'jamais'}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </section>
  );
}
