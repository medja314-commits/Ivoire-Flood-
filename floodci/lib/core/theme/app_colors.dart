import 'package:flutter/material.dart';

/// Système de couleurs FloodCi (UX03).
///
/// Une couleur = un sens, partout dans l'app. Teintes posées (pas de couleurs
/// criardes), chacune déclinée en trois usages :
/// - « plein » : surfaces et pictogrammes (pastille, jauge, bouton) ;
/// - « texte » : la même teinte assombrie, lisible sur blanc (≥ 4,5:1) ;
/// - « clair » : un fond teinté pour encadrer sans crier.
///
///   Rôle                      plein      texte      clair
///   Structure (nuit lagune)   #12293F    —          —
///   Action                    #1D4F86    #1D4F86    #E7EEF6
///   Météo et hydrologie       #2B7BB9    #1F6496    #E6F0F8
///   Normal, zone sûre         #2F7A4E    #2A6B45    #E5F1EA
///   Vigilance (jaune)         #E9B521    #8A6500    #FBF2D9
///   Danger (orange)           #D9692A    #A24E16    #FBEADF
///   Critique, urgence (rouge) #C23B2E    #A3271B    #F8E3E0
///   Neutre                    #5E6E7E    #5E6E7E    #F2F4F7
abstract final class AppColors {
  // Structure : en-têtes, barre de navigation (« nuit lagune »)
  static const nuit = Color(0xFF12293F);
  static const nuitTexteDoux = Color(0xFFC9D5E1); // étiquettes sur nuit : 10:1
  static const nuitTrait = Color(0xFF3B5670);

  // Action : boutons, sélection, liens
  static const primaire = Color(0xFF1D4F86);
  static const primaireFonce = nuit;
  static const primaireClair = Color(0xFFE7EEF6);

  // Météo et hydrologie : pluie, niveaux d'eau, capteurs, avancement en direct
  static const donnee = Color(0xFF2B7BB9);
  static const donneeTexte = Color(0xFF1F6496);
  static const donneeClair = Color(0xFFE6F0F8);

  // Neutre : surfaces, textes, traits
  static const fond = Color(0xFFF2F4F7);
  static const surface = Colors.white;
  static const texte = Color(0xFF1C2B39);
  static const texteSecondaire = Color(0xFF5E6E7E);
  static const bordure = Color(0xFFDEE4EA);

  // Normal, zone sûre
  static const calme = Color(0xFF2F7A4E);
  static const calmeTexte = Color(0xFF2A6B45);
  static const calmeClair = Color(0xFFE5F1EA);

  // Vigilance SODEXAM
  static const vigilanceJaune = Color(0xFFE9B521);
  static const vigilanceJauneTexte = Color(0xFF8A6500);
  static const vigilanceJauneClair = Color(0xFFFBF2D9);
  static const vigilanceOrange = Color(0xFFD9692A);
  static const vigilanceOrangeTexte = Color(0xFFA24E16);
  static const vigilanceOrangeClair = Color(0xFFFBEADF);
  static const vigilanceRouge = Color(0xFFC23B2E);
  static const vigilanceRougeTexte = Color(0xFFA3271B);
  static const vigilanceRougeClair = Color(0xFFF8E3E0);

  // Urgence : le même rouge que le danger critique, réservé au 180
  static const urgence = vigilanceRouge;
  static const urgenceClair = vigilanceRougeClair;

  // État d'un caniveau
  static const ouvrageBon = calme;
  static const ouvrageBouche = vigilanceOrange;
  static const ouvrageCure = donnee;

  // Bandeaux d'état
  static const horsConnexion = Color(0xFF4A5A68);
  static const demonstration = Color(0xFF5B3A86);
}
