import { useState } from 'react';
import { Bar, BarChart, CartesianGrid, LabelList, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { LIBELLE_TYPE } from '../contrat';
import { ORDRE_TYPES, type LigneJour } from '../donnees/stats';
import { AXE, COULEUR_SERIE, COULEUR_TYPE, GRILLE } from './couleurs';

const tick = { fill: AXE, fontSize: 12 };

/** Légende toujours visible : l'identité ne repose jamais sur la couleur seule. */
function Legende() {
  return (
    <ul className="legende" aria-label="Légende">
      {ORDRE_TYPES.map((t) => (
        <li key={t}>
          <span className="pastille-serie" style={{ background: COULEUR_TYPE[t] }} aria-hidden />
          {LIBELLE_TYPE[t]}
        </li>
      ))}
    </ul>
  );
}

type ItemInfobulle = { dataKey?: unknown; value?: unknown; payload?: LigneJour };

/** Infobulle : le jour, chaque type avec sa pastille, et le total. */
function InfobulleJour({ active, payload, label }: { active?: boolean; payload?: ItemInfobulle[]; label?: string }) {
  if (!active || !payload?.length) return null;
  const ligne = payload[0].payload!;
  return (
    <div className="infobulle">
      <div className="infobulle-titre">{label}</div>
      {[...ORDRE_TYPES].reverse().map((t) => (
        <div key={t} className="infobulle-ligne">
          <span className="pastille-serie" style={{ background: COULEUR_TYPE[t] }} aria-hidden />
          <span>{LIBELLE_TYPE[t]}</span>
          <strong>{ligne[t]}</strong>
        </div>
      ))}
      <div className="infobulle-ligne total">
        <span />
        <span>Total</span>
        <strong>{ligne.total}</strong>
      </div>
    </div>
  );
}

/** Bascule graphique / tableau : la vue tableau rend les chiffres lisibles par tous. */
function Bascule({ tableau, onChange }: { tableau: boolean; onChange: (v: boolean) => void }) {
  return (
    <div className="bascule" role="group" aria-label="Affichage">
      <button className="puce" aria-pressed={!tableau} onClick={() => onChange(false)}>Graphique</button>
      <button className="puce" aria-pressed={tableau} onClick={() => onChange(true)}>Tableau</button>
    </div>
  );
}

/** Signalements reçus chaque jour, empilés par type (7 derniers jours). */
export function GraphiqueParJour({ donnees }: { donnees: LigneJour[] }) {
  const [tableau, setTableau] = useState(false);
  return (
    <section className="carte graphique" aria-labelledby="titre-par-jour">
      <div className="graphique-tete">
        <div>
          <h2 id="titre-par-jour">Signalements reçus par jour</h2>
          <p className="secondaire">7 derniers jours, par type</p>
        </div>
        <Bascule tableau={tableau} onChange={setTableau} />
      </div>
      {tableau ? (
        <table className="tableau compact">
          <thead>
            <tr>
              <th scope="col">Jour</th>
              {ORDRE_TYPES.map((t) => <th key={t} scope="col" className="nombre">{LIBELLE_TYPE[t]}</th>)}
              <th scope="col" className="nombre">Total</th>
            </tr>
          </thead>
          <tbody>
            {donnees.map((l) => (
              <tr key={l.jour}>
                <th scope="row">{l.jour}</th>
                {ORDRE_TYPES.map((t) => <td key={t} className="nombre">{l[t]}</td>)}
                <td className="nombre"><strong>{l.total}</strong></td>
              </tr>
            ))}
          </tbody>
        </table>
      ) : (
        <>
          <Legende />
          <div className="zone-graphique" role="img" aria-label="Graphique en barres empilées des signalements par jour et par type">
            <ResponsiveContainer width="100%" height={260}>
              <BarChart data={donnees} margin={{ top: 8, right: 8, bottom: 0, left: -16 }} barCategoryGap="28%">
                <CartesianGrid vertical={false} stroke={GRILLE} />
                <XAxis dataKey="jour" tick={tick} tickLine={false} axisLine={{ stroke: '#c3c2b7' }} />
                <YAxis allowDecimals={false} tick={tick} tickLine={false} axisLine={false} />
                <Tooltip content={<InfobulleJour />} cursor={{ fill: 'rgba(11,11,11,0.05)' }} />
                {ORDRE_TYPES.map((t, i) => (
                  <Bar
                    key={t}
                    dataKey={t}
                    name={LIBELLE_TYPE[t]}
                    stackId="types"
                    fill={COULEUR_TYPE[t]}
                    // 2 px de fond entre les segments ; extrémité arrondie en haut de pile seulement.
                    stroke="#ffffff"
                    strokeWidth={2}
                    radius={i === ORDRE_TYPES.length - 1 ? [4, 4, 0, 0] : 0}
                    isAnimationActive={false}
                  />
                ))}
              </BarChart>
            </ResponsiveContainer>
          </div>
        </>
      )}
    </section>
  );
}

/** Quartiers les plus touchés : une seule série, triée, valeur en bout de barre. */
export function GraphiqueQuartiers({ donnees }: { donnees: { quartier: string; total: number }[] }) {
  const [tableau, setTableau] = useState(false);
  const hauteur = Math.max(160, donnees.length * 40);
  return (
    <section className="carte graphique" aria-labelledby="titre-quartiers">
      <div className="graphique-tete">
        <div>
          <h2 id="titre-quartiers">Quartiers les plus touchés</h2>
          <p className="secondaire">Tous les signalements reçus</p>
        </div>
        <Bascule tableau={tableau} onChange={setTableau} />
      </div>
      {tableau ? (
        <table className="tableau compact">
          <thead>
            <tr><th scope="col">Quartier</th><th scope="col" className="nombre">Signalements</th></tr>
          </thead>
          <tbody>
            {donnees.map((d) => (
              <tr key={d.quartier}><th scope="row">{d.quartier}</th><td className="nombre">{d.total}</td></tr>
            ))}
          </tbody>
        </table>
      ) : (
        <div className="zone-graphique" role="img" aria-label="Graphique en barres horizontales des signalements par quartier">
          <ResponsiveContainer width="100%" height={hauteur}>
            <BarChart data={donnees} layout="vertical" margin={{ top: 0, right: 36, bottom: 0, left: 0 }} barCategoryGap="30%">
              <CartesianGrid horizontal={false} stroke={GRILLE} />
              <XAxis type="number" allowDecimals={false} tick={tick} tickLine={false} axisLine={false} />
              <YAxis type="category" dataKey="quartier" width={150} tick={{ ...tick, fill: '#52514e' }} tickLine={false} axisLine={false} />
              <Tooltip
                cursor={{ fill: 'rgba(11,11,11,0.05)' }}
                content={({ active, payload }) =>
                  active && payload?.length ? (
                    <div className="infobulle">
                      <div className="infobulle-titre">{(payload[0].payload as { quartier: string }).quartier}</div>
                      <div className="infobulle-ligne">
                        <span className="pastille-serie" style={{ background: COULEUR_SERIE }} aria-hidden />
                        <span>Signalements</span>
                        <strong>{String(payload[0].value)}</strong>
                      </div>
                    </div>
                  ) : null
                }
              />
              <Bar dataKey="total" name="Signalements" fill={COULEUR_SERIE} radius={[0, 4, 4, 0]} isAnimationActive={false}>
                <LabelList dataKey="total" position="right" fill="#52514e" fontSize={12} />
              </Bar>
            </BarChart>
          </ResponsiveContainer>
        </div>
      )}
    </section>
  );
}
