import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Composants communs du Design System : chaque écran les réutilise pour que
/// l'utilisateur retrouve partout les mêmes repères.

/// En-tête d'un onglet, le même bandeau « nuit lagune » sur tous les écrans :
/// l'onglet en petit (pour savoir où l'on est), un titre et, s'il le faut,
/// une phrase qui dit à quoi sert l'écran. Plat, sans dégradé.
class EnTeteEcran extends StatelessWidget {
  const EnTeteEcran({super.key, required this.titre, this.aide, this.rubrique, this.icone, this.bas, this.marge = true});
  final String titre;
  final String? aide;

  /// Nom de l'onglet (« Signaler », « Conseils »), affiché au-dessus du titre.
  final String? rubrique;
  final IconData? icone;

  /// Contenu facultatif sous le titre (onglets, filtres).
  final Widget? bas;

  /// Espace sous l'en-tête ; non quand le contenu (la carte) commence au bord.
  final bool marge;

  @override
  Widget build(BuildContext context) {
    return BarreHaut(
      marge: marge,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rubrique != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  if (icone != null) ...[Icon(icone, size: 16, color: AppColors.primaire), const SizedBox(width: 6)],
                  Text(rubrique!, style: const TextStyle(color: AppColors.primaire, fontSize: 13, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          Text(titre, style: const TextStyle(color: AppColors.texte, fontSize: 22, fontWeight: FontWeight.w700, height: 1.15)),
          if (aide != null) ...[
            const SizedBox(height: 4),
            Text(aide!, style: const TextStyle(fontSize: 14, color: AppColors.texteSecondaire)),
          ],
          if (bas != null) ...[const SizedBox(height: 14), bas!],
        ],
      ),
    );
  }
}

/// La barre du haut de tous les onglets : blanche, coins bas arrondis, une
/// ombre très légère pour la détacher du fond gris.
class BarreHaut extends StatelessWidget {
  const BarreHaut({super.key, required this.child, this.marge = false, this.padding = const EdgeInsets.fromLTRB(16, 6, 6, 6)});
  final Widget child;
  final bool marge;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: marge ? 16 : 0),
      padding: padding,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppTheme.rayonBarre)),
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: child,
    );
  }
}

/// La signature de FloodCi : une échelle de crue graduée, comme celles des
/// berges de la lagune. L'eau monte d'un cran par niveau de vigilance
/// (vert, jaune, orange, rouge) et prend sa couleur : on lit la situation
/// avant même de lire le texte. Purement visuelle : le niveau est aussi
/// écrit en toutes lettres à côté (jamais la couleur seule).
class JaugeCrue extends StatelessWidget {
  const JaugeCrue({super.key, required this.cran, required this.couleur, this.hauteur = 104});

  /// 1 (vert) à 4 (rouge).
  final int cran;
  final Color couleur;
  final double hauteur;

  @override
  Widget build(BuildContext context) {
    final niveau = cran.clamp(1, 4);
    return ExcludeSemantics(
      child: SizedBox(
        width: 40,
        height: hauteur,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white, width: 2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Stack(
              children: [
                // L'eau, qui monte avec la vigilance.
                Align(
                  alignment: Alignment.bottomCenter,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: niveau / 4),
                    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, part, _) => FractionallySizedBox(
                      heightFactor: part * 0.92,
                      widthFactor: 1,
                      child: ColoredBox(color: couleur),
                    ),
                  ),
                ),
                // Les graduations, par-dessus l'eau.
                for (var i = 1; i < 4; i++)
                  Positioned(
                    left: 0,
                    right: i.isEven ? 0 : 14,
                    bottom: hauteur * 0.92 * i / 4 - 1,
                    child: Container(height: 2, color: Colors.white.withValues(alpha: 0.85)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pastille ronde avec un pictogramme.
class Picto extends StatelessWidget {
  const Picto(this.icone, {super.key, this.couleur = AppColors.primaire, this.taille = 44});
  final IconData icone;
  final Color couleur;
  final double taille;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: taille,
      height: taille,
      decoration: BoxDecoration(color: couleur.withValues(alpha: 0.12), shape: BoxShape.circle),
      child: Icon(icone, color: couleur, size: taille * 0.52),
    );
  }
}

/// Grande ligne d'action : pictogramme, titre, explication, flèche.
class GrandeAction extends StatelessWidget {
  const GrandeAction({
    super.key,
    required this.icone,
    required this.titre,
    required this.detail,
    required this.onTap,
    this.couleur = AppColors.primaire,
  });
  final IconData icone;
  final String titre;
  final String detail;
  final VoidCallback onTap;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Picto(icone, couleur: couleur),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titre, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(detail, style: const TextStyle(fontSize: 13, color: AppColors.texteSecondaire)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.texteSecondaire),
            ],
          ),
        ),
      ),
    );
  }
}

/// Petit texte de source, toujours sous une donnée (règle 1).
class Source extends StatelessWidget {
  const Source(this.texte, {super.key, this.couleur = AppColors.texteSecondaire});
  final String texte;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.info_outline_rounded, size: 14, color: couleur),
        const SizedBox(width: 4),
        Flexible(child: Text(texte, style: TextStyle(fontSize: 12, color: couleur))),
      ],
    );
  }
}
