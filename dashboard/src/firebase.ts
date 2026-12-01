import { getApps, initializeApp, type FirebaseApp, type FirebaseOptions } from 'firebase/app';
import { getAuth, type Auth } from 'firebase/auth';
import { getFirestore, type Firestore } from 'firebase/firestore';

/**
 * Connexion au projet Firebase (ivoireflood). La configuration vient de
 * .env.local (voir .env.example) ; sans elle, le tableau de bord reste en
 * mode démonstration et `firebase()` renvoie null.
 */
const env = import.meta.env;

export const configFirebase: FirebaseOptions | null = env.VITE_FIREBASE_PROJECT_ID
  ? {
      apiKey: env.VITE_FIREBASE_API_KEY,
      authDomain: env.VITE_FIREBASE_AUTH_DOMAIN,
      projectId: env.VITE_FIREBASE_PROJECT_ID,
      storageBucket: env.VITE_FIREBASE_STORAGE_BUCKET,
      messagingSenderId: env.VITE_FIREBASE_MESSAGING_SENDER_ID,
      appId: env.VITE_FIREBASE_APP_ID,
    }
  : null;

export interface ServicesFirebase {
  app: FirebaseApp;
  auth: Auth;
  db: Firestore;
}

let services: ServicesFirebase | null = null;

/** Services Firebase, créés au premier appel ; null en mode démonstration. */
export function firebase(): ServicesFirebase | null {
  if (!configFirebase) return null;
  if (!services) {
    const app = getApps()[0] ?? initializeApp(configFirebase);
    services = { app, auth: getAuth(app), db: getFirestore(app) };
  }
  return services;
}
