"""Dépose un brouillon de vigilance SODEXAM dans FloodCi (collection `brouillons_vigilance`).

Appelé par Hermes Agent après avoir lu un bulletin (image ou texte). Le brouillon n'est
JAMAIS visible des habitants : l'administrateur le relit dans le tableau de bord et publie
lui-même. Le compte utilisé (rôle `agent_import`) ne peut rien faire d'autre (règles Firestore).

Usage :
    python floodci_brouillon.py --fichier bulletin.json [--essai]
    python floodci_brouillon.py --verifier       (teste la connexion, n'écrit rien)

Format du JSON :
    {
      "niveau": "jaune" | "orange" | "rouge",
      "phenomene": "Fortes pluies",                    (facultatif)
      "communes": ["Cocody", "Yopougon"],
      "debut": "2026-11-28T06:00",                      (heure d'Abidjan = GMT)
      "fin": "2026-11-29T06:00",
      "reference_bulletin": "N° 112/2026",              (facultatif, "" si absente)
      "source": "Image reçue sur Telegram le 28/11",
      "extrait": "Texte lu sur le bulletin…"            (facultatif)
    }

Identifiants (jamais dans le code) : variables FLOODCI_AGENT_EMAIL et
FLOODCI_AGENT_MOT_DE_PASSE, lues dans l'environnement ou dans %LOCALAPPDATA%\\hermes\\.env.
La clé web Firebase (publique) : FLOODCI_API_KEY, sinon lue dans dashboard/.env.local.

Bibliothèque standard uniquement : rien à installer.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import unicodedata
import urllib.error
import urllib.request
import uuid
from datetime import datetime, timezone
from pathlib import Path

PROJET = os.environ.get("FLOODCI_PROJET", "ivoireflood")
ICI = Path(__file__).resolve().parent

COMMUNES = [
    "Abobo", "Adjamé", "Anyama", "Attécoubé", "Bingerville", "Cocody", "Koumassi",
    "Marcory", "Plateau", "Port-Bouët", "Songon", "Treichville", "Yopougon",
]
NIVEAUX = {"jaune", "orange", "rouge"}


def simplifier(t: str) -> str:
    t = unicodedata.normalize("NFD", t.strip().lower())
    return "".join(c for c in t if unicodedata.category(c) != "Mn" and c.isalnum())


PAR_NOM = {simplifier(c): c for c in COMMUNES}


def commune_officielle(nom: str) -> str:
    """« port bouet » → « Port-Bouët ». Une commune inconnue est gardée telle quelle :
    le tableau de bord la signale à l'administrateur au lieu de la perdre."""
    return PAR_NOM.get(simplifier(nom), nom.strip())


def lire_env_fichier(chemin: Path, prefixe: str) -> dict[str, str]:
    valeurs: dict[str, str] = {}
    try:
        for ligne in chemin.read_text(encoding="utf-8").splitlines():
            ligne = ligne.strip()
            if not ligne.startswith(prefixe) or "=" not in ligne:
                continue
            cle, val = ligne.split("=", 1)
            valeurs[cle.strip()] = val.strip().strip('"').strip("'")
    except OSError:
        pass
    return valeurs


def config() -> dict[str, str]:
    c: dict[str, str] = {}
    hermes_env = Path(os.environ.get("LOCALAPPDATA", "")) / "hermes" / ".env"
    c.update(lire_env_fichier(hermes_env, "FLOODCI_"))
    c.update({k: v for k, v in os.environ.items() if k.startswith("FLOODCI_")})
    if not c.get("FLOODCI_API_KEY"):
        tdb = lire_env_fichier(ICI.parent.parent / "dashboard" / ".env.local", "VITE_FIREBASE_API_KEY")
        if tdb.get("VITE_FIREBASE_API_KEY"):
            c["FLOODCI_API_KEY"] = tdb["VITE_FIREBASE_API_KEY"]
    manquants = [k for k in ("FLOODCI_AGENT_EMAIL", "FLOODCI_AGENT_MOT_DE_PASSE", "FLOODCI_API_KEY") if not c.get(k)]
    if manquants:
        sortir(f"ERREUR : configuration manquante ({', '.join(manquants)}).")
    return c


def sortir(message: str, code: int = 1) -> None:
    print(message)
    sys.exit(code)


