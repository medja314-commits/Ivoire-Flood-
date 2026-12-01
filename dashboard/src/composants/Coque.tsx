import { ClipboardCheck, Droplets, FileText, History, Home, Inbox, LayoutDashboard, LogOut, Megaphone, Radio, Siren, Wrench } from 'lucide-react';
import { NavLink, Outlet } from 'react-router-dom';
import { aTransmettre, LIBELLE_SERVICE } from '../contrat';
import { episodeEnCours, observationsEpisode } from '../donnees/crise';
import { LIBELLE_ROLE } from '../auth/comptes';
import { useCompte, useSession } from '../auth/Session';
import { useMagasin } from '../donnees/Magasin';

/** Menu latéral (barre en haut sur petit écran) et bandeau de démonstration. */
export function Coque() {
  const { etat } = useMagasin();
  const compte = useCompte();
  const { deconnecter } = useSession();
  // À traiter : à valider, plus les validés pas encore transmis.
  const aTraiter = etat.signalements.filter((s) => s.statut === 'en_attente' || aTransmettre(s)).length;
  const nouvelles = etat.signalements.filter((s) => s.statut === 'valide' && !!compte.service && s.service === compte.service && s.suivi === 'transmis').length;
  const ep = episodeEnCours(etat.vigilances, etat.zones);
  const enCrise = observationsEpisode(etat.signalements, ep).length;
  const alertes = etat.alertes.filter((a) => a.statut === 'a_valider').length;
  // Un service partenaire ne voit que les demandes qui lui sont transmises.
  const aCurer = etat.ouvrages.filter((o) => o.statut_traitement === 'transmis' && !!compte.zones?.includes(o.zone_id)).length;
  // Chaque rôle ne voit que son espace (TR06).
  const liens =
    compte.role === 'service_partenaire'
      ? [{ vers: '/demandes', libelle: 'Demandes reçues', icone: Inbox, nombre: nouvelles }]
      : compte.role === 'agent_collectivite'
        ? [{ vers: '/ouvrages', libelle: 'Ouvrages de ma commune', icone: Wrench, nombre: aCurer }]
        : compte.role === 'gestionnaire_site'
          ? [{ vers: '/abris', libelle: "Mon site d'abri", icone: Home, nombre: 0 }]
          : [
          { vers: '/apercu', libelle: "Vue d'ensemble", icone: LayoutDashboard, nombre: 0 },
          { vers: '/signalements', libelle: 'Signalements', icone: ClipboardCheck, nombre: aTraiter },
          { vers: '/crise', libelle: 'Situation de crise', icone: Siren, nombre: enCrise },
          { vers: '/ouvrages', libelle: 'Ouvrages à curer', icone: Wrench, nombre: 0 },
          { vers: '/abris', libelle: 'Abris', icone: Home, nombre: 0 },
          { vers: '/capteurs', libelle: 'Capteurs', icone: Radio, nombre: alertes },
          { vers: '/vigilances', libelle: 'Vigilances', icone: Megaphone, nombre: 0 },
          { vers: '/contenus', libelle: 'Contenus', icone: FileText, nombre: 0 },
          { vers: '/journal', libelle: 'Journal', icone: History, nombre: 0 },
        ];
  return (
    <div className="coque">
      <nav className="menu" aria-label="Navigation principale">
        <div className="marque">
          <span className="marque-logo"><Droplets size={20} aria-hidden /></span>
          <span>
            FloodCi
            <small>Administration</small>
          </span>
        </div>
        {liens.map(({ vers, libelle, icone: Icone, nombre }) => (
          <NavLink key={vers} to={vers}>
            <span className="menu-lien"><Icone size={18} aria-hidden /> {libelle}</span>
            {nombre > 0 && <span className="pastille" aria-label={`${nombre} à traiter`}>{nombre}</span>}
          </NavLink>
        ))}
        <div className="menu-pied">
          <span className="avatar" aria-hidden>{compte.nom.charAt(0).toUpperCase()}</span>
          <span className="compte">
            <strong>{compte.nom}</strong>
            <small>{compte.service ? LIBELLE_SERVICE[compte.service] : LIBELLE_ROLE[compte.role]}</small>
          </span>
          <button className="deconnexion" onClick={deconnecter} aria-label="Se déconnecter" title="Se déconnecter">
            <LogOut size={18} aria-hidden />
            <span className="deconnexion-texte">Déconnexion</span>
          </button>
        </div>
      </nav>
      <div className="principal">
        <div className="bandeau-demo">Données de démonstration · la connexion à Firebase arrive bientôt</div>
        <main className="contenu">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
