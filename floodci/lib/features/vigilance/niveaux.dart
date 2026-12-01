import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models.dart';

/// Ce que chaque niveau veut dire pour l'habitant, du plus faible au plus
/// grave. Textes provisoires : à aligner sur les bulletins SODEXAM.
class InfoNiveau {
  const InfoNiveau({
    required this.niveau,
    required this.nom,
    required this.devise,
    required this.sens,
    required this.gestes,
    required this.couleur,
    required this.texte,
    required this.clair,
    required this.icone,
  });

  final NiveauVigilance niveau;
  final String nom;
  final String devise;
  final String sens;
  final List<String> gestes;
  /// Couleur pleine : pastille, jauge, bouton.
  final Color couleur;

  /// La même teinte assombrie, pour du texte sur blanc.
  final Color texte;

  /// Fond teinté, pour encadrer le niveau sans crier.
  final Color clair;
  final IconData icone;

  static const tous = [
    InfoNiveau(
      niveau: NiveauVigilance.verte,
      nom: 'Vert',
      devise: 'Pas de vigilance particulière',
      sens: 'Temps habituel pour la saison.',
      gestes: ['Gardez les caniveaux libres', 'Préparez votre sac d\'urgence'],
      couleur: AppColors.calme,
      texte: AppColors.calmeTexte,
      clair: AppColors.calmeClair,
      icone: Icons.check_circle_rounded,
    ),
    InfoNiveau(
      niveau: NiveauVigilance.jaune,
      nom: 'Jaune',
      devise: 'Soyez attentif',
      sens: 'Pluies pouvant provoquer des inondations par endroits.',
      gestes: ['Suivez les bulletins', 'Évitez les bas-fonds pendant la pluie'],
      couleur: AppColors.vigilanceJaune,
      texte: AppColors.vigilanceJauneTexte,
      clair: AppColors.vigilanceJauneClair,
      icone: Icons.info_rounded,
    ),
    InfoNiveau(
      niveau: NiveauVigilance.orange,
      nom: 'Orange',
      devise: 'Soyez très vigilant',
      sens: 'Fortes pluies : inondations probables.',
      gestes: [
        'Évitez les déplacements inutiles',
        'Mettez papiers et objets de valeur en hauteur',
        'Repérez l\'abri le plus proche',
      ],
      couleur: AppColors.vigilanceOrange,
      texte: AppColors.vigilanceOrangeTexte,
      clair: AppColors.vigilanceOrangeClair,
      icone: Icons.warning_rounded,
    ),
    InfoNiveau(
      niveau: NiveauVigilance.rouge,
      nom: 'Rouge',
      devise: 'Vigilance absolue',
      sens: 'Pluies exceptionnelles : danger important pour les personnes.',
      gestes: [
        'Restez à l\'abri et suivez les consignes des autorités',
        'Quittez les zones basses si on vous le demande',
        'En danger : appelez le 180',
      ],
      couleur: AppColors.vigilanceRouge,
      texte: AppColors.vigilanceRougeTexte,
      clair: AppColors.vigilanceRougeClair,
      icone: Icons.dangerous_rounded,
    ),
  ];

  static InfoNiveau de(NiveauVigilance n) => tous.firstWhere((i) => i.niveau == n);
}
