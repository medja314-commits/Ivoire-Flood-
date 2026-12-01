import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_colors.dart';

/// Briques de la saisie en un écran : choix compacts, silhouettes de
/// hauteur d'eau, carte de secours si le GPS échoue, photo facultative.

class Option {
  const Option(this.valeur, this.icone, this.libelle, {this.couleur = AppColors.primaire});
  final String valeur;
  final IconData icone;
  final String libelle;
  final Color couleur;
}

/// Choix compacts, deux par ligne : une touche, pas de lecture obligatoire.
class ChoixCompact extends StatelessWidget {
  const ChoixCompact({super.key, required this.options, required this.valeur, required this.onChoix});
  final List<Option> options;
  final String? valeur;
  final ValueChanged<String> onChoix;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final largeur = (c.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final o in options)
              SizedBox(
                width: largeur,
                child: _TuileCompacte(option: o, choisie: o.valeur == valeur, onTap: () => onChoix(o.valeur)),
              ),
          ],
        );
      },
    );
  }
}

class _TuileCompacte extends StatelessWidget {
  const _TuileCompacte({required this.option, required this.choisie, required this.onTap});
  final Option option;
  final bool choisie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: choisie ? option.couleur.withValues(alpha: 0.10) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: choisie ? option.couleur : AppColors.bordure, width: choisie ? 2.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(option.icone, color: option.couleur, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(option.libelle,
                      style: TextStyle(fontSize: 14, fontWeight: choisie ? FontWeight.w700 : FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Petites puces pour une précision qui a déjà une valeur par défaut.
class ChoixPuces extends StatelessWidget {
  const ChoixPuces({super.key, required this.options, required this.valeur, required this.onChoix});
  final List<(String, String)> options;
  final String valeur;
  final ValueChanged<String> onChoix;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (v, libelle) in options)
          ChoiceChip(
            label: Text(libelle),
            selected: v == valeur,
            onSelected: (_) => onChoix(v),
          ),
      ],
    );
  }
}

/// Hauteur d'eau par silhouette : mêmes classes pour les repères de crue
/// (PR04) et les observations de situation (GE08).
const hauteurs = [
  ('cheville', 0.1, 'Cheville'),
  ('genou', 0.3, 'Genou'),
  ('taille', 0.55, 'Taille'),
  ('poitrine', 0.75, 'Poitrine'),
  ('tete', 1.0, 'Tête'),
];

String libelleHauteur(String v) => hauteurs.firstWhere((h) => h.$1 == v).$3;

class ChoixHauteur extends StatelessWidget {
  const ChoixHauteur({super.key, required this.valeur, required this.onChoix});
  final String? valeur;
  final ValueChanged<String> onChoix;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, (v, niveau, libelle)) in hauteurs.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Material(
              color: v == valeur ? AppColors.primaireClair : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: v == valeur ? AppColors.primaire : AppColors.bordure, width: v == valeur ? 2.5 : 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('hauteur-$v'),
                onTap: () => onChoix(v),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      FittedBox(child: Silhouette(niveau: niveau)),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(libelle, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Silhouette avec l'eau jusqu'à la hauteur choisie (pour les personnes
/// peu lettrées).
class Silhouette extends StatelessWidget {
  const Silhouette({super.key, required this.niveau});

  /// De 0 (rien) à 1 (au-dessus de la tête).
  final double niveau;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 56,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          const Positioned.fill(child: Icon(Icons.accessibility_new_rounded, size: 56, color: AppColors.texte)),
          Container(
            height: 56 * niveau,
            decoration: BoxDecoration(
              color: AppColors.primaire.withValues(alpha: 0.55),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(6)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte de secours, affichée seulement si le GPS échoue : on touche
/// l'endroit exact.
class CarteLieu extends StatelessWidget {
  const CarteLieu({super.key, required this.centre, required this.position, required this.onPosition});
  final LatLng centre;
  final LatLng? position;
  final ValueChanged<LatLng> onPosition;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 220,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: position ?? centre,
            initialZoom: 16,
            onTap: (_, point) => onPosition(point),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'ci.esatic.floodci',
            ),
            if (position != null)
              MarkerLayer(markers: [
                Marker(
                  point: position!,
                  width: 44,
                  height: 44,
                  alignment: Alignment.topCenter,
                  child: const Icon(Icons.location_on_rounded, size: 44, color: AppColors.urgence),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

/// Photo facultative en un bouton, compressée pour les petits forfaits (ENF10).
class BoutonPhoto extends StatelessWidget {
  const BoutonPhoto({super.key, required this.chemin, required this.onPhoto});
  final String? chemin;
  final ValueChanged<String?> onPhoto;

  Future<void> _prendre() async {
    final photo = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1280, imageQuality: 60);
    if (photo != null) onPhoto(photo.path);
  }

  @override
  Widget build(BuildContext context) {
    final c = chemin;
    if (c == null) {
      return OutlinedButton.icon(
        onPressed: _prendre,
        icon: const Icon(Icons.photo_camera_rounded),
        label: const Text('Ajouter une photo (facultatif)'),
      );
    }
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 56,
            height: 56,
            child: kIsWeb ? Image.network(c, fit: BoxFit.cover) : Image.file(File(c), fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(child: Text('Photo ajoutée')),
        TextButton(onPressed: () => onPhoto(null), child: const Text('Retirer')),
      ],
    );
  }
}
