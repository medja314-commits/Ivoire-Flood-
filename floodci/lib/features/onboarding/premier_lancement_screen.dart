import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/choix_quartiers.dart';
import '../../data/demo_data.dart';

/// Premier lancement (TR03, TR04) : explication en 3 écrans, puis choix de
/// la zone suivie. Aucun compte demandé ; la géolocalisation est facultative.
class PremierLancementScreen extends ConsumerStatefulWidget {
  const PremierLancementScreen({super.key});

  @override
  ConsumerState<PremierLancementScreen> createState() => _PremierLancementScreenState();
}

class _PremierLancementScreenState extends ConsumerState<PremierLancementScreen> {
  final _pages = PageController();
  int _index = 0;
  late List<String> _zones = [for (final z in ref.read(zonesSuiviesProvider)) z.id];
  bool _notifications = true;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _suivant() {
    if (_index < 2) {
      _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    } else {
      _terminer();
    }
  }

  void _terminer() {
    final disponibles = ref.read(zonesDisponiblesProvider);
    final zones = [for (final id in _zones) disponibles.firstWhere((z) => z.id == id)];
    ref.read(zonesSuiviesProvider.notifier).definir(zones);
    ref.read(zoneSuivieProvider.notifier).choisir(zones.first);
    context.go('/quartier');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: _terminer, child: const Text('Passer')),
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [
                    const _Explication(
                      icone: Icons.water_drop,
                      titre: 'Bienvenue sur FloodCi',
                      texte: 'La vigilance officielle SODEXAM et la pluie prévue, pour votre quartier.',
                    ),
                    const _Explication(
                      icone: Icons.wifi_off,
                      titre: 'Même sans réseau',
                      texte: 'Consignes, numéros d\'urgence et dernières informations restent disponibles hors connexion.',
                    ),
                    _ChoixZone(
                      zones: _zones,
                      notifications: _notifications,
                      onZones: (v) => setState(() => _zones = v),
                      onNotifications: (v) => setState(() => _notifications = v),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  3,
                  (i) => Container(
                    margin: const EdgeInsets.all(4),
                    width: i == _index ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _index ? AppColors.primaire : AppColors.bordure,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _suivant, child: Text(_index < 2 ? 'Suivant' : 'Commencer')),
            ],
          ),
        ),
      ),
    );
  }
}

class _Explication extends StatelessWidget {
  const _Explication({required this.icone, required this.titre, required this.texte});
  final IconData icone;
  final String titre;
  final String texte;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 180,
          height: 180,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.nuit),
          child: Icon(icone, size: 72, color: Colors.white),
        ),
        const SizedBox(height: 32),
        Text(titre, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(texte, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
      ],
    );
  }
}

class _ChoixZone extends StatelessWidget {
  const _ChoixZone({
    required this.zones,
    required this.notifications,
    required this.onZones,
    required this.onNotifications,
  });
  final List<String> zones;
  final bool notifications;
  final ValueChanged<List<String>> onZones;
  final ValueChanged<bool> onNotifications;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const SizedBox(height: 16),
        Text('Vos quartiers', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        const Text('Pas de compte à créer. Vous pourrez changer à tout moment.'),
        const SizedBox(height: 16),
        ChoixQuartiers(choisis: zones, onChange: onZones),
        const SizedBox(height: 8),
        Card(
          child: SwitchListTile(
            value: notifications,
            onChanged: onNotifications,
            title: const Text('Recevoir les alertes de mes quartiers'),
          ),
        ),
      ],
    );
  }
}
