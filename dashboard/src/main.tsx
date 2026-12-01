import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import './index.css'
import App from './App.tsx'
import { authFirebase } from './auth/authFirebase'
import { firebase } from './firebase'

// Connexion réelle si .env.local décrit le projet Firebase ; sinon, mode démonstration.
const services = firebase()

// Point d'entrée React : on affiche App dans la balise "root" de index.html.
createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App serviceAuth={services ? authFirebase(services) : undefined} firebase={services} />
  </StrictMode>,
)
