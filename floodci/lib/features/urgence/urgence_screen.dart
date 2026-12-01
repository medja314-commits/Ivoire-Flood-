import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/position.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bandeaux.dart';
import '../../core/widgets/composants.dart';
import '../../data/demo_data.dart';
import '../../data/models.dart';
import '../abris/abris_screen.dart';
import 'partage_position.dart';

/// Urgence (GE11, GE12, GE14). Deux gestes pour appeler le 180 :
/// bouton « Urgence » (toujours visible), puis « Appeler le 180 ».
class UrgenceScreen extends ConsumerWidget {
  const UrgenceScreen({super.key});

  Future<void> _appeler(String numero) => launchUrl(Uri(scheme: 'tel', path: numero));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zone = ref.watch(zoneSuivieProvider);
    final abris = trierAbris(ref.watch(abrisProvider), zone.centre);
    final proche = abris.where((a) => a.ouvert && !a.plein).firstOrNull;
    return Scaffold(
      backgroundColor: AppColors.urgenceClair,
      appBar: AppBar(
        backgroundColor: AppColors.urgence,
        foregroundColor: Colors.white,
        // Icônes de la barre d'état en blanc sur le rouge.
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: const Text('Urgence'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Vous êtes en danger ?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.urgence)),
          const SizedBox(height: 20),
          Center(
            child: SizedBox(
              width: 220,
              height: 220,
              child: ElevatedButton(
                key: const Key('appeler-180'),
                onPressed: () => _appeler('180'),
                style: ElevatedButton.styleFrom(
                  shape: const CircleBorder(),
                  backgroundColor: AppColors.urgence,
                  foregroundColor: Colors.white,
                  elevation: 10,
                  shadowColor: AppColors.urgence,
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.phone_rounded, size: 56),
                    Text('180', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, height: 1.1)),
                    Text('Appeler', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Sapeurs-pompiers (GSPM)',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: AppColors.texteSecondaire)),
          const SizedBox(height: 28),
          GrandeAction(
            icone: Icons.share_location_rounded,
            titre: 'Envoyer ma position',
            detail: 'Par SMS, à un proche ou aux secours',
            onTap: () => ouvrirPartagePosition(context),
          ),
          const SizedBox(height: 10),
          GrandeAction(
            icone: Icons.night_shelter_rounded,
            couleur: AppColors.calme,
            titre: 'Trouver un abri',
            detail: proche == null
                ? 'Aucun abri ouvert pour le moment'
                : 'Le plus proche : ${proche.nom} · ${formatDistance(distanceM(zone.centre, proche.position))}',
            onTap: () => context.push('/abris'),
          ),
          const SizedBox(height: 10),
          GrandeAction(
            icone: Icons.local_fire_department_rounded,
            couleur: AppColors.urgence,
            titre: 'Application ALERTE POMPIER 180',
            detail: 'L\'application officielle du GSPM',
            onTap: () => launchUrl(Uri.parse(lienAlertePompier180), mode: LaunchMode.externalApplication),
          ),
          const SizedBox(height: 24),
          Text('Autres numéros', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final n in ref.watch(numerosUrgenceProvider)) _LigneNumero(n, onAppeler: () => _appeler(n.numero)),
          const SizedBox(height: 8),
          const Source('Un numéro n\'est appelable qu\'une fois vérifié par deux sources officielles.'),
        ],
      ),
    );
  }
}

class _LigneNumero extends StatelessWidget {
  const _LigneNumero(this.n, {required this.onAppeler});
  final NumeroUrgence n;
  final VoidCallback onAppeler;

  @override
  Widget build(BuildContext context) {
    final verifie = n.verifieLe;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(Icons.phone_rounded, color: n.appelable ? AppColors.urgence : AppColors.texteSecondaire),
        title: Text(n.service, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(verifie == null
            ? (n.numero.isEmpty ? 'Numéro à compléter' : '${n.numero} · à vérifier, non appelable')
            : 'Vérifié le ${formatDate(verifie).split(' à ').first} · ${n.source}'),
        trailing: n.appelable
            ? FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.urgence, minimumSize: const Size(0, 44)),
                onPressed: onAppeler,
                child: Text(n.numero),
              )
            : null,
      ),
    );
  }
}
