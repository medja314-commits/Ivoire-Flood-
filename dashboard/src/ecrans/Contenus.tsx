import { Pencil, Plus, Trash2, Upload } from 'lucide-react';
import { useState, type FormEvent } from 'react';
import { nomZone, type Abri, type Consigne, type NumeroUrgence, type ZoneContenu } from '../contrat';
import { peutPublierVigilance } from '../auth/comptes';
import { useCompte } from '../auth/Session';
import { contenusDemo, erreursContenu, zonesDepart, LIBELLE_COLLECTION, type CollectionContenu, type ElementContenu } from '../donnees/contenus';
import { CONTENUS_SYNCHRONISES } from '../donnees/synchro';
import { useMagasin } from '../donnees/Magasin';
import { formatDate } from '../donnees/regles';

/** Un champ du formulaire : tout est saisi en texte, puis converti. */
interface Champ {
  cle: string;
  libelle: string;
  genre?: 'nombre' | 'case' | 'long' | 'phase' | 'zone';
  aide?: string;
  /** Champ figé une fois l'élément créé (identifiant). */
  fige?: boolean;
}

const CHAMPS: Record<CollectionContenu, Champ[]> = {
  zones: [
    { cle: 'code', libelle: 'Code', aide: 'ex. abobo_baoule', fige: true },
    { cle: 'nom', libelle: 'Nom' },
    { cle: 'commune', libelle: 'Commune' },
    { cle: 'seuil_pluie_24h_mm', libelle: 'Seuil de pluie (mm en 24 h)', genre: 'nombre' },
    { cle: 'latitude', libelle: 'Latitude du centre', genre: 'nombre' },
    { cle: 'longitude', libelle: 'Longitude du centre', genre: 'nombre' },
    { cle: 'pilote', libelle: 'Zone pilote', genre: 'case' },
  ],
  consignes: [
    { cle: 'phase', libelle: 'Phase', genre: 'phase' },
    { cle: 'titre', libelle: 'Titre' },
    { cle: 'texte', libelle: 'Texte', genre: 'long' },
    { cle: 'source', libelle: 'Source officielle', aide: 'obligatoire (ONPC, GSPM, SODEXAM…)' },
  ],
  numeros_urgence: [
    { cle: 'service', libelle: 'Service' },
    { cle: 'numero', libelle: 'Numéro', aide: 'vide tant qu’il n’est pas connu' },
    { cle: 'source', libelle: 'Source' },
    { cle: 'verifie', libelle: 'Vérifié par deux sources officielles', genre: 'case', aide: 'sinon le numéro n’est pas appelable dans l’app' },
  ],
  abris: [
    { cle: 'nom', libelle: 'Nom du site' },
    { cle: 'designe_par', libelle: 'Désigné par', aide: 'autorité : mairie, préfecture…' },
    { cle: 'zone_id', libelle: 'Zone', genre: 'zone' },
    { cle: 'capacite', libelle: 'Capacité', genre: 'nombre' },
    { cle: 'latitude', libelle: 'Latitude', genre: 'nombre' },
    { cle: 'longitude', libelle: 'Longitude', genre: 'nombre' },
  ],
};

const PHASES = { avant: 'Avant', pendant: 'Pendant', apres: 'Après' } as const;

/** Élément du contrat → valeurs du formulaire. */
function versSaisie(c: CollectionContenu, e: ElementContenu | null): Record<string, string | boolean> {
  const s: Record<string, string | boolean> = {};
  for (const champ of CHAMPS[c]) s[champ.cle] = champ.genre === 'case' ? false : champ.genre === 'phase' ? 'avant' : '';
  if (!e) return s;
  const r = e as unknown as Record<string, unknown>;
  for (const champ of CHAMPS[c]) {
    if (champ.cle === 'latitude' || champ.cle === 'longitude') s[champ.cle] = String((r.centre ?? r.position) && ((r.centre ?? r.position) as Record<string, number>)[champ.cle]);
    else if (champ.cle === 'verifie') s.verifie = !!r.verifie_le;
    else s[champ.cle] = typeof r[champ.cle] === 'boolean' ? (r[champ.cle] as boolean) : String(r[champ.cle] ?? '');
  }
  return s;
}

