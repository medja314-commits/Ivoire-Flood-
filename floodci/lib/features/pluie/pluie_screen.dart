import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/bandeaux.dart';
import '../../core/widgets/composants.dart';
import '../../data/demo_data.dart';
import '../../data/models.dart';

/// Mention obligatoire sur tout écran de prévision (GE01, critère T08).
const mentionNonOfficielle = 'Prévision de modèle, non officielle';

/// Prévisions de pluie (GE01) : heure par heure sur 48 h, jour par jour
/// sur 7 jours. Ce n'est pas une vigilance : seule la SODEXAM en publie.
class PluieScreen extends ConsumerWidget {
  const PluieScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(previsionProvider);
    final zone = ref.watch(zoneSuivieProvider);
    final ancienne = DateTime.now().difference(p.dateMaj) > const Duration(hours: 12);
    return Scaffold(
      appBar: AppBar(title: const Text('Pluie prévue')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Text('${zone.nom} (${zone.commune})', style: const TextStyle(fontSize: 14, color: AppColors.texteSecondaire)),
          const SizedBox(height: 12),
          const _Mention(),
          if (ancienne) ...[
            const SizedBox(height: 8),
            const Source('Prévision de plus de 12 h : elle peut avoir changé.', couleur: AppColors.vigilanceOrange),
          ],
          const SizedBox(height: 20),
          Text('Les prochaines 48 heures', style: Theme.of(context).textTheme.titleMedium),
          Text('${p.cumul48hMm.round()} mm au total', style: const TextStyle(color: AppColors.texteSecondaire)),
          const SizedBox(height: 10),
          Card(child: Padding(padding: const EdgeInsets.all(12), child: _Horaire(p))),
          const SizedBox(height: 20),
          Text('Les 7 prochains jours', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: _Quotidien(p))),
          const SizedBox(height: 12),
          Source('Source : ${p.source} · mis à jour le ${formatDate(p.dateMaj)}'),
          const SizedBox(height: 4),
          const Source('Pour savoir s\'il y a un danger, suivez la vigilance SODEXAM.'),
        ],
      ),
    );
  }
}

class _Mention extends StatelessWidget {
  const _Mention();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.primaireClair, borderRadius: BorderRadius.circular(14)),
        child: const Row(children: [
          Icon(Icons.info_outline_rounded, color: AppColors.primaire),
          SizedBox(width: 8),
          Expanded(
            child: Text(mentionNonOfficielle,
                key: Key('mention-non-officielle'),
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaire)),
          ),
        ]),
      );
}

/// Barres heure par heure, défilables ; repère toutes les 6 h.
class _Horaire extends StatelessWidget {
  const _Horaire(this.p);
  final PrevisionPluie p;

  @override
  Widget build(BuildContext context) {
    final maxi = math.max(5.0, p.horaireMm.reduce(math.max));
    return SizedBox(
      height: 150,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: p.horaireMm.length,
        itemBuilder: (context, i) {
          final heure = p.debut.add(Duration(hours: i));
          final mm = p.horaireMm[i];
          return SizedBox(
            width: 22,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (mm >= 1)
                  Text(mm.round().toString(), style: const TextStyle(fontSize: 10, color: AppColors.donnee)),
                Container(
                  height: 100 * mm / maxi,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: AppColors.donnee,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  ),
                ),
                Container(height: 1, color: AppColors.bordure),
                SizedBox(
                  height: 18,
                  child: heure.hour % 6 == 0
                      ? OverflowBox(
                          maxWidth: 40,
                          child: Text('${heure.hour}h',
                              style: const TextStyle(fontSize: 11, color: AppColors.texteSecondaire)),
                        )
                      : null,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Quotidien extends StatelessWidget {
  const _Quotidien(this.p);
  final PrevisionPluie p;

  static const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];

  static String _mot(double mm) => mm < 1 ? 'Sec' : mm < 10 ? 'Faible' : mm < 25 ? 'Modérée' : 'Forte';

  @override
  Widget build(BuildContext context) {
    final maxi = math.max(10.0, p.quotidienMm.reduce(math.max));
    return Column(
      children: [
        for (final (i, mm) in p.quotidienMm.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Row(
              children: [
                SizedBox(
                  width: 84,
                  child: Text(
                    i == 0 ? 'Aujourd\'hui' : i == 1 ? 'Demain' : _jours[p.debut.add(Duration(days: i)).weekday - 1],
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: mm / maxi,
                      minHeight: 10,
                      backgroundColor: AppColors.primaireClair,
                      color: AppColors.donnee,
                    ),
                  ),
                ),
                SizedBox(
                  width: 118,
                  child: Text('${_mot(mm)} · ${mm.round()} mm',
                      textAlign: TextAlign.end, style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
