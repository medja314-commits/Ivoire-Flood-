# Contrat d'échange FloodCi (INT01)

**Version 0.2 — 13/11/2026 — proposition à valider par Habib (mobile) et Eliezer (base de données).**

*Nouveau en 0.2 : transmission des demandes aux services (§2.1, §2.9), rôle
`service_partenaire`, capteurs, mesures et alertes (§2.10 à §2.12), fonctions IoT (§4),
assistant des habitants (§4.1).*

Ce document fixe **comment les données sont rangées dans Firebase** pour que l'app mobile
(Flutter), le tableau de bord (React) et les fonctions serveur se comprennent. Il traduit la
section 4.2 du cahier des charges (18 entités) en collections Firestore.

> Règle d'or : un nom de champ ou une valeur ne change jamais d'un seul côté. Toute
> modification passe par ce document, puis par les deux fichiers qui le recopient :
> `floodci/lib/data/contrat.dart` et `dashboard/src/contrat.ts`.

---

## 1. Conventions

| Sujet | Règle |
|---|---|
| Noms de champs | `snake_case`, en français, sans accent (`cree_le`, `hauteur_classe`) |
| Valeurs énumérées | chaînes en minuscules `snake_case` (`en_attente`, `route_coupee`) |
| Dates | `Timestamp` Firestore (ISO 8601 dans les échanges JSON) |
| Positions | `GeoPoint` Firestore, WGS84 (EPSG:4326) |
| Identifiants des contributions | UUID v4 **créé sur le téléphone** : un envoi répété après coupure réseau écrit le même document (pas de doublon, GE09) |
| Habitants | **sans compte** (TR04) : Firebase *Anonymous Auth* donne un identifiant d'appareil anonyme (`appareil`), jamais de nom, de téléphone ni d'e-mail |
| Personnel | comptes Firebase Auth (e-mail ou pseudo) + document `comptes/{uid}` qui porte le rôle |
| Photos | Firebase Storage, `photos/{id_du_document}.jpg`, compressées sur le téléphone (ENF10), sans visage (RM10) |
| Notifications | Firebase Cloud Messaging, un sujet par zone : `zone_<code>` (ex. `zone_gesco`) |

---

## 2. Collections

### 2.1 `signalements` — tout ce que les habitants envoient

Une seule collection pour les quatre types de contribution. Elle sert de **file de
modération** au tableau de bord : rien n'est public avant `statut = valide` (TR02).

