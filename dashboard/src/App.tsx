import type { ReactElement } from 'react';
import { HashRouter, Navigate, Route, Routes, useLocation } from 'react-router-dom';
import { accueil, type Role, type ServiceAuth } from './auth/comptes';
import { Session, useSession } from './auth/Session';
import { Coque } from './composants/Coque';
import { Magasin } from './donnees/Magasin';
import { SynchroFirestore } from './donnees/SynchroFirestore';
import type { ServicesFirebase } from './firebase';
import { Abris } from './ecrans/Abris';
import { Capteurs } from './ecrans/Capteurs';
import { Connexion } from './ecrans/Connexion';
import { Contenus } from './ecrans/Contenus';
import { Crise } from './ecrans/Crise';
import { Demandes } from './ecrans/Demandes';
import { Journal } from './ecrans/Journal';
import { Ouvrages } from './ecrans/Ouvrages';
import { Signalements } from './ecrans/Signalements';
import { Vigilances } from './ecrans/Vigilances';
import { VueEnsemble } from './ecrans/VueEnsemble';

/** Sans compte connecté, toute page renvoie vers la connexion (TR05). */
function PagesProtegees() {
  const { compte } = useSession();
  const lieu = useLocation();
  if (!compte) return <Navigate to="/connexion" replace state={{ depuis: lieu.pathname }} />;
  return <Coque />;
}

/** Chaque rôle reste dans son espace : un service ne voit pas la modération, et inversement. */
function Reserve({ roles, children }: { roles: Role[]; children: ReactElement }) {
  const { compte } = useSession();
  if (compte && !roles.includes(compte.role)) {
    return <Navigate to={accueil(compte)} replace />;
  }
  return children;
}

const EQUIPE: Role[] = ['administrateur', 'moderateur'];

/** Tableau de bord FloodCi : modération, vigilances, journal (TR01, TR02, TR05, GE03, RM07). */
export default function App({ serviceAuth, firebase = null }: { serviceAuth?: ServiceAuth; firebase?: ServicesFirebase | null } = {}) {
  // serviceAuth : la connexion à la base de données, fournie par Eliezer.
  // Les fournisseurs Magasin et Session rendent les données et le compte accessibles
  // aux pages placées à l'intérieur d'eux.
  return (
    <Magasin>
      <Session service={serviceAuth}>
        <SynchroFirestore services={firebase} />
        {/* HashRouter : fonctionne sur n'importe quel hébergement statique. */}
        <HashRouter>
          {/* Chaque Route relie une adresse à l'écran qui doit être affiché. */}
          <Routes>
            <Route path="/connexion" element={<Connexion />} />
            <Route element={<PagesProtegees />}>
              <Route path="/apercu" element={<Reserve roles={EQUIPE}><VueEnsemble /></Reserve>} />
              <Route path="/signalements" element={<Reserve roles={EQUIPE}><Signalements /></Reserve>} />
              <Route path="/crise" element={<Reserve roles={EQUIPE}><Crise /></Reserve>} />
              <Route path="/ouvrages" element={<Reserve roles={[...EQUIPE, 'agent_collectivite']}><Ouvrages /></Reserve>} />
              <Route path="/abris" element={<Reserve roles={[...EQUIPE, 'gestionnaire_site']}><Abris /></Reserve>} />
              <Route path="/capteurs" element={<Reserve roles={EQUIPE}><Capteurs /></Reserve>} />
              <Route path="/vigilances" element={<Reserve roles={EQUIPE}><Vigilances /></Reserve>} />
              <Route path="/contenus" element={<Reserve roles={EQUIPE}><Contenus /></Reserve>} />
              <Route path="/journal" element={<Reserve roles={EQUIPE}><Journal /></Reserve>} />
              <Route path="/demandes" element={<Reserve roles={['service_partenaire']}><Demandes /></Reserve>} />
              <Route path="*" element={<Navigate to="/apercu" replace />} />
            </Route>
          </Routes>
        </HashRouter>
      </Session>
    </Magasin>
  );
}
