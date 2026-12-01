import { ArrowDown, ArrowUp, ArrowUpDown, Check, Clock, Download, GitMerge, X } from 'lucide-react';
import { useMemo, useState } from 'react';
import { LIBELLE_TYPE, nomZone, resumer, type Signalement, type StatutModeration, type TypeSignalement } from '../contrat';
import { telechargerCsv, versCsv } from '../donnees/ouvrages';
import { formatDate } from '../donnees/regles';
import { ORDRE_TYPES } from '../donnees/stats';
import { COULEUR_TYPE } from './couleurs';

type Colonne = 'cree_le' | 'type' | 'quartier' | 'confirmations' | 'statut';
const PAR_PAGE = 8;

const STATUT: Record<StatutModeration, { libelle: string; icone: typeof Check; classe: string }> = {
  en_attente: { libelle: 'À valider', icone: Clock, classe: 'statut-attente' },
  valide: { libelle: 'Validé', icone: Check, classe: 'statut-valide' },
  rejete: { libelle: 'Rejeté', icone: X, classe: 'statut-rejete' },
  fusionne: { libelle: 'Fusionné', icone: GitMerge, classe: 'statut-fusionne' },
};

/** Statut : toujours une icône et un libellé, jamais la couleur seule. */
export function PastilleStatut({ statut }: { statut: StatutModeration }) {
  const { libelle, icone: Icone, classe } = STATUT[statut];
  return (
    <span className={`pastille-statut ${classe}`}>
      <Icone size={14} aria-hidden /> {libelle}
    </span>
  );
}

/** Tous les signalements : filtres par type et par statut, colonnes triables. */
export function TableauSignalements({ signalements }: { signalements: Signalement[] }) {
  const [type, setType] = useState<TypeSignalement | 'tous'>('tous');
  const [statut, setStatut] = useState<StatutModeration | 'tous'>('tous');
  const [tri, setTri] = useState<{ col: Colonne; sens: 1 | -1 }>({ col: 'cree_le', sens: -1 });
  const [page, setPage] = useState(0);

  const lignes = useMemo(() => {
    const filtrees = signalements.filter((s) => (type === 'tous' || s.type === type) && (statut === 'tous' || s.statut === statut));
    const valeur = (s: Signalement): string | number =>
      tri.col === 'type'
        ? LIBELLE_TYPE[s.type]
        : tri.col === 'statut'
          ? STATUT[s.statut].libelle
          : tri.col === 'quartier'
            ? nomZone(s.zone_id)
            : s[tri.col];
    return [...filtrees].sort((a, b) => {
      const va = valeur(a);
      const vb = valeur(b);
      return (typeof va === 'number' ? va - (vb as number) : va.localeCompare(vb as string)) * tri.sens;
    });
  }, [signalements, type, statut, tri]);

  const pages = Math.max(1, Math.ceil(lignes.length / PAR_PAGE));
  const pageCourante = Math.min(page, pages - 1);
  const visibles = lignes.slice(pageCourante * PAR_PAGE, (pageCourante + 1) * PAR_PAGE);

  function trier(col: Colonne) {
    setTri((t) => (t.col === col ? { col, sens: (-t.sens) as 1 | -1 } : { col, sens: col === 'cree_le' || col === 'confirmations' ? -1 : 1 }));
    setPage(0);
  }

  function Entete({ col, libelle, nombre = false }: { col: Colonne; libelle: string; nombre?: boolean }) {
    const actif = tri.col === col;
    const Icone = !actif ? ArrowUpDown : tri.sens === 1 ? ArrowUp : ArrowDown;
    return (
      <th scope="col" className={nombre ? 'nombre' : undefined} aria-sort={actif ? (tri.sens === 1 ? 'ascending' : 'descending') : 'none'}>
        <button className="tri" onClick={() => trier(col)}>
          {libelle} <Icone size={14} aria-hidden />
        </button>
      </th>
    );
  }

  return (
    <section className="carte" aria-labelledby="titre-tableau">
      <div className="graphique-tete">
        <div>
          <h2 id="titre-tableau">Tous les signalements</h2>
          <p className="secondaire">{lignes.length} résultat{lignes.length > 1 ? 's' : ''}</p>
        </div>
        <div className="filtres">
          <button
            className="puce"
            onClick={() =>
              telechargerCsv(
                `signalements-${new Date().toISOString().slice(0, 10)}.csv`,
                versCsv([
                  ['Reçu le', 'Type', 'Signalement', 'Quartier', 'Confirmations', 'Statut', 'Service', 'Latitude', 'Longitude'],
                  ...lignes.map((s) => [
                    s.cree_le, LIBELLE_TYPE[s.type], resumer(s), nomZone(s.zone_id), s.confirmations,
                    STATUT[s.statut].libelle, s.service ?? '', s.position.latitude, s.position.longitude,
                  ]),
                ]),
              )
            }
          >
            <Download size={14} aria-hidden /> Exporter en CSV
          </button>
          <label>
            <span className="visuellement-cache">Type</span>
            <select value={type} onChange={(e) => { setType(e.target.value as TypeSignalement | 'tous'); setPage(0); }}>
              <option value="tous">Tous les types</option>
              {ORDRE_TYPES.map((t) => <option key={t} value={t}>{LIBELLE_TYPE[t]}</option>)}
            </select>
          </label>
          <label>
            <span className="visuellement-cache">Statut</span>
            <select value={statut} onChange={(e) => { setStatut(e.target.value as StatutModeration | 'tous'); setPage(0); }}>
              <option value="tous">Tous les statuts</option>
              <option value="en_attente">À valider</option>
              <option value="valide">Validés</option>
              <option value="rejete">Rejetés</option>
            </select>
          </label>
        </div>
      </div>
      <div className="defilement">
        <table className="tableau">
          <thead>
            <tr>
              <Entete col="cree_le" libelle="Reçu le" />
              <Entete col="type" libelle="Type" />
              <th scope="col">Signalement</th>
              <Entete col="quartier" libelle="Quartier" />
              <Entete col="confirmations" libelle="Confirmations" nombre />
              <Entete col="statut" libelle="Statut" />
            </tr>
          </thead>
          <tbody>
            {visibles.map((s) => (
              <tr key={s.id}>
                <td className="nombre-date">{formatDate(s.cree_le)}</td>
                <td>
                  <span className="type-cellule">
                    <span className="pastille-serie" style={{ background: COULEUR_TYPE[s.type] }} aria-hidden />
                    {LIBELLE_TYPE[s.type]}
                  </span>
                </td>
                <td>{resumer(s)}</td>
                <td>{nomZone(s.zone_id)}</td>
                <td className="nombre">{s.confirmations}</td>
                <td><PastilleStatut statut={s.statut} /></td>
              </tr>
            ))}
            {visibles.length === 0 && (
              <tr><td colSpan={6} className="vide">Aucun signalement ne correspond à ces filtres.</td></tr>
            )}
          </tbody>
        </table>
      </div>
      <div className="pagination">
        <button className="puce" disabled={pageCourante === 0} onClick={() => setPage(pageCourante - 1)}>Précédent</button>
        <span className="secondaire">Page {pageCourante + 1} sur {pages}</span>
        <button className="puce" disabled={pageCourante >= pages - 1} onClick={() => setPage(pageCourante + 1)}>Suivant</button>
      </div>
    </section>
  );
}
