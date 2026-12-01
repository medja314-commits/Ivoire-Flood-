import { MapPin } from 'lucide-react';
import { useState, type FormEvent } from 'react';
import { lienCarte, nomZone, type Abri } from '../contrat';
import { peutModifierAbri } from '../auth/comptes';
import { useCompte } from '../auth/Session';
import { useMagasin } from '../donnees/Magasin';
import { formatDate } from '../donnees/regles';

/**
 * Sites de mise à l'abri (GE14, TR01 mode crise) : seuls les sites désignés
 * par une autorité apparaissent (RM08). Chaque gestionnaire met à jour son
 * site ; l'app affiche ces informations aux habitants.
 */
export function Abris() {
  const { etat } = useMagasin();
  const compte = useCompte();
  const gestionnaire = compte.role === 'gestionnaire_site';
  const abris = gestionnaire ? etat.abris.filter((a) => a.id === compte.site_id) : etat.abris;
  const places = etat.abris.filter((a) => a.ouvert).reduce((s, a) => s + (a.capacite - a.occupation), 0);

  return (
    <>
      <h1>{gestionnaire ? "Mon site d'abri" : 'Sites de mise à l’abri'}</h1>
      <p className="aide">
        {gestionnaire
          ? 'Indiquez si le site est ouvert, combien de personnes sont accueillies et ce qui manque : les habitants le voient dans l’app.'
          : `${etat.abris.filter((a) => a.ouvert).length} site(s) ouvert(s) sur ${etat.abris.length} · ${places} places libres.`}
      </p>
      <div className="liste">
        {abris.length === 0 && <div className="carte secondaire">Aucun site rattaché à votre compte.</div>}
        {abris.map((a) => (
          <FicheAbri key={a.id} a={a} modifiable={peutModifierAbri(compte, a.id)} />
        ))}
      </div>
    </>
  );
}

function FicheAbri({ a, modifiable }: { a: Abri; modifiable: boolean }) {
  const { envoyer } = useMagasin();
  const auteur = useCompte();
  const [ouvert, setOuvert] = useState(a.ouvert);
  const [occupation, setOccupation] = useState(String(a.occupation));
  const [besoins, setBesoins] = useState(a.besoins.join(', '));
  const [message, setMessage] = useState<string | null>(null);
  const n = Number(occupation);
  const valide = occupation.trim() !== '' && Number.isInteger(n) && n >= 0 && n <= a.capacite;

  function enregistrer(e: FormEvent) {
    e.preventDefault();
    if (!valide) return;
    envoyer({ type: 'majAbri', id: a.id, ouvert, occupation: n, besoins: besoins.split(','), auteur });
    setMessage('Enregistré : visible dans l’app au prochain rafraîchissement.');
  }

  return (
    <article className="carte" aria-label={`Abri : ${a.nom}`}>
      <div className="graphique-tete">
        <div>
          <h2>{a.nom}</h2>
          <p className="secondaire">
            {nomZone(a.zone_id)} · désigné par {a.designe_par} · mis à jour le {formatDate(a.maj_le)} ·{' '}
            <a href={lienCarte(a.position)} target="_blank" rel="noreferrer" className="lien-carte">
              <MapPin size={12} aria-hidden /> position
            </a>
          </p>
        </div>
        <span className={`pastille-statut ${a.ouvert ? (a.occupation >= a.capacite ? 'statut-attente' : 'statut-valide') : 'statut-fusionne'}`}>
          {a.ouvert ? (a.occupation >= a.capacite ? 'Plein' : 'Ouvert') : 'Fermé'} · {a.occupation}/{a.capacite}
        </span>
      </div>
      {modifiable ? (
        <form onSubmit={enregistrer} className="grille-poids">
          <label className="champ">
            <span className="libelle">Site ouvert</span>
            <select value={ouvert ? 'oui' : 'non'} onChange={(e) => { setOuvert(e.target.value === 'oui'); setMessage(null); }}>
              <option value="oui">Oui, ouvert</option>
              <option value="non">Non, fermé</option>
            </select>
          </label>
          <label className="champ">
            <span className="libelle">Personnes accueillies</span>
            <input type="number" min={0} max={a.capacite} value={occupation}
              onChange={(e) => { setOccupation(e.target.value); setMessage(null); }} />
            <small>Capacité : {a.capacite}</small>
          </label>
          <label className="champ">
            <span className="libelle">Besoins</span>
            <input value={besoins} placeholder="Nattes, eau potable…" onChange={(e) => { setBesoins(e.target.value); setMessage(null); }} />
            <small>Séparés par des virgules</small>
          </label>
          <div className="champ">
            <span className="libelle">&nbsp;</span>
            <button type="submit" className="bouton valider" disabled={!valide}>Enregistrer</button>
          </div>
          {!valide && <p className="erreurs" role="alert">Le nombre de personnes doit aller de 0 à {a.capacite}.</p>}
          {message && <p className="confirmation" role="status">{message}</p>}
        </form>
      ) : (
        a.besoins.length > 0 && <p className="secondaire">Besoins : {a.besoins.join(', ')}</p>
      )}
    </article>
  );
}
