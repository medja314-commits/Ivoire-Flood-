# Ivoire Flood · branche `mobile`

Plateforme FloodCi contre les inondations à Abidjan. Cette branche contient
l'**application mobile des habitants** :

| Dossier | Contenu |
|---|---|
| [`floodci/`](floodci/README.md) | Application Flutter (Android), tests, maquettes, contrat d'échange avec la base |

- Le tableau de bord des équipes et les règles Firebase sont sur la branche **`web`**.
- Le cahier des charges et la marche à suivre sont sur **`main`**.

Aucun secret n'est versionné : chaque poste crée `floodci/lib/firebase_options.dart`
(modèle : `firebase_options.example.dart`) et place son `google-services.json`
dans `floodci/android/app/`.
