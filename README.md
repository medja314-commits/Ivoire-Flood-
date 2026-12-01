# Ivoire Flood · branche `web`

Plateforme FloodCi contre les inondations à Abidjan. Cette branche contient la
partie **web** et la base :

| Dossier | Contenu |
|---|---|
| [`dashboard/`](dashboard/README.md) | Tableau de bord des équipes (React + Vite + Firebase) |
| [`firebase/`](firebase/README.md) | Règles de sécurité Firestore, tests sur émulateur, agent IA des bulletins SODEXAM |

- L'application mobile des habitants (Flutter) est sur la branche **`mobile`**.
- Le cahier des charges et la marche à suivre sont sur **`main`**.

Aucun secret n'est versionné : chaque poste crée son `dashboard/.env.local`
à partir de `dashboard/.env.example`.
