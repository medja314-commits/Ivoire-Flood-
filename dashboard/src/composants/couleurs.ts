import type { TypeSignalement } from '../contrat';

/**
 * Couleurs des séries : 4 premiers emplacements de la palette catégorielle de
 * référence, dans cet ordre fixe. Validées (script validate_palette.js, fond
 * blanc, mode clair) : séparation daltonisme ΔE ≥ 9,1 entre voisins.
 * Vert d'eau et jaune sont sous 3:1 de contraste : légende libellée et vue
 * tableau obligatoires (c'est fait). La couleur suit le type, jamais son rang.
 */
export const COULEUR_TYPE: Record<TypeSignalement, string> = {
  ouvrage: '#2a78d6',
  situation: '#eb6834',
  repere: '#1baf7a',
  assistance: '#eda100',
};

/** Série unique (quartiers) : bleu, premier emplacement. */
export const COULEUR_SERIE = '#2a78d6';

/** Habillage des graphiques : discret, pour laisser parler les données. */
export const GRILLE = '#e1e0d9';
export const AXE = '#898781';
