# FloodCi · Application mobile (Flutter)

Application des habitants d'Abidjan face aux inondations : vigilances SODEXAM
de leurs quartiers, carte des points à risque, signalements, abris, conseils
et appel d'urgence (180) en deux gestes. Cible : Android (et web pour les essais).

Le tableau de bord des équipes (React) et les règles Firebase sont sur la
branche **`web`** de ce dépôt.

## Fonctionnalités

| Écran | Dossier | Rôle |
|---|---|---|
| Premier lancement | `lib/features/onboarding` | Choix de 1 à 3 quartiers (287 quartiers des 13 communes, recherche, localisation) |
| Accueil « Mon quartier » | `lib/features/quartier` | Vigilance du quartier, informations, points à surveiller, accès rapides |
| Vigilance météo | `lib/features/vigilance` | Bulletin SODEXAM relayé, que faire, pluie, échelle des niveaux |
| Carte | `lib/features/carte` | Signalements validés, ouvrages, abris, capteurs (flutter_map) |
| Signaler | `lib/features/contribuer` | Signalement ou demande d'aide, envoyé même hors connexion (file d'attente) |
| Ouvrage | `lib/features/ouvrage` | Fiche et historique d'un caniveau ou d'un canal |
| Abris | `lib/features/abris` | Sites d'accueil ouverts et leur occupation |
| Pluie | `lib/features/pluie` | Prévisions de pluie (mention « non officielle ») |
| Conseils | `lib/features/conseils` | Consignes officielles avant, pendant et après |
| Urgence | `lib/features/urgence` | Numéros d'urgence, partage de position |
| Assistant, Sources | `lib/features/assistant`, `lib/features/sources` | Aide et provenance des données |

## Organisation du code

```
lib/
  main.dart              démarrage (Firebase lancé sans bloquer l'affichage)
  app/                   routes (go_router) et coque à 4 onglets + bouton Urgence
  core/theme/            couleurs sémantiques et thème (police Atkinson Hyperlegible)
  core/widgets/          composants partagés (en-têtes, jauge de crue, choix des quartiers…)
  data/                  données : Firebase, file d'attente hors ligne, vigilances, contenus, quartiers
  features/              un dossier par écran
assets/fonts/            Atkinson Hyperlegible (licence OFL, voir OFL.txt)
docs/                    contrat d'échange avec la base (INT01), valeurs, liste des quartiers (OSM)
maquettes/               maquettes de départ
test/                    tests (widgets et logique)
```

Choix techniques : Riverpod 3 pour l'état, go_router pour la navigation,
Firestore + Auth anonyme pour les habitants, sqflite pour la file d'attente
hors connexion. Les données reçues de Firestore remplacent les données
intégrées ; sans réseau, l'app reste utilisable avec ce qu'elle a déjà.

## Installer et lancer

Prérequis : Flutter (SDK Dart ^3.13), Android Studio ou un téléphone Android
en mode développeur.

1. **Configuration Firebase** (non versionnée, propre à chaque poste) :
   - copier `lib/firebase_options.example.dart` en `lib/firebase_options.dart`
     et remplacer chaque `A_REMPLIR` (console Firebase → Paramètres du projet
     → Vos applications), ou lancer `flutterfire configure` ;
   - télécharger `google-services.json` (application Android) et le placer
     dans `android/app/`.
2. Puis :

```bash
flutter pub get
flutter run              # sur le téléphone branché ou l'émulateur
flutter test             # tests
flutter build apk        # APK de production
```

## Sécurité

- Aucune clé ni mot de passe dans ce dépôt : `firebase_options.dart`,
  `google-services.json`, `.env`, `local.properties` et les clés de signature
  sont ignorés par Git (voir `.gitignore`).
- Les valeurs Firebase identifient le projet mais ne protègent rien : la
  protection des données repose sur les **règles Firestore** (branche `web`,
  dossier `firebase/`).
- Aucune clé d'IA dans l'app. Une demande d'aide en danger immédiat n'attend
  jamais de validation.

## Données et licences

- Quartiers : © contributeurs OpenStreetMap, licence ODbL (`docs/quartiers-abidjan.json`).
- Police : Atkinson Hyperlegible, Braille Institute, licence OFL.
- Vigilances : relais des bulletins officiels de la SODEXAM, aucune donnée
  météo n'est inventée.