| Champ | Type | Obligatoire | Écrit par | Description |
|---|---|---|---|---|
| `id` | string (UUID) | oui | téléphone | identique à l'identifiant du document |
| `type` | `ouvrage` \| `repere` \| `situation` \| `assistance` | oui | téléphone | voir `details` |
| `details` | map | oui | téléphone | champs propres au type (ci-dessous) |
| `position` | GeoPoint | oui | téléphone | lieu du signalement |
| `zone_id` | string | oui | téléphone | quartier actif dans l'app (`gesco`, `banco`…) |
| `cree_le` | Timestamp | oui | téléphone | heure de saisie (peut précéder l'envoi si hors connexion) |
| `recu_le` | Timestamp | oui | serveur | heure d'arrivée (`serverTimestamp`) |
| `appareil` | string | oui | téléphone | uid anonyme Firebase |
| `photo` | string \| null | non | téléphone | chemin Storage, `photos/{id}.jpg` |
| `statut` | `en_attente` \| `valide` \| `rejete` \| `fusionne` | oui | serveur, modérateur | `en_attente` à la création |
| `confirmations` | int | oui | **fonction serveur** | nombre d'appareils distincts ayant confirmé (D15) |
| `parent_id` | string \| null | non | modérateur | doublon fusionné dans ce signalement |
| `traite_le` | Timestamp \| null | non | modérateur | heure de validation ou de rejet (délais, GE20) |
| `traite_par` | string \| null | non | modérateur | uid du compte |
| `episode_id` | string \| null | non | serveur | épisode de crise en cours (GE08) |
| `expire_le` | Timestamp \| null | non | serveur | situations : expirent à la clôture de l'épisode (RM12) |
| `service` | `gspm` \| `onpc` \| `mairie` \| `samu` \| `police` \| null | non | modérateur, administrateur | service à qui la demande est transmise (§2.9) |
| `suivi` | `transmis` \| `pris_en_charge` \| `resolu` \| null | non | personnel, service | avancement chez le service ; `null` tant que rien n'est transmis |
| `transmis_le`, `transmis_par` | Timestamp, string \| null | non | modérateur, administrateur | heure et compte de la transmission |
| `suivi_maj_le` | Timestamp \| null | non | service | dernière mise à jour du suivi |

**`details` selon le type**

| `type` | Champs de `details` | Valeurs |
|---|---|---|
| `ouvrage` | `type_ouvrage` | `caniveau` \| `dalot` \| `canal` \| `exutoire` |
| | `etat` | `bouche` \| `ordures` \| `casse` \| `bon` |
| | `ouvrage_id` (facultatif) | ouvrage existant concerné |
| `repere` | `hauteur_classe` | `cheville` \| `genou` \| `taille` \| `poitrine` \| `tete` |
| | `duree` | `heures` \| `jour` \| `jours` \| `inconnu` |
| | `date_episode` | `AAAA-MM-JJ` |
| | `date_precision` | `jour` \| `semaine` |
| `situation` | `type_situation` | `eau_rue` \| `eau_maison` \| `route_coupee` \| `debordement` \| `glissement` |
| | `hauteur_classe` (absent pour `glissement`) | comme ci-dessus |
| `assistance` | `type_besoin` | `evacuation` \| `abri` \| `eau` \| `nourriture` |
| | `nb_personnes` | entier, 1 à 50 |
| | `personne_vulnerable` | booléen |

Les demandes d'assistance ne sont **jamais publiques** : seuls le demandeur (même `appareil`),
le personnel et le service à qui elles sont transmises les lisent (RM05, données sensibles).
Leur avancement se lit dans les champs `statut` puis `suivi` (§2.9).

**Sous-collection `signalements/{id}/confirmations/{appareil}`** — `{ cree_le }`.
L'identifiant du document **est** l'uid de l'appareil : une seule confirmation par appareil,
garantie par la base (TR02, test T02). Une fonction serveur recompte `confirmations`.

### 2.2 `ouvrages` — inventaire du drainage (PR02, PR03)

| Champ | Type | Description |
|---|---|---|
| `type` | `caniveau` \| `dalot` \| `canal` \| `exutoire` | |
| `nom` | string | repère lisible (« Rue du marché de Gesco ») |
| `position` | GeoPoint | |
| `zone_id` | string | |
| `etat` | `bouche` \| `ordures` \| `casse` \| `bon` | dernier état validé |
| `statut_traitement` | `signale` \| `transmis` \| `cure` \| `verifie` | cycle RM06 |
| `confirmations` | int | |
| `score_priorite` | number | calculé par une fonction serveur (D14) |
| `date_dernier_curage` | Timestamp \| null | |
| `source` | string | « Signalement d'habitant », « Relevé de terrain »… |
| `maj_le` | Timestamp | |

Sous-collection `ouvrages/{id}/historique/{auto}` : `{ date, texte, auteur_role, photo }`
(photos avant/après, PR03).

### 2.3 `vigilances` — relais SODEXAM (GE03)

| Champ | Type | Description |
|---|---|---|
| `niveau` | `jaune` \| `orange` \| `rouge` | |
| `phenomene` | string | « Fortes pluies » |
| `zones` | string[] | communes concernées |
| `reference_bulletin` | string non vide | **obligatoire** (RM01, RM03) |
| `debut`, `fin` | Timestamp | `fin` > `debut` (RM04) |
| `publiee_le` | Timestamp | |
| `auteur` | string | uid du compte administrateur |
| `auteur_nom` | string | nom affiché dans l'historique (GE21) |

### 2.4 `episodes` — crises (RM12, GE20)

`debut`, `fin` (null tant qu'ouvert), `statut` (`ouvert` \| `clos`), `vigilance_id`,
`zones` (string[]), `rapport` (map, généré à la clôture).

### 2.5 `abris` — sites de mise à l'abri (GE14)

`nom`, `position`, `zone_id`, `designe_par` (autorité, RM08), `ouvert` (bool), `capacite`,
`occupation` (int), `besoins` (string[]), `gestionnaire` (uid), `maj_le`.

### 2.6 Contenus gérés depuis le tableau de bord (TR07)

| Collection | Champs |
|---|---|
| `zones` | `code`, `nom`, `commune`, `centre` (GeoPoint), `seuil_pluie_24h_mm`, `pilote` (bool) |
| `consignes` | `phase` (`avant` \| `pendant` \| `apres`), `titre`, `texte`, `source`, `version` (Timestamp), `audio` (chemin, facultatif) |
| `numeros_urgence` | `service`, `numero`, `source`, `verifie_le` (Timestamp \| null : non appelable tant que null) |
| `previsions/{zone_id}` | `horaire_mm` (48 nombres), `quotidien_mm` (7 nombres), `debut`, `source`, `maj_le` — écrit par une fonction planifiée |

### 2.7 `comptes/{uid}` — personnel (TR05, TR06)

`pseudo`, `nom`, `role` (`administrateur` \| `moderateur` \| `agent_collectivite` \|
`gestionnaire_site` \| `service_partenaire`), `zones` (string[], périmètre de l'agent),
`site_id` (abri géré), `service` (pour un `service_partenaire` : `gspm`, `onpc`…), `actif`
(bool). **Aucun mot de passe ici** : Firebase Auth s'en charge.

### 2.8 `journal` — traçabilité (RM07)

`date`, `auteur` (uid), `auteur_nom`, `action`, `entite` (nom de collection), `entite_id`,
`detail`. **Écrit uniquement par les fonctions serveur** : personne ne peut le modifier.

### 2.9 Circuit d'une demande jusqu'au service (nouveau)

> **Danger immédiat : jamais par ce circuit.** L'habitant appelle le 180 directement (écran
> Urgence, deux gestes). Attendre une validation coûterait du temps vital (RM05). Chaque écran
> de demande le rappelle.

Pour tout le reste (`assistance`, et les `situation` qui demandent une intervention) :

| Étape | Qui | Champs écrits |
|---|---|---|
| 1. Envoi avec la position | habitant | document créé, `statut = en_attente` |
| 2. Validation | modérateur ou administrateur | `statut = valide`, `traite_le`, `traite_par` |
| 3. Transmission | modérateur ou administrateur | `service`, `suivi = transmis`, `transmis_le`, `transmis_par` |
| 4. Prise en charge | compte `service_partenaire` du service choisi | `suivi = pris_en_charge`, `suivi_maj_le` |
| 5. Clôture | même service | `suivi = resolu`, `suivi_maj_le` |

L'habitant voit chaque étape dans l'app (« Envoyée », « Vérifiée et transmise aux
sapeurs-pompiers », « Prise en charge », « Résolue » ; « Demande non retenue » si elle est
rejetée). Tant qu'aucun service n'est partenaire, l'équipe joue ce rôle en
démonstration (cahier §3.7). Codes de services proposés : `gspm`, `onpc`, `mairie`, `samu`,
`police` (à confirmer).

### 2.10 `capteurs` — capteurs de niveau d'eau (IOT01, IOT02)

| Champ | Type | Description |
|---|---|---|
| `type` | `niveau_eau` | |
| `position` | GeoPoint | |
| `zone_id` | string | |
| `ouvrage_id` | string \| null | ouvrage équipé |
| `hauteur_reference_cm` | number | hauteur du capteur au-dessus du fond, relevée à la pose |
| `seuil_alerte_cm`, `seuil_critique_cm` | number | fixés avec le gestionnaire de l'ouvrage |
| `statut` | `actif` \| `muet` \| `hors_service` | `muet` : aucun message depuis le délai fixé (RM14) |
| `dernier_message_le` | Timestamp \| null | |
| `batterie_pct` | number \| null | |
| `simule` | bool | `true` pour le simulateur : affiché « simulé » partout (RM16) |
| `cle_empreinte` | string | empreinte de la clé du capteur ; **jamais la clé elle-même** |

### 2.11 `capteurs/{id}/mesures/{auto}` — relevés

Format envoyé par le capteur (cahier §4.6.3) : `capteur_id`, `horodatage` (Timestamp),
`type` (`niveau_eau`), `valeur` (number), `unite` (`cm` \| `mm`), `batterie_pct`. Ajouté par
le serveur : `qualite` (`valide` \| `aberrante`). Une mesure `aberrante` (hors plage ou saut
brutal isolé) est exclue des règles (RM15).

### 2.12 `alertes` — dépassements à valider puis publier (RM13)

Une mesure de capteur ou une prévision de pluie n'est **jamais** une vigilance officielle :
un dépassement crée une alerte **à valider** par l'administrateur avant toute notification.

| Champ | Type | Description |
|---|---|---|
| `origine` | `capteur` \| `seuil_pluie` | |
| `niveau` | `alerte` \| `critique` | seuil franchi |
| `capteur_id` | string \| null | |
| `zone_id` | string | |
| `valeur`, `seuil` | number | ce qui a été mesuré ou prévu, et le seuil franchi |
| `statut` | `a_valider` \| `publiee` \| `ecartee` | créée `a_valider` |
| `cree_le` | Timestamp | |
| `traite_le`, `traite_par` | Timestamp, string \| null | décision de l'administrateur |
| `message` | string \| null | texte envoyé aux habitants, intitulé « Information », jamais « alerte officielle » (RM02) |

---

## 3. Qui peut faire quoi (règles Firestore à écrire)

| Collection | Habitant (anonyme) | Modérateur | Agent de collectivité | Gestionnaire de site | Administrateur |
|---|---|---|---|---|---|
| `signalements` | créer (son `appareil`, `statut = en_attente`) ; lire les siens et ceux `valide` (sauf `assistance`) | lire tout ; changer `statut`, `parent_id`, `traite_*` ; **transmettre** (`service`, `transmis_*`) | lire | lire `assistance` | tout |
| `…/confirmations` | créer **son** document | — | — | — | tout |
| `ouvrages` | lire | lire | `transmis → cure` dans ses `zones` (RM06) | lire | tout |
| `vigilances` | lire | lire | lire | lire | **créer** (RM03) |
| `episodes` | lire | lire | lire | lire | ouvrir, clore |
| `abris` | lire | lire | lire | modifier **son** site | tout |
| `zones`, `consignes`, `numeros_urgence`, `previsions` | lire | lire | lire | lire | écrire (sauf `previsions` : serveur) |
| `capteurs` | lire (sans `cle_empreinte`) | lire | lire | lire | tout |
| `…/mesures` | lire | lire | lire | lire | lire (écrites **uniquement** par la fonction `recevoirMesure`) |
| `alertes` | lire celles `publiee` | lire | lire | lire | **publier** ou écarter (RM13) |
| `comptes` | — | lire le sien | lire le sien | lire le sien | tout |
| `journal` | — | lire | lire | lire | lire |

**Service partenaire** (`role = service_partenaire`) : lit **uniquement** les `signalements`
dont `service` est le sien, et ne peut modifier que `suivi` et `suivi_maj_le`. Il ne voit ni
les autres demandes, ni les comptes, ni le journal.

Chaque refus côté serveur est journalisé (test T27). Les droits de l'interface ne sont
qu'un confort : **seules ces règles protègent les données** (ENF05).

---

## 4. Fonctions serveur attendues

| Fonction | Déclencheur | Rôle |
|---|---|---|
| `compterConfirmations` | création dans `…/confirmations` | met à jour `confirmations` ; passe à `valide` au seuil D15 (2) si pas de doute |
| `journaliser` | toute écriture du personnel | ajoute une ligne à `journal` |
| `publierVigilance` | création dans `vigilances` | ouvre l'épisode (RM12), calcule les points à surveiller (GE07), notifie `zone_<code>` (GE04) |
| `cloturerEpisode` | `episodes.statut → clos` | fait expirer les situations, génère le `rapport` (GE20), recalcule `score_priorite` |
| `mettreAJourPrevisions` | planifiée (toutes les heures) | appelle Open-Meteo, écrit `previsions` ; si un seuil de pluie est dépassé, crée une `alerte` `seuil_pluie` **à valider** (GE05) |
| `transmettre` | `signalements.service` renseigné | notifie le compte du service choisi ; journalise |
| `recevoirMesure` | HTTPS, appelée par le capteur avec **sa** clé | vérifie la clé (refus journalisé, T32), écrit la mesure, la marque `aberrante` si besoin (RM15), met à jour `dernier_message_le` et `batterie_pct` ; au-delà d'un seuil, crée une `alerte` `capteur` à valider et un point à surveiller (RM13, T34) |
| `surveillerCapteurs` | planifiée | passe en `muet` un capteur silencieux depuis le délai fixé et le signale au tableau de bord (RM14, T35) |
| `publierAlerte` | `alertes.statut → publiee` | notifie `zone_<code>` avec un message intitulé « Information » (RM02, GE04) |
| `assistant` | HTTPS appelable, appareil authentifié (anonyme) | répond aux questions des habitants avec l'IA (§4.1) ; **la clé de l'IA reste sur le serveur** |

### 4.1 Fonction `assistant` — l'assistant des habitants

L'app n'embarque **aucune clé d'IA** : une clé dans une application se récupère facilement.
Elle appelle cette fonction, qui interroge le modèle et renvoie une réponse courte.

**Requête** (envoyée par l'app)

```json
{
  "question": "Où m'abriter ?",
  "historique": [{ "role": "habitant", "texte": "…" }, { "role": "assistant", "texte": "…" }],
  "contexte": {
    "quartier": "Gesco (Yopougon)",
    "vigilance": { "niveau": "orange", "phenomene": "Fortes pluies", "fin": "2026-11-14T18:00:00Z", "reference_bulletin": "…" },
    "pluie_48h_mm": 62,
    "abri_proche": { "nom": "École primaire de Gesco", "places": 80, "distance_m": 350 },
    "informations": ["Information FloodCi : …"],
    "fiches": { "Avant": [{ "titre": "…", "texte": "…" }] }
  }
}
```

**Réponse**

```json
{ "texte": "…", "actions": ["abris"], "source": "Abri désigné par la mairie de Yopougon" }
```

`actions` ne contient que des valeurs de la liste fermée `action_assistant`
(`urgence`, `abris`, `pluie`, `vigilance`, `signaler`, `conseils`, `carte`) : la fonction
retire toute autre valeur, pour qu'une réponse de l'IA ne puisse rien ouvrir d'autre.

**Règles à appliquer dans la fonction**

1. **Le danger immédiat ne l'atteint jamais** : l'app répond elle-même « appelez le 180 »
   avant tout appel (RM05). Par prudence, si la question décrit quand même un danger, la
   fonction renvoie `actions: ["urgence"]`.
2. **Répondre à partir du `contexte` seulement** : aucune vigilance, aucun chiffre, aucun
   abri inventé. Sans information, le dire et renvoyer vers l'écran concerné (RM02).
3. Réponses **courtes** (3 phrases au plus), en français simple, tutoiement interdit.
4. Limite par appareil (par exemple 30 questions par heure) et journal anonyme des erreurs,
   sans le texte des questions (données personnelles possibles).
5. Délai : l'app abandonne au bout de 20 s et répond avec l'assistant local.

**Modèle** : Claude (Anthropic), via le SDK officiel `@anthropic-ai/sdk` dans une fonction
Firebase en TypeScript, modèle `claude-opus-5-5`, clé dans les secrets Firebase
(`ANTHROPIC_API_KEY`), jamais dans le dépôt. Activer le repli serveur prévu par l'API en cas
de refus (`fallbacks: "default"`), et lire `stop_reason` avant le texte : en cas de refus ou
d'erreur, renvoyer une erreur pour que l'app réponde localement. Le texte d'instructions
(prompt) et les fiches de conseils viennent de Mira.

---

## 5. Exemples

**Caniveau bouché envoyé par l'app**

```json
{
  "id": "6f1d3c2e-8b0a-4c1e-9b7d-2a5f0e9c4d11",
  "type": "ouvrage",
  "details": { "type_ouvrage": "caniveau", "etat": "bouche" },
  "position": { "latitude": 5.35370, "longitude": -4.07610 },
  "zone_id": "gesco",
  "cree_le": "2026-11-12T09:41:00Z",
  "appareil": "uid-anonyme-firebase",
  "photo": "photos/6f1d3c2e-8b0a-4c1e-9b7d-2a5f0e9c4d11.jpg",
  "statut": "en_attente",
  "confirmations": 0
}
```

**Demande d'aide, validée puis transmise aux pompiers**

```json
{
  "type": "assistance",
  "details": { "type_besoin": "evacuation", "nb_personnes": 4, "personne_vulnerable": true },
  "statut": "valide",
  "service": "gspm",
  "suivi": "pris_en_charge",
  "transmis_le": "2026-11-12T10:02:00Z",
  "transmis_par": "uid-moderateur"
}
```

**Mesure envoyée par un capteur** (vers `recevoirMesure`, clé du capteur dans l'en-tête)

```json
{
  "capteur_id": "CAP-ATT-001",
  "horodatage": "2026-06-14T03:20:00Z",
  "type": "niveau_eau",
  "valeur": 42.5,
  "unite": "cm",
  "batterie_pct": 87
}
```

**Alerte créée par le serveur, en attente de l'administrateur**

```json
{
  "origine": "capteur",
  "niveau": "alerte",
  "capteur_id": "CAP-ATT-001",
  "zone_id": "banco",
  "valeur": 42.5,
  "seuil": 40,
  "statut": "a_valider",
  "cree_le": "2026-06-14T03:20:05Z",
  "message": null
}
```

---

## 6. Points à trancher ensemble

1. **Seuil de confirmations (D15)** : 2 appareils distincts proposés. Ou bien tout passe par
   le modérateur (demande de la cheffe de projet) ? Si oui, `compterConfirmations` ne change
   plus le `statut`.
2. **Durée de conservation (D11)** : proposition 30 jours pour les situations après clôture,
   1 an pour ouvrages et repères anonymes.
3. **Zones** : codes définitifs des communes pilotes (D02).
4. **Plan Firebase** : les fonctions serveur demandent le forfait Blaze (D06).
5. **Services** : liste et codes définitifs (`gspm`, `onpc`, `mairie`, `samu`, `police`), et
   qui joue chaque service en démonstration.
6. **Seuil de pluie (GE05)** : le cahier prévoyait une « information » envoyée automatiquement ;
   la v0.2 la fait valider par l'administrateur, comme les capteurs (RM13). À confirmer.
7. **Capteurs** : délai au-delà duquel un capteur est « muet » (RM14), plage de valeurs
   physiques et saut jugé « aberrant » (RM15) — à fixer avec Nohon.
8. **Assistant IA** : coût mensuel acceptable (il fixe la limite par appareil), texte
   d'instructions validé par Mira, et faut-il garder les conversations (proposition : non).
9. **Règles Firestore (écarts provisoires, sans Blaze)** : `firebase/firestore.rules` laisse le
   personnel ajouter ses propres lignes au `journal` (jamais les modifier) tant qu'aucune
   fonction ne l'écrit ; et `cle_empreinte` est interdite dans `capteurs` (un champ ne peut
   pas être caché à la lecture) : elle ira dans une collection lue par le serveur seul. Le
   modérateur fait aussi passer un ouvrage `signale → transmis` et `cure → verifie`, comme le
   tableau de bord. Un habitant ne réécrit pas un signalement déjà reçu : l'app vérifie qu'il
   existe avant de le renvoyer.
