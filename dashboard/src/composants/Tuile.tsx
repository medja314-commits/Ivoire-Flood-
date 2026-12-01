import type { LucideIcon } from 'lucide-react';
import type { ReactNode } from 'react';
import { Link } from 'react-router-dom';

/** Indicateur clé : un chiffre, un libellé, une phrase d'explication. */
export function Tuile({
  icone: Icone,
  libelle,
  valeur,
  detail,
  accent = 'var(--primaire)',
  lien,
}: {
  icone: LucideIcon;
  libelle: string;
  valeur: ReactNode;
  detail: ReactNode;
  accent?: string;
  lien?: string;
}) {
  const corps = (
    <>
      <div className="tuile-tete">
        <span className="tuile-icone" style={{ color: accent, background: `color-mix(in srgb, ${accent} 12%, white)` }}>
          <Icone size={20} aria-hidden />
        </span>
        <span className="tuile-libelle">{libelle}</span>
      </div>
      <div className="tuile-valeur">{valeur}</div>
      <div className="tuile-detail">{detail}</div>
    </>
  );
  return lien ? (
    <Link to={lien} className="carte tuile tuile-lien">
      {corps}
    </Link>
  ) : (
    <div className="carte tuile">{corps}</div>
  );
}
