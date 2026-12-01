# FloodCi · Tableau de bord (React)

Tableau de bord web des administrateurs, modérateurs et agents de collectivité :
modération des signalements (TR02), publication des vigilances SODEXAM (GE03, RM03),
journal des actions (RM07). L'app mobile (Flutter) est sur la branche `mobile`
de ce dépôt ; les règles Firestore et l'agent IA des bulletins sont dans `../firebase`.

## Configuration (non versionnée)

Copier `.env.example` en `.env.local` et le remplir avec le bloc `firebaseConfig`
de la console Firebase. `.env.local` est ignoré par Git : ne jamais le pousser.
Sans ces valeurs, le tableau de bord tourne en mode démonstration.

## Lancer

```bash
npm install        # une seule fois
npm run dev        # http://localhost:5173
npm test           # tests (Vitest)
npm run build      # version de production dans dist/
```

Ouvrir le dossier dans VS Code : `code .`

## Comprendre le code (guide débutant)

Si tu ne connais pas encore React ou TypeScript, commence par suivre le trajet d'une
action dans l'application plutôt que d'essayer de lire tous les fichiers à la fois.

### Par où commencer ?

1. `index.html` contient le point d'entrée de la page web, la balise `<div id="root">`.
2. `src/main.tsx` démarre React et lui demande d'afficher l'application dans cette balise.
3. `src/App.tsx` assemble les grands blocs et associe chaque adresse (par exemple
   `/signalements`) à l'écran correspondant.
4. `src/ecrans/` contient les pages visibles. Par exemple,
   `src/ecrans/Signalements.tsx` affiche la liste des signalements.
5. `src/composants/` contient des éléments d'interface réutilisés par plusieurs pages,
   comme le menu de navigation.

### Comment une action modifie les données ?

Exemple : quand on clique sur « Valider » dans l'écran des signalements :

1. L'écran envoie une action décrivant l'opération et le compte qui la fait.
2. `src/donnees/Magasin.tsx` transmet cette action au réducteur.
3. `src/donnees/etat.ts`, dans `reducteur`, vérifie les règles, prépare le nouvel état
   et ajoute l'action au journal.
4. React affiche à nouveau les écrans concernés avec les données mises à jour.

Dans le code, `etat` signifie les données courantes de l'application. Une `Action`
décrit ce qu'on veut faire; `envoyer` (parfois nommé `dispatch` dans React) la transmet.
Le réducteur calcule un nouvel état sans modifier directement l'ancien. `useMagasin()`
permet à un écran ou à un composant d'accéder aux données et d'envoyer des actions.

### Où chercher selon ce que tu veux changer ?

| Si tu veux… | Commence par… |
|---|---|
| Modifier une page ou son texte | Le fichier correspondant dans `src/ecrans/` |
| Modifier le menu ou un élément partagé | `src/composants/` |
| Comprendre ou changer une règle métier | `src/donnees/regles.ts` et la branche correspondante dans `src/donnees/etat.ts` |
| Modifier les données de démonstration | `src/donnees/etat.ts` (fonction `etatDemo`) |
| Comprendre la connexion et les rôles | `src/auth/Session.tsx` et `src/auth/comptes.ts` |
| Modifier les formats de données partagés avec l'app mobile | `src/contrat.ts` et le contrat documenté côté Flutter |
| Vérifier le comportement | Les tests correspondants dans `src/test/` |

### Quelques mots utiles

- Un composant React est une fonction qui décrit une partie de l'écran, souvent écrite
  avec du JSX (du HTML mélangé au code TypeScript).
- Une propriété (`props`) est une information transmise à un composant, par exemple
  `serviceAuth` dans `App`.
- Un état local créé avec `useState` sert à une petite information propre à un écran,
  comme le filtre sélectionné. Les données partagées entre pages sont dans le magasin.
- Un type TypeScript décrit la forme d'une donnée et aide l'éditeur à repérer les erreurs.
- Les données sont encore en mémoire pour la démonstration : recharger la page peut les
  réinitialiser.

## Connexion (Firebase Auth)

La connexion est reliée au projet Firebase **ivoireflood** : e-mail + mot de passe
(Firebase Auth), puis le rôle est lu dans le document `comptes/{uid}` (contrat §2.7).
Un compte sans ce document, ou avec `actif` différent de `true`, n'entre pas.
Code : `src/firebase.ts` (configuration) et `src/auth/authFirebase.ts` (connexion).

**Configuration** : copier `.env.example` en `.env.local` et le remplir avec le bloc
`firebaseConfig` de la console (Paramètres du projet → Vos applications). Sans ce
fichier, l'écran demande un pseudo et indique que la base n'est pas reliée.

**Créer un compte du personnel** : voir `../firebase/README.md` (utilisateur dans
Authentication, puis document `comptes/<UID>` avec `role`, `actif`, `nom`, `pseudo` ;
`service` pour un service partenaire, `zones` pour un agent, `site_id` pour un
gestionnaire d'abri). Aucun mot de passe n'est écrit dans le code.

Les droits sont vérifiés côté serveur par les règles Firestore (`../firebase/firestore.rules`,
ENF05) : l'interface ne suffit pas.

**Mode développement** : `npm run dev` affiche aussi des boutons pour entrer sans mot de
passe avec les données de démonstration. Ils n'existent pas dans la version de
production (`npm run build`).

## Organisation

| Dossier | Rôle |
|---|---|
| `src/contrat.ts` | **Contrat d'échange avec Firestore** (INT01), recopie de `../floodci/docs/contrat-int01.md`. Ses valeurs sont comparées par les tests à `../floodci/docs/contrat-valeurs.json`, comme côté Flutter (`lib/data/contrat.dart`). |
| `src/donnees/regles.ts` | Règles métier (référence de bulletin obligatoire, dates…). |
| `src/donnees/etat.ts` | État et actions (valider, rejeter, publier), données de démonstration. |
| `src/ecrans/` | Écrans : Signalements, Vigilances, Journal. |
| `src/test/` | Tests des règles et des parcours. |

## État actuel

- Connexion : **reliée à Firebase** (e-mail + mot de passe, rôle dans `comptes/{uid}`).
- Données : encore **de démonstration en mémoire** ; rien n'est échangé avec l'app mobile.
- Prochaine étape : lire et écrire les signalements dans Firestore. Les écrans ne
  changeront pas : seules les actions de `etat.ts` deviendront des écritures Firestore.