def requete(url: str, corps: dict, jeton: str | None = None) -> dict:
    entetes = {"Content-Type": "application/json"}
    if jeton:
        entetes["Authorization"] = f"Bearer {jeton}"
    req = urllib.request.Request(url, data=json.dumps(corps).encode("utf-8"), headers=entetes, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.loads(r.read().decode("utf-8") or "{}")
    except urllib.error.HTTPError as e:
        detail = e.read().decode("utf-8", "replace")
        try:
            detail = json.loads(detail)["error"]["message"]
        except (ValueError, KeyError, TypeError):
            pass
        if e.code == 403 or "PERMISSION_DENIED" in str(detail):
            sortir("ERREUR : la base a refusé le brouillon (compte agent inactif, ou champ invalide).")
        if "INVALID_LOGIN_CREDENTIALS" in str(detail) or "INVALID_PASSWORD" in str(detail) or "EMAIL_NOT_FOUND" in str(detail):
            sortir("ERREUR : identifiants du compte agent refusés.")
        sortir(f"ERREUR : {e.code} {detail}")
    except urllib.error.URLError as e:
        sortir(f"ERREUR : pas de connexion ({e.reason}).")
    return {}


def connecter(c: dict[str, str]) -> tuple[str, str]:
    r = requete(
        f"https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key={c['FLOODCI_API_KEY']}",
        {"email": c["FLOODCI_AGENT_EMAIL"], "password": c["FLOODCI_AGENT_MOT_DE_PASSE"], "returnSecureToken": True},
    )
    return r["idToken"], r["localId"]


def date_utc(texte: str, champ: str) -> datetime:
    try:
        d = datetime.fromisoformat(texte.strip().replace("Z", "+00:00"))
    except (ValueError, AttributeError):
        sortir(f"ERREUR : « {champ} » doit être une date du type 2026-11-28T06:00.")
    # Abidjan est à GMT toute l'année : une heure sans fuseau est en UTC.
    return d.replace(tzinfo=timezone.utc) if d.tzinfo is None else d.astimezone(timezone.utc)


def preparer(b: dict) -> dict:
    niveau = str(b.get("niveau", "")).strip().lower()
    if niveau not in NIVEAUX:
        sortir("ERREUR : « niveau » doit être jaune, orange ou rouge (le vert n'est pas une vigilance).")
    communes = []
    for nom in b.get("communes") or []:
        if isinstance(nom, str) and nom.strip():
            n = commune_officielle(nom)
            if n not in communes:
                communes.append(n)
    if not communes:
        sortir("ERREUR : aucune commune d'Abidjan dans le bulletin.")
    debut, fin = date_utc(b.get("debut", ""), "debut"), date_utc(b.get("fin", ""), "fin")
    if fin <= debut:
        sortir("ERREUR : la fin doit être après le début.")
    source = str(b.get("source", "")).strip()
    if not source:
        sortir("ERREUR : « source » est obligatoire (d'où vient le bulletin).")
    return {
        "niveau": niveau,
        "phenomene": str(b.get("phenomene") or "Fortes pluies").strip()[:120],
        "zones": communes[:13],
        "debut": debut,
        "fin": fin,
        "reference_bulletin": str(b.get("reference_bulletin") or "").strip()[:120],
        "source": source[:300],
        "extrait": str(b.get("extrait") or "").strip()[:4000],
    }


def valeur(v) -> dict:
    if isinstance(v, datetime):
        return {"timestampValue": v.isoformat().replace("+00:00", "Z")}
    if isinstance(v, list):
        return {"arrayValue": {"values": [valeur(x) for x in v]}}
    return {"stringValue": str(v)}


def deposer(c: dict[str, str], brouillon: dict) -> str:
    jeton, uid = connecter(c)
    ident = uuid.uuid4().hex
    nom = f"projects/{PROJET}/databases/(default)/documents/brouillons_vigilance/{ident}"
    champs = {k: valeur(v) for k, v in brouillon.items()}
    champs["statut"] = valeur("a_valider")
    champs["cree_par"] = valeur(uid)
    requete(
        f"https://firestore.googleapis.com/v1/projects/{PROJET}/databases/(default)/documents:commit",
        {
            "writes": [
                {
                    "update": {"name": nom, "fields": champs},
                    # Heure du serveur, exigée par les règles (cree_le == request.time).
                    "updateTransforms": [{"fieldPath": "cree_le", "setToServerValue": "REQUEST_TIME"}],
                    "currentDocument": {"exists": False},
                }
            ]
        },
        jeton,
    )
    return ident


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--fichier", help="JSON du bulletin lu (sinon lu sur l'entrée standard)")
    p.add_argument("--essai", action="store_true", help="vérifie et affiche, sans rien envoyer")
    p.add_argument("--verifier", action="store_true", help="teste la connexion du compte agent")
    a = p.parse_args()

    if a.verifier:
        connecter(config())
        sortir("OK : compte agent connecté à FloodCi.", 0)

    texte = Path(a.fichier).read_text(encoding="utf-8") if a.fichier else sys.stdin.read()
    try:
        b = json.loads(texte)
    except ValueError:
        sortir("ERREUR : le bulletin n'est pas un JSON valide.")
    brouillon = preparer(b)
    inconnues = [z for z in brouillon["zones"] if z not in COMMUNES]
    resume = (
        f"{brouillon['niveau']} · {', '.join(brouillon['zones'])} · "
        f"du {brouillon['debut']:%d/%m %H:%M} au {brouillon['fin']:%d/%m %H:%M} (GMT)"
    )
    if a.essai:
        sortir(f"ESSAI (rien envoyé) : {resume}", 0)
    ident = deposer(config(), brouillon)
    print(f"OK : brouillon déposé ({resume}), en attente de l'administrateur. Réf. {ident[:8]}.")
    if not brouillon["reference_bulletin"]:
        print("À SIGNALER : référence du bulletin non trouvée, l'administrateur devra la compléter.")
    if inconnues:
        print(f"À SIGNALER : communes non reconnues : {', '.join(inconnues)}.")


if __name__ == "__main__":
    main()
