import { useEffect, useState, type FormEvent } from 'react';
import { LIBELLE_NIVEAU, type BrouillonVigilance, type NiveauVigilance, type Vigilance } from '../contrat';
import { peutPublierVigilance } from '../auth/comptes';
import { useCompte } from '../auth/Session';
import { useMagasin } from '../donnees/Magasin';
import { COMMUNES } from '../donnees/etat';
import { erreursPublication, estEnCours, formatDate } from '../donnees/regles';

const NIVEAUX: NiveauVigilance[] = ['jaune', 'orange', 'rouge'];
const DUREES_H = [12, 24, 48, 72];

/**
 * Relais des vigilances SODEXAM (GE03) : seul l'administrateur publie, avec la
 * référence du bulletin, les communes et une durée (RM01, RM03, RM04).
 * L'historique garde chaque vigilance avec son auteur (GE21).
 */
export function Vigilances() {
  const { etat } = useMagasin();
  const compte = useCompte();
  const enCours = etat.vigilances.filter((v) => estEnCours(v.debut, v.fin));
  const admin = peutPublierVigilance(compte);
  const aValider = etat.brouillons.filter((b) => b.statut === 'a_valider');
  // Brouillon de l'agent IA repris dans le formulaire.
  const [repris, setRepris] = useState<BrouillonVigilance | null>(null);
  return (
    <>
      <h1>Vigilances SODEXAM</h1>
      <p className="aide">Recopiez le bulletin officiel : IvoireFlood relaie, il n'émet aucune vigilance.</p>
      <div className="deux-colonnes">
        {admin ? (
          <div>
            {aValider.length > 0 && <Brouillons brouillons={aValider} repris={repris} reprendre={setRepris} />}
            <Formulaire brouillon={repris} fini={() => setRepris(null)} />
          </div>
        ) : (
          <div className="carte" role="note">
            <h2>Publication réservée</h2>
            <p className="secondaire">Seul un administrateur publie les vigilances SODEXAM. Vous pouvez consulter celles en cours et l'historique.</p>
          </div>
        )}
        <section>
          <h2>En cours</h2>
          <div className="liste">
            {enCours.length === 0 && <div className="carte secondaire">Aucune vigilance en cours.</div>}
            {enCours.map((v) => <LigneVigilance key={v.id} v={v} />)}
          </div>
          <h2 style={{ marginTop: 24 }}>Historique</h2>
          <div className="liste">
            {etat.vigilances.length === 0 && <p className="secondaire">Rien de publié pour l'instant.</p>}
            {etat.vigilances.map((v) => <LigneVigilance key={v.id} v={v} />)}
          </div>
        </section>
      </div>
    </>
  );
}

/**
 * Bulletins lus par l'agent IA (Hermes) : rien n'est publié tant que
 * l'administrateur n'a pas relu le brouillon, complété et cliqué Publier.
 */
function Brouillons({
  brouillons,
  repris,
  reprendre,
}: {
  brouillons: BrouillonVigilance[];
  repris: BrouillonVigilance | null;
  reprendre: (b: BrouillonVigilance | null) => void;
}) {
  const { envoyer } = useMagasin();
  const auteur = useCompte();
  return (
    <section className="carte" aria-label="Bulletins lus par l'agent IA" style={{ marginBottom: 16 }}>
      <h2>Bulletins lus par l'agent IA · {brouillons.length} à vérifier</h2>
      <p className="secondaire">
        Lecture automatique : elle peut se tromper. Comparez avec le bulletin officiel SODEXAM avant de publier.
      </p>
      <div className="liste">
        {brouillons.map((b) => (
          <div key={b.id} className={`carte vigilance ${b.niveau}`} aria-current={repris?.id === b.id || undefined}>
            <div className="titre-ligne">
              {LIBELLE_NIVEAU[b.niveau]} · {b.phenomene} · {b.zones.join(', ')}
            </div>
            <div className="secondaire">Du {formatDate(b.debut)} au {formatDate(b.fin)}</div>
            <div className="secondaire">
              {b.reference_bulletin ? `Bulletin ${b.reference_bulletin}` : <span className="a-verifier">Référence du bulletin à compléter</span>}
              {' · '}
              {b.source} · lu le {formatDate(b.cree_le)}
            </div>
            {b.extrait && (
              <details>
                <summary className="secondaire">Ce que l'agent a lu</summary>
                <p className="secondaire" style={{ whiteSpace: 'pre-wrap' }}>{b.extrait}</p>
              </details>
            )}
            <div className="actions" style={{ marginTop: 8 }}>
              <button type="button" className="bouton valider" onClick={() => reprendre(b)}>
                {repris?.id === b.id ? 'Repris dans le formulaire' : 'Vérifier et publier'}
              </button>
              <button
                type="button"
                className="bouton rejeter"
                onClick={() => {
                  if (repris?.id === b.id) reprendre(null);
                  envoyer({ type: 'traiterBrouillon', id: b.id, statut: 'ecarte', auteur });
                }}
              >
                Écarter
              </button>
            </div>
          </div>
        ))}
      </div>
    </section>
  );
}

function Formulaire({ brouillon, fini }: { brouillon: BrouillonVigilance | null; fini: () => void }) {
  const { envoyer } = useMagasin();
  const auteur = useCompte();
  const [niveau, setNiveau] = useState<NiveauVigilance>('jaune');
  const [communes, setCommunes] = useState<string[]>([]);
  const [dureeH, setDureeH] = useState(24);
  const [phenomene, setPhenomene] = useState('Fortes pluies');
  const [reference, setReference] = useState('');
  const [erreurs, setErreurs] = useState<string[]>([]);
  const [publiee, setPubliee] = useState(false);
  // Période exacte du bulletin repris ; null = durée à partir de maintenant.
  const [periode, setPeriode] = useState<{ debut: Date; fin: Date } | null>(null);
  const [ignorees, setIgnorees] = useState<string[]>([]);

  useEffect(() => {
    if (!brouillon) {
      setPeriode(null);
      setIgnorees([]);
      return;
    }
    setNiveau(brouillon.niveau);
    setPhenomene(brouillon.phenomene);
    setReference(brouillon.reference_bulletin);
    // Seules les 13 communes connues sont gardées ; les autres sont signalées.
    setCommunes(brouillon.zones.filter((z) => COMMUNES.includes(z)));
    setIgnorees(brouillon.zones.filter((z) => !COMMUNES.includes(z)));
    setPeriode({ debut: new Date(brouillon.debut), fin: new Date(brouillon.fin) });
    setErreurs([]);
    setPubliee(false);
  }, [brouillon]);

  function basculer(c: string) {
    setCommunes((l) => (l.includes(c) ? l.filter((x) => x !== c) : [...l, c]));
  }

  function publier(e: FormEvent) {
    e.preventDefault();
    const debut = periode?.debut ?? new Date();
    const fin = periode?.fin ?? new Date(debut.getTime() + dureeH * 3_600_000);
    const saisie = { niveau, phenomene, zones: communes, debut, fin, referenceBulletin: reference };
    const e2 = erreursPublication(saisie);
    setErreurs(e2);
    setPubliee(e2.length === 0);
    if (e2.length === 0) {
      // Un identifiant par publication : même appelée deux fois, l'écriture n'en crée qu'une.
      const id = crypto.randomUUID();
      envoyer({ type: 'publier', saisie, auteur, id });
      if (brouillon) {
        envoyer({ type: 'traiterBrouillon', id: brouillon.id, statut: 'publie', vigilanceId: id, auteur });
        fini();
      }
      setReference('');
      setCommunes([]);
      setPeriode(null);
      setIgnorees([]);
    }
  }

  return (
    <form className="carte" onSubmit={publier} aria-label="Publier une vigilance">
      <h2>Publier une vigilance</h2>
      {brouillon && (
        <p className="a-verifier" role="status">
          Pré-rempli par l'agent IA ({brouillon.source}). Vérifiez chaque champ avec le bulletin officiel.
        </p>
      )}
      <div className="champ">
        <span className="libelle">Niveau</span>
        <div className="puces" role="group" aria-label="Niveau">
          {NIVEAUX.map((n) => (
            <button type="button" key={n} className="puce" aria-pressed={niveau === n} onClick={() => setNiveau(n)}>
              {LIBELLE_NIVEAU[n]}
            </button>
          ))}
        </div>
      </div>
      <div className="champ">
        <span className="libelle">Communes concernées</span>
        {ignorees.length > 0 && (
          <p className="a-verifier" style={{ margin: '0 0 6px' }}>
            Lu par l'agent mais hors des 13 communes : {ignorees.join(', ')}. À vérifier.
          </p>
        )}
        <div className="puces" role="group" aria-label="Communes">
          {COMMUNES.map((c) => (
            <button type="button" key={c} className="puce" aria-pressed={communes.includes(c)} onClick={() => basculer(c)}>
              {c}
            </button>
          ))}
        </div>
      </div>
      <div className="champ">
        <span className="libelle">{periode ? 'Période du bulletin' : 'Durée à partir de maintenant'}</span>
        {periode && (
          <p className="secondaire" style={{ margin: '0 0 6px' }}>
            Du {formatDate(periode.debut.toISOString())} au {formatDate(periode.fin.toISOString())} · ou choisissez une durée :
          </p>
        )}
        <div className="puces" role="group" aria-label="Durée">
          {DUREES_H.map((h) => (
            <button
              type="button"
              key={h}
              className="puce"
              aria-pressed={!periode && dureeH === h}
              onClick={() => {
                setPeriode(null);
                setDureeH(h);
              }}
            >
              {h} h
            </button>
          ))}
        </div>
      </div>
      <div className="champ">
        <label htmlFor="phenomene">Phénomène</label>
        <input id="phenomene" value={phenomene} onChange={(e) => setPhenomene(e.target.value)} />
      </div>
      <div className="champ">
        <label htmlFor="reference">Référence du bulletin SODEXAM *</label>
        <input id="reference" value={reference} onChange={(e) => setReference(e.target.value)} />
        <small>Obligatoire : sans référence, rien n'est publié.</small>
      </div>
      {erreurs.length > 0 && (
        <ul className="erreurs" role="alert">
          {erreurs.map((e) => <li key={e}>{e}</li>)}
        </ul>
      )}
      {publiee && (
        <div className="confirmation" role="status">
          Vigilance publiée. Les habitants des communes choisies la verront.
        </div>
      )}
      <button type="submit" className="bouton principal-btn">📢 Publier la vigilance</button>
    </form>
  );
}

function LigneVigilance({ v }: { v: Vigilance }) {
  return (
    <div className={`carte vigilance ${v.niveau}`}>
      <div className="titre-ligne">
        {LIBELLE_NIVEAU[v.niveau]} · {v.phenomene} · {v.zones.join(', ')}
      </div>
      <div className="secondaire">Du {formatDate(v.debut)} au {formatDate(v.fin)}</div>
      <div className="secondaire">
        Bulletin {v.reference_bulletin} · publié par {v.auteur_nom} le {formatDate(v.publiee_le)}
      </div>
    </div>
  );
}
