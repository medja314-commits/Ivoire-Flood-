import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/bandeaux.dart';
import '../../core/widgets/composants.dart';
import '../../data/demo_data.dart';

/// Conseils (PR07, GE17) : fiches avant, pendant, après.
class ConseilsScreen extends ConsumerWidget {
  const ConseilsScreen({super.key});

  static const _phases = {
    'Avant': (Icons.event_note_rounded, AppColors.primaire),
    'Pendant': (Icons.flood_rounded, AppColors.vigilanceOrange),
    'Après': (Icons.cleaning_services_rounded, AppColors.calme),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fiches = ref.watch(fichesProvider);
    return DefaultTabController(
      length: fiches.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const EnTeteEcran(
            titre: 'Bons gestes',
            aide: 'Disponibles même sans Internet.',
            rubrique: 'Conseils',
            icone: Icons.menu_book_rounded,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: AppColors.primaireClair, borderRadius: BorderRadius.circular(16)),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                labelColor: AppColors.primaire,
                unselectedLabelColor: AppColors.texteSecondaire,
                labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                tabs: [for (final phase in fiches.keys) Tab(text: phase)],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                for (final MapEntry(key: phase, value: liste) in fiches.entries)
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                    children: [
                      for (final (i, f) in liste.indexed) ...[
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Picto(_phases[phase]!.$1, couleur: _phases[phase]!.$2, taille: 44),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${i + 1}. ${f.titre}', style: Theme.of(context).textTheme.titleMedium),
                                      const SizedBox(height: 4),
                                      Text(f.texte),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Source('Version du ${formatDate(versionConsignes).split(' à ').first} · textes provisoires, en attente des fiches validées et sourcées.'),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