/** Valeurs du formulaire → élément du contrat (les champs non saisis gardent leur valeur). */
function versElement(c: CollectionContenu, s: Record<string, string | boolean>, avant: ElementContenu | null): ElementContenu {
  const num = (k: string) => (String(s[k]).trim() === '' ? NaN : Number(s[k]));
  const txt = (k: string) => String(s[k] ?? '').trim();
  const id = avant?.id ?? `${c}-${Date.now()}`;
  switch (c) {
    case 'zones':
      return { id: avant?.id ?? txt('code'), code: avant ? (avant as ZoneContenu).code : txt('code'), nom: txt('nom'), commune: txt('commune'),
        centre: { latitude: num('latitude'), longitude: num('longitude') }, seuil_pluie_24h_mm: num('seuil_pluie_24h_mm'), pilote: !!s.pilote };
    case 'consignes':
      return { id, phase: s.phase as Consigne['phase'], titre: txt('titre'), texte: txt('texte'), source: txt('source'),
        version: new Date().toISOString(), audio: (avant as Consigne | null)?.audio ?? null };
    case 'numeros_urgence': {
      const ancien = avant as NumeroUrgence | null;
      return { id, service: txt('service'), numero: txt('numero'), source: txt('source'),
        verifie_le: s.verifie ? (ancien?.verifie_le ?? new Date().toISOString()) : null };
    }
    case 'abris': {
      const ancien = avant as Abri | null;
      return { id, nom: txt('nom'), designe_par: txt('designe_par'), zone_id: txt('zone_id'), capacite: num('capacite'),
        position: { latitude: num('latitude'), longitude: num('longitude') }, ouvert: ancien?.ouvert ?? false,
        occupation: ancien?.occupation ?? 0, besoins: ancien?.besoins ?? [], gestionnaire: ancien?.gestionnaire ?? null,
        maj_le: new Date().toISOString() };
    }
  }
}

/**
 * Contenus de l'app modifiables sans nouvelle version (TR07) : zones,
 * consignes, numéros d'urgence et sites d'abri. L'app les reçoit à sa
 * prochaine synchronisation (T28).
 */
export function Contenus() {
  const compte = useCompte();
  const [onglet, setOnglet] = useState<CollectionContenu>('consignes');
  const modifiable = peutPublierVigilance(compte);
  return (
    <>
      <h1>Contenus de l'application</h1>
      <p className="aide">
        Ce qui s'affiche dans l'app, modifiable sans nouvelle version : elle le reçoit à sa prochaine synchronisation.{' '}
        {modifiable ? 'Chaque modification est inscrite au journal.' : 'Seul un administrateur peut modifier.'}
      </p>
      <div className="puces" role="group" aria-label="Type de contenu">
        {(Object.keys(LIBELLE_COLLECTION) as CollectionContenu[]).map((c) => (
          <button key={c} className="puce" aria-pressed={onglet === c} onClick={() => setOnglet(c)}>
            {LIBELLE_COLLECTION[c]}
          </button>
        ))}
      </div>
      <Liste key={onglet} collection={onglet} modifiable={modifiable} />
    </>
  );
}

function resume(c: CollectionContenu, e: ElementContenu): { titre: string; detail: string } {
  switch (c) {
    case 'zones': {
      const z = e as ZoneContenu;
      return { titre: `${z.nom} (${z.commune})`, detail: `code ${z.code} · seuil ${z.seuil_pluie_24h_mm} mm/24 h${z.pilote ? ' · zone pilote' : ''}` };
    }
    case 'consignes': {
      const k = e as Consigne;
      return { titre: `${PHASES[k.phase]} · ${k.titre}`, detail: `${k.texte} — Source : ${k.source} · version du ${formatDate(k.version)}` };
    }
    case 'numeros_urgence': {
      const n = e as NumeroUrgence;
      return {
        titre: `${n.service} : ${n.numero || 'à compléter'}`,
        detail: n.verifie_le ? `Vérifié le ${formatDate(n.verifie_le)} · ${n.source}` : `Non appelable dans l’app tant qu’il n’est pas vérifié · ${n.source}`,
      };
    }
    case 'abris': {
      const a = e as Abri;
      return { titre: a.nom, detail: `${nomZone(a.zone_id)} · désigné par ${a.designe_par} · ${a.capacite} places` };
    }
  }
}

