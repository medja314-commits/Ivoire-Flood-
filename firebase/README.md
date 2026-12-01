# Firebase FloodCi (projet `ivoireflood`)

Partagé par l'application (`floodci/`) et le tableau de bord (`dashboard/`).

- `firestore.rules` : règles de sécurité, traduction du contrat INT01 §3.
- `tests/regles.test.js` : tests des règles, sur l'émulateur local (jamais sur la vraie base).

## Tester les règles

Une fois : `npm --prefix tests install`. Puis, depuis ce dossier :

    firebase emulators:exec --only firestore --project demo-floodci "npm --prefix tests test"

## Publier les règles

    firebase login
    firebase deploy --only firestore:rules

Ou à la main : console Firebase → Firestore → Règles → coller `firestore.rules` → Publier.

## Premier administrateur

Les règles ne s'appliquent pas à la console. Créer l'utilisateur dans Authentication
(e-mail et mot de passe), copier son UID, puis créer dans Firestore le document
`comptes/<UID>` : `role` = `administrateur`, `actif` = `true`, `nom`, `pseudo`.

## Agent IA des bulletins SODEXAM (Hermes Agent)

L'agent lit un bulletin SODEXAM (image ou texte) et dépose un **brouillon** dans
`brouillons_vigilance`. Il ne publie jamais : l'administrateur voit le brouillon
dans le tableau de bord (Vigilances), le vérifie, complète la référence et publie.

- Script : `agent-hermes/floodci_brouillon.py` (bibliothèque standard Python).
- Compétence Hermes : `agent-hermes/SKILL.md`, à copier dans
  `%LOCALAPPDATA%\hermes\skills\floodci\bulletin-sodexam\SKILL.md`.
- Compte technique : un utilisateur E-mail/Mot de passe dédié, avec le document
  `comptes/{uid}` = `{ role: "agent_import", actif: true, nom: "Agent IA Hermes" }`.
  Les règles ne lui permettent que de créer un brouillon valide : il ne lit rien
  d'interne, n'écrit pas au journal et ne peut pas se connecter au tableau de bord.
- Identifiants dans `%LOCALAPPDATA%\hermes\.env` (jamais dans le code) :
  `FLOODCI_AGENT_EMAIL=` et `FLOODCI_AGENT_MOT_DE_PASSE=`.
- Tester : `python agent-hermes/floodci_brouillon.py --verifier`.
