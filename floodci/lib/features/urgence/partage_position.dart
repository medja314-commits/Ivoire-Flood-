import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/position.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/composants.dart';

/// Message de position : coordonnées à la 5e décimale (critère T17, environ
/// 1 m) et lien de carte, lisible même sans application FloodCi.
String messagePosition(LatLng p) {
  final lat = p.latitude.toStringAsFixed(5);
  final lon = p.longitude.toStringAsFixed(5);
  return 'Je suis ici : $lat, $lon\nhttps://www.openstreetmap.org/?mlat=$lat&mlon=$lon#map=18/$lat/$lon';
}

/// Partager sa position par SMS ou copie (GE12). La position n'est jamais
/// envoyée à FloodCi : elle ne quitte le téléphone que si l'habitant l'envoie.
Future<void> ouvrirPartagePosition(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _PartagePosition(),
    );

class _PartagePosition extends StatefulWidget {
  const _PartagePosition();

  @override
  State<_PartagePosition> createState() => _PartagePositionState();
}

class _PartagePositionState extends State<_PartagePosition> {
  LatLng? _position;
  bool _erreur = false;
  bool _copie = false;

  @override
  void initState() {
    super.initState();
    _chercher();
  }

  Future<void> _chercher() async {
    setState(() => _erreur = false);
    try {
      final p = await maPosition();
      if (mounted) setState(() => _position = p);
    } on PositionIndisponible {
      if (mounted) setState(() => _erreur = true);
    }
  }

  Future<void> _sms(String message) async {
    final ok = await launchUrl(Uri.parse('sms:?body=${Uri.encodeComponent(message)}'));
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible d\'ouvrir les SMS. Copiez le message.')));
    }
  }

  /// Confirmation dans le bouton lui-même : un SnackBar resterait caché
  /// derrière cette feuille (constaté sur téléphone).
  Future<void> _copier(String message) async {
    await Clipboard.setData(ClipboardData(text: message));
    if (!mounted) return;
    setState(() => _copie = true);
    await Future<void>.delayed(const Duration(seconds: 3));
    if (mounted) setState(() => _copie = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = _position;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Envoyer ma position', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (p == null && !_erreur)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Column(children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Recherche de votre position…'),
                ]),
              ),
            if (_erreur) ...[
              const Text('Position introuvable. Vérifiez que la localisation est activée, puis réessayez.',
                  style: TextStyle(fontSize: 14, color: AppColors.vigilanceOrange)),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: _chercher, icon: const Icon(Icons.refresh), label: const Text('Réessayer')),
            ],
            if (p != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppColors.primaireClair, borderRadius: BorderRadius.circular(16)),
                child: Text(
                  '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}',
                  key: const Key('coordonnees'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primaire),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _sms(messagePosition(p)),
                icon: const Icon(Icons.sms_rounded),
                label: const Text('Envoyer par SMS'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _copier(messagePosition(p)),
                key: const Key('copier-position'),
                icon: Icon(_copie ? Icons.check_rounded : Icons.copy_rounded),
                label: Text(_copie ? 'Copié ✓ : collez-le dans un message' : 'Copier'),
              ),
            ],
            const SizedBox(height: 12),
            const Source('Votre position reste sur votre téléphone : vous choisissez à qui l\'envoyer.'),
          ],
        ),
      ),
    );
  }
}