function Liste({ collection, modifiable }: { collection: CollectionContenu; modifiable: boolean }) {
  const { etat, envoyer } = useMagasin();
  const auteur = useCompte();
  const elements = etat[collection] as ElementContenu[];
  const [edition, setEdition] = useState<ElementContenu | 'nouveau' | null>(null);
  // Contenus de départ absents de la base (vide, ou chargement interrompu).
  const presents = new Set(elements.map((e) => e.id));
  const manquants = CONTENUS_SYNCHRONISES.includes(collection)
    ? (collection === 'zones' ? zonesDepart() : (contenusDemo(new Date())[collection] as ElementContenu[])).filter((e) => !presents.has(e.id))
    : [];

  return (
    <div className="liste" style={{ marginTop: 16 }}>
      {modifiable && edition === null && (
        <button className="bouton valider" style={{ alignSelf: 'flex-start' }} onClick={() => setEdition('nouveau')}>
          <Plus size={16} aria-hidden /> Ajouter
        </button>
      )}
      {edition === 'nouveau' && <Formulaire collection={collection} element={null} fermer={() => setEdition(null)} />}
      {modifiable && auteur.uid && manquants.length > 0 && (
        <div className="carte">
          <p className="secondaire">
            {elements.length === 0
              ? 'La base ne contient encore aucun élément ici. Vous pouvez y charger les contenus de départ (textes provisoires, à faire valider), puis les modifier un par un.'
              : `${manquants.length} élément(s) de départ ne sont pas dans la base (par exemple si un chargement a été interrompu).`}{' '}
            Gardez la page ouverte quelques secondes après le clic, le temps que tout soit enregistré.
          </p>
          <button
            className="bouton valider"
            onClick={() => {
              for (const element of manquants) {
                envoyer({ type: 'enregistrerContenu', collection, element, auteur });
              }
            }}
          >
            <Upload size={16} aria-hidden /> {elements.length === 0 ? 'Charger les contenus de départ' : `Ajouter les ${manquants.length} manquants`}
          </button>
        </div>
      )}
      {elements.map((e) => {
        const r = resume(collection, e);
        return edition !== 'nouveau' && edition?.id === e.id ? (
          <Formulaire key={e.id} collection={collection} element={e} fermer={() => setEdition(null)} />
        ) : (
          <article key={e.id} className="carte journal-ligne" aria-label={r.titre}>
            <span>
              <strong>{r.titre}</strong>
              <div className="secondaire">{r.detail}</div>
            </span>
            {modifiable && (
              <span className="actions">
                <button className="puce" onClick={() => setEdition(e)} aria-label={`Modifier : ${r.titre}`}>
                  <Pencil size={14} aria-hidden /> Modifier
                </button>
                <button className="puce" onClick={() => envoyer({ type: 'supprimerContenu', collection, id: e.id, auteur })} aria-label={`Supprimer : ${r.titre}`}>
                  <Trash2 size={14} aria-hidden /> Supprimer
                </button>
              </span>
            )}
          </article>
        );
      })}
    </div>
  );
}

function Formulaire({ collection, element, fermer }: { collection: CollectionContenu; element: ElementContenu | null; fermer: () => void }) {
  const { etat, envoyer } = useMagasin();
  const auteur = useCompte();
  const [saisie, setSaisie] = useState(() => versSaisie(collection, element));
  const [erreurs, setErreurs] = useState<string[]>([]);

  function enregistrer(ev: FormEvent) {
    ev.preventDefault();
    const nouvel = versElement(collection, saisie, element);
    const liste = etat[collection] as ElementContenu[];
    const e = erreursContenu(collection, nouvel as unknown as Record<string, unknown>, liste);
    if (collection === 'zones' && (!Number.isFinite((nouvel as ZoneContenu).centre.latitude) || !Number.isFinite((nouvel as ZoneContenu).centre.longitude))) {
      e.push('Le centre (latitude, longitude) est obligatoire.');
    }
    setErreurs(e);
    if (e.length > 0) return;
    envoyer({ type: 'enregistrerContenu', collection, element: nouvel, auteur });
    fermer();
  }

  return (
    <form className="carte" onSubmit={enregistrer} aria-label={element ? 'Modifier' : 'Ajouter'}>
      <h2>{element ? 'Modifier' : 'Ajouter'} · {LIBELLE_COLLECTION[collection]}</h2>
      <div className="grille-poids">
        {CHAMPS[collection].map((c) => (
          <label key={c.cle} className="champ" style={c.genre === 'long' ? { gridColumn: '1 / -1' } : undefined}>
            <span className="libelle">{c.libelle}</span>
            {c.genre === 'case' ? (
              <input type="checkbox" checked={!!saisie[c.cle]} onChange={(e) => setSaisie({ ...saisie, [c.cle]: e.target.checked })} />
            ) : c.genre === 'phase' ? (
              <select value={String(saisie[c.cle])} onChange={(e) => setSaisie({ ...saisie, [c.cle]: e.target.value })}>
                {Object.entries(PHASES).map(([v, l]) => <option key={v} value={v}>{l}</option>)}
              </select>
            ) : c.genre === 'zone' ? (
              <select value={String(saisie[c.cle])} onChange={(e) => setSaisie({ ...saisie, [c.cle]: e.target.value })}>
                <option value="">Choisir…</option>
                {etat.zones.map((z) => <option key={z.code} value={z.code}>{z.nom} ({z.commune})</option>)}
              </select>
            ) : c.genre === 'long' ? (
              <textarea rows={3} value={String(saisie[c.cle])} onChange={(e) => setSaisie({ ...saisie, [c.cle]: e.target.value })} />
            ) : (
              <input
                type={c.genre === 'nombre' ? 'number' : 'text'}
                step="any"
                value={String(saisie[c.cle])}
                disabled={!!element && c.fige}
                onChange={(e) => setSaisie({ ...saisie, [c.cle]: e.target.value })}
              />
            )}
            {c.aide && <small>{c.aide}</small>}
          </label>
        ))}
      </div>
      {erreurs.length > 0 && (
        <ul className="erreurs" role="alert">
          {erreurs.map((e) => <li key={e}>{e}</li>)}
        </ul>
      )}
      <div className="actions">
        <button type="button" className="bouton rejeter" onClick={fermer}>Annuler</button>
        <button type="submit" className="bouton valider">Enregistrer</button>
      </div>
    </form>
  );
}
