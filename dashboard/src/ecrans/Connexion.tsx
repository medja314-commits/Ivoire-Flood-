import { Droplets, Eye, EyeOff, LogIn } from 'lucide-react';
import { useState, type FormEvent } from 'react';
import { Navigate, useLocation, useNavigate } from 'react-router-dom';
import { useSession } from '../auth/Session';

/** Connexion des administrateurs et modérateurs (TR05). */
export function Connexion() {
  const { compte, connecter, entrerModeDev, identifiant, relie } = useSession();
  const email = identifiant === 'email';
  const naviguer = useNavigate();
  const lieu = useLocation();
  const [pseudo, setPseudo] = useState('');
  const [motDePasse, setMotDePasse] = useState('');
  const [voir, setVoir] = useState(false);
  const [erreur, setErreur] = useState<string | null>(null);
  const [envoi, setEnvoi] = useState(false);

  // Après connexion, on revient sur la page demandée au départ.
  const destination = (lieu.state as { depuis?: string } | null)?.depuis ?? '/apercu';
  if (compte) return <Navigate to={destination} replace />;

  async function soumettre(e: FormEvent) {
    e.preventDefault();
    setEnvoi(true);
    const r = await connecter(pseudo, motDePasse);
    setEnvoi(false);
    if (r.ok) {
      naviguer(destination, { replace: true });
    } else {
      setErreur(r.message);
      setMotDePasse('');
    }
  }

  return (
    <div className="page-connexion">
      <form className="carte carte-connexion" onSubmit={soumettre} aria-labelledby="titre-connexion" noValidate>
        <div className="connexion-marque">
          <span className="marque-logo bleu"><Droplets size={22} aria-hidden /></span>
          <div>
            <strong>IvoireFlood</strong>
            <span>Administration</span>
          </div>
        </div>
        <h1 id="titre-connexion">Connexion</h1>
        <p className="aide">Espace réservé aux administrateurs, modérateurs et services partenaires.</p>

        <div className="champ">
          <label htmlFor="pseudo">{email ? 'E-mail' : 'Pseudo'}</label>
          <input
            id="pseudo"
            name="username"
            type={email ? 'email' : 'text'}
            inputMode={email ? 'email' : undefined}
            autoComplete={email ? 'email' : 'username'}
            autoFocus
            value={pseudo}
            onChange={(e) => setPseudo(e.target.value)}
          />
        </div>
        <div className="champ">
          <label htmlFor="mot-de-passe">Mot de passe</label>
          <div className="champ-mdp">
            <input
              id="mot-de-passe"
              name="password"
              type={voir ? 'text' : 'password'}
              autoComplete="current-password"
              value={motDePasse}
              onChange={(e) => setMotDePasse(e.target.value)}
            />
            <button
              type="button"
              className="voir-mdp"
              onClick={() => setVoir((v) => !v)}
              aria-label={voir ? 'Masquer le mot de passe' : 'Afficher le mot de passe'}
            >
              {voir ? <EyeOff size={18} aria-hidden /> : <Eye size={18} aria-hidden />}
            </button>
          </div>
        </div>

        {erreur && <p className="erreur-connexion" role="alert">{erreur}</p>}

        <button type="submit" className="bouton principal-btn" disabled={envoi}>
          <LogIn size={18} aria-hidden /> {envoi ? 'Connexion…' : 'Se connecter'}
        </button>
        {import.meta.env.DEV && entrerModeDev && (
          <div className="mode-dev" role="group" aria-label="Mode développement">
            <p>
              <strong>Mode développement</strong> —{' '}
              {relie
                ? 'entrer sans mot de passe, avec les données de démonstration'
                : "la connexion à la base de données n'est pas encore branchée. Entrer sans mot de passe"}{' '}
              (n'existe pas en production) :
            </p>
            <div className="mode-dev-boutons">
              <button type="button" className="puce" onClick={() => entrerModeDev('administrateur')}>
                Administrateur
              </button>
              <button type="button" className="puce" onClick={() => entrerModeDev('moderateur')}>
                Modérateur
              </button>
              <button type="button" className="puce" onClick={() => entrerModeDev('service_partenaire')}>
                Service (pompiers)
              </button>
              <button type="button" className="puce" onClick={() => entrerModeDev('agent_collectivite')}>
                Agent (Yopougon)
              </button>
              <button type="button" className="puce" onClick={() => entrerModeDev('gestionnaire_site')}>
                Gestionnaire d'abri
              </button>
            </div>
          </div>
        )}
      </form>
    </div>
  );
}
