import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../core/position.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bandeaux.dart';
import '../../core/widgets/composants.dart';
import '../../data/contribution.dart';
import '../../data/demo_data.dart';
import '../../data/file_attente.dart';
import '../../data/models.dart';
import '../../data/suivi_demandes.dart';
import 'widgets/saisie.dart';

/// « Je signale » : toute la saisie sur un seul écran (PR02, PR04, GE08,
/// GE13). On touche ce qu'on voit, la seule question utile s'affiche
/// dessous, on envoie. Lieu, date et type d'ouvrage sont remplis d'office ;
/// la carte n'apparaît que si le GPS échoue. Un signalement déjà fait à
/// côté se confirme en une touche au lieu d'être ressaisi (TR02).
class ContribuerScreen extends ConsumerStatefulWidget {
  const ContribuerScreen({super.key});

  @override
  ConsumerState<ContribuerScreen> createState() => _ContribuerScreenState();
}

/// Rayon dans lequel un ouvrage existant est proposé à la confirmation.
const rayonProcheM = 60.0;

class _ContribuerScreenState extends ConsumerState<ContribuerScreen> {
  static const _etats = [
    Option('bouche', Icons.block_rounded, 'Bouché', couleur: AppColors.ouvrageBouche),
    Option('ordures', Icons.delete_rounded, 'Plein d\'ordures', couleur: AppColors.vigilanceOrange),
    Option('casse', Icons.broken_image_rounded, 'Cassé', couleur: AppColors.urgence),
    Option('bon', Icons.check_circle_rounded, 'En bon état', couleur: AppColors.ouvrageBon),
  ];
  static const _typesOuvrage = [('caniveau', 'Caniveau'), ('dalot', 'Dalot'), ('canal', 'Canal'), ('exutoire', 'Sortie d\'eau')];
  /// Situations de crise (GE08) : chacune garde son type côté serveur.
  static const _ouEau = [
    ('eau_rue', 'Eau dans la rue'),
    ('eau_maison', 'Eau dans les maisons'),
    ('route_coupee', 'Route coupée'),
    ('debordement', 'Caniveau qui déborde'),
    ('glissement', 'Glissement de terrain'),
  ];
  static const _durees = [('heures', 'Quelques heures'), ('jour', 'Un jour'), ('jours', 'Plusieurs jours'), ('inconnu', 'Je ne sais pas')];
  static const _besoins = [
    Option('evacuation', Icons.elderly_rounded, 'Aider à partir', couleur: AppColors.vigilanceOrange),
    Option('abri', Icons.night_shelter_rounded, 'Un abri', couleur: AppColors.calme),
    Option('eau', Icons.water_drop_rounded, 'Eau potable'),
    Option('nourriture', Icons.restaurant_rounded, 'Nourriture', couleur: AppColors.ouvrageCure),
  ];

  String? _choix; // caniveau, eau, aide
  // Caniveau
  String _typeOuvrage = 'caniveau';
  String? _etat;
  // Eau
  String? _hauteur;
  String _ouEauChoisi = 'eau_rue';
  DateTime? _date; // null = aujourd'hui
  String _duree = 'inconnu';
  bool _preciser = false;
  // Aide
  String? _besoin;
  int _personnes = 1;
  bool _fragile = false;
  // Commun
  LatLng? _lieuManuel;
  bool _carteVisible = false;
  String? _photo;
  bool _envoi = false;
  (TypeContribution, bool)? _merci; // type envoyé, hors connexion

  void _choisir(String c) => setState(() {
        _choix = c;
        _photo = null;
      });

  void _reinitialiser() => setState(() {
        _choix = null;
        _typeOuvrage = 'caniveau';
        _etat = _hauteur = _besoin = _photo = null;
        _ouEauChoisi = 'eau_rue';
        _date = null;
        _duree = 'inconnu';
        _preciser = false;
        _personnes = 1;
        _fragile = false;
        _lieuManuel = null;
        _carteVisible = false;
        _merci = null;
      });

  /// Un glissement de terrain n'a pas de hauteur d'eau.
  bool _hauteurUtile(bool crise) => !(crise && _ouEauChoisi == 'glissement');

  bool get _reponduAuPrincipal => switch (_choix) {
        'caniveau' => _etat != null,
        'eau' => _hauteur != null || !_hauteurUtile(ref.read(vigilanceProvider) != null),
        'aide' => _besoin != null,
        _ => false,
      };

  Future<void> _envoyer(LatLng lieu, bool crise) async {
    setState(() => _envoi = true);
    final (type, donnees) = switch (_choix!) {
      'caniveau' => (TypeContribution.ouvrage, {'type_ouvrage': _typeOuvrage, 'etat': _etat!}),
      'eau' when crise => (
          TypeContribution.situation,
          {'type_situation': _ouEauChoisi, if (_hauteurUtile(crise)) 'hauteur_classe': _hauteur!}
        ),
      'eau' => (
          TypeContribution.repere,
          {
            'hauteur_classe': _hauteur!,
            'duree': _duree,
            'date_episode': (_date ?? DateTime.now()).toIso8601String().substring(0, 10),
            'date_precision': 'jour',
          }
        ),
      _ => (
          TypeContribution.assistance,
          {'type_besoin': _besoin!, 'nb_personnes': '$_personnes', 'personne_vulnerable': _fragile ? 'oui' : 'non'}
        ),
    };
    final horsConnexion = await ref.read(horsConnexionProvider.future);
    await ref.read(fileAttenteProvider.notifier).ajouter(Contribution(
          id: const Uuid().v4(),
          type: type,
          donnees: donnees,
          latitude: lieu.latitude,
          longitude: lieu.longitude,
          creeLe: DateTime.now(),
          photoChemin: _photo,
          zoneId: ref.read(zoneSuivieProvider).code,
        ));
    if (mounted) {
      setState(() {
        _envoi = false;
        _merci = (type, horsConnexion);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final crise = ref.watch(vigilanceProvider) != null;
    final gps = ref.watch(positionSaisieProvider);
    final lieu = _lieuManuel ?? gps.value;
    final file = ref.watch(fileAttenteProvider).value ?? const [];
    final enAttente = file.where((c) => c.statut == StatutEnvoi.enAttente).length;
    final demandes = file.where((c) => c.type == TypeContribution.assistance).toList();
    final retours = ref.watch(retoursDemandesProvider);

    // Ouvrage déjà connu juste à côté : on propose de le confirmer.
    final proche = gps.value == null
        ? null
        : ref
            .watch(ouvragesProvider)
            .map((o) => (o, distanceM(gps.value!, o.position)))
            .where((e) => e.$2 <= rayonProcheM)
            .fold<(Ouvrage, double)?>(null, (m, e) => m == null || e.$2 < m.$2 ? e : m)
            ?.$1;

    // En crise, l'eau et l'aide passent devant (mode crise) ; sinon le caniveau.
    final choix = crise ? ['eau', 'aide', 'caniveau'] : ['caniveau', 'eau', 'aide'];

    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        const EnTeteEcran(
          titre: 'Je signale',
          aide: 'Touchez ce que vous voyez.',
          rubrique: 'Signaler',
          icone: Icons.campaign_rounded,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BandeauDanger(onTap: () => context.push('/urgence')),
              const SizedBox(height: 16),
              if (_merci != null)
                _Merci(type: _merci!.$1, horsConnexion: _merci!.$2, onAutre: _reinitialiser)
              else ...[
                if (proche != null && _choix == null) ...[
                  _DejaSignale(ouvrage: proche),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    for (final (i, c) in choix.indexed) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(child: _GrandChoix(code: c, choisi: _choix == c, onTap: () => _choisir(c))),
                    ],
                  ],
                ),
                if (_choix != null) ...[
                  const SizedBox(height: 20),
                  ..._question(crise),
                  const SizedBox(height: 20),
                  _ligneLieu(gps, lieu),
                  // Pas de photo pour l'aide, ni en crise (GE08 : envoi de quelques ko).
                  if (_choix == 'caniveau' || (_choix == 'eau' && !crise)) ...[
                    const SizedBox(height: 12),
                    BoutonPhoto(chemin: _photo, onPhoto: (p) => setState(() => _photo = p)),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const Key('envoyer'),
                    onPressed: _reponduAuPrincipal && lieu != null && !_envoi ? () => _envoyer(lieu, crise) : null,
                    icon: const Icon(Icons.send_rounded),
                    label: Text(_choix == 'aide' ? 'Envoyer la demande' : 'Envoyer'),
                  ),
                  const SizedBox(height: 6),
                  const Source('Marche sans Internet : envoi automatique au retour du réseau.'),
                ],
              ],
              if (file.isNotEmpty) ...[
                const SizedBox(height: 20),
                _MesEnvois(enAttente: enAttente, envoyes: file.length - enAttente),
              ],
              if (demandes.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Mes demandes d\'aide', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final d in demandes.reversed) _SuiviDemande(d, retour: retours[d.id]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// La seule question utile pour le choix fait, sur le même écran.
  List<Widget> _question(bool crise) {
    final titre = Theme.of(context).textTheme.titleMedium;
    return switch (_choix) {
      'caniveau' => [
          Text('Dans quel état ?', style: titre),
          const SizedBox(height: 10),
          ChoixCompact(options: _etats, valeur: _etat, onChoix: (v) => setState(() => _etat = v)),
          const SizedBox(height: 14),
          const Text('C\'est un :', style: TextStyle(color: AppColors.texteSecondaire)),
          const SizedBox(height: 6),
          ChoixPuces(options: _typesOuvrage, valeur: _typeOuvrage, onChoix: (v) => setState(() => _typeOuvrage = v)),
        ],
      // En crise : ce qui se passe d'abord (GE08), puis la hauteur si elle a un sens.
      'eau' when crise => [
          Text('Que se passe-t-il ?', style: titre),
          const SizedBox(height: 8),
          ChoixPuces(options: _ouEau, valeur: _ouEauChoisi, onChoix: (v) => setState(() => _ouEauChoisi = v)),
          if (_hauteurUtile(crise)) ...[
            const SizedBox(height: 16),
            Text('Jusqu\'où monte l\'eau ?', style: titre),
            const SizedBox(height: 10),
            ChoixHauteur(valeur: _hauteur, onChoix: (v) => setState(() => _hauteur = v)),
          ],
        ],
      'eau' => [
          Text('Jusqu\'où est montée l\'eau ?', style: titre),
          const SizedBox(height: 10),
          ChoixHauteur(valeur: _hauteur, onChoix: (v) => setState(() => _hauteur = v)),
          const SizedBox(height: 14),
          if (!_preciser)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _preciser = true),
                icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                label: Text(_date == null ? 'Aujourd\'hui · c\'était avant ?' : 'Le ${formatDate(_date!).split(' à ').first}'),
              ),
            )
          else ...[
            const Text('Quand ?', style: TextStyle(color: AppColors.texteSecondaire)),
            const SizedBox(height: 6),
            ChoixPuces(
              options: const [('aujourdhui', 'Aujourd\'hui'), ('hier', 'Hier'), ('autre', 'Une autre date')],
              valeur: _date == null ? 'aujourdhui' : (DateUtils.isSameDay(_date, DateTime.now().subtract(const Duration(days: 1))) ? 'hier' : 'autre'),
              onChoix: _choisirDate,
            ),
            const SizedBox(height: 10),
            const Text('Combien de temps ?', style: TextStyle(color: AppColors.texteSecondaire)),
            const SizedBox(height: 6),
            ChoixPuces(options: _durees, valeur: _duree, onChoix: (v) => setState(() => _duree = v)),
          ],
        ],
      _ => [
          const _EncadreDanger(),
          const SizedBox(height: 14),
          Text('De quoi avez-vous besoin ?', style: titre),
          const SizedBox(height: 10),
          ChoixCompact(options: _besoins, valeur: _besoin, onChoix: (v) => setState(() => _besoin = v)),
          const SizedBox(height: 14),
          _Compteur(valeur: _personnes, onChange: (v) => setState(() => _personnes = v)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _fragile,
            onChanged: (v) => setState(() => _fragile = v),
            title: const Text('Une personne fragile parmi nous'),
            subtitle: const Text('Bébé, personne âgée, malade, handicap, grossesse'),
          ),
        ],
    };
  }

  Future<void> _choisirDate(String quand) async {
    final maintenant = DateTime.now();
    if (quand == 'aujourdhui') return setState(() => _date = null);
    if (quand == 'hier') return setState(() => _date = maintenant.subtract(const Duration(days: 1)));
    final d = await showDatePicker(
      context: context,
      initialDate: maintenant,
      firstDate: DateTime(2000),
      lastDate: maintenant,
      helpText: 'Date de l\'inondation',
    );
    if (d != null) setState(() => _date = d);
  }

  /// Lieu rempli d'office par le GPS ; la carte ne sert qu'en secours.
  Widget _ligneLieu(AsyncValue<LatLng> gps, LatLng? lieu) {
    final zone = ref.read(zoneSuivieProvider);
    final echec = gps.hasError && _lieuManuel == null;
    final Widget ligne;
    if (lieu != null && !_carteVisible) {
      ligne = Row(children: [
          const Icon(Icons.check_circle_rounded, color: AppColors.calme),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_lieuManuel == null ? 'Position trouvée' : 'Lieu placé sur la carte',
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.calme)),
          ),
          TextButton(onPressed: () => setState(() => _carteVisible = true), child: const Text('Corriger')),
        ]);
    } else if (gps.isLoading && !gps.hasError && !_carteVisible) {
      ligne = const Row(children: [
        SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
        SizedBox(width: 10),
        Flexible(child: Text('Recherche de votre position…')),
      ]);
    } else {
      ligne = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.touch_app_rounded, color: AppColors.vigilanceOrange),
            SizedBox(width: 8),
            Expanded(child: Text('Touchez la carte à l\'endroit exact.')),
          ]),
          if (echec)
            TextButton.icon(
              onPressed: () => ref.invalidate(positionSaisieProvider),
              icon: const Icon(Icons.my_location_rounded, size: 18),
              label: const Text('Réessayer le GPS'),
            ),
        ],
      );
    }
    final carte = (echec && lieu == null) || _carteVisible || (lieu == null && !gps.isLoading);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ligne,
        if (carte) ...[
          const SizedBox(height: 8),
          CarteLieu(
            centre: gps.value ?? zone.centre,
            position: lieu,
            onPosition: (p) => setState(() => _lieuManuel = p),
          ),
        ],
        const SizedBox(height: 4),
        const Source('Votre position sert uniquement à ce signalement.'),
      ],
    );
  }
}

class _GrandChoix extends StatelessWidget {
  const _GrandChoix({required this.code, required this.choisi, required this.onTap});
  final String code;
  final bool choisi;
  final VoidCallback onTap;

  static const _infos = {
    'caniveau': (Icons.water_damage_rounded, 'Caniveau', AppColors.vigilanceOrange),
    'eau': (Icons.flood_rounded, 'Inondation', AppColors.primaire),
    'aide': (Icons.volunteer_activism_rounded, 'Besoin d\'aide', AppColors.calme),
  };

  @override
  Widget build(BuildContext context) {
    final (icone, libelle, couleur) = _infos[code]!;
    return Material(
      key: Key('choix-$code'),
      color: choisi ? couleur.withValues(alpha: 0.10) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: choisi ? couleur : AppColors.bordure, width: choisi ? 3 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            children: [
              Picto(icone, couleur: couleur, taille: 54),
              const SizedBox(height: 8),
              Text(libelle,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(fontSize: 14, fontWeight: choisi ? FontWeight.w700 : FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un ouvrage déjà signalé à côté : une touche pour confirmer (TR02).
class _DejaSignale extends ConsumerWidget {
  const _DejaSignale({required this.ouvrage});
  final Ouvrage ouvrage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final confirme = ref.watch(confirmesProvider).contains(ouvrage.id);
    final etat = switch (ouvrage.etat) {
      EtatOuvrage.bouche => 'signalé bouché',
      EtatOuvrage.bon => 'signalé en bon état',
      EtatOuvrage.cure => 'nettoyé récemment',
    };
    return Card(
      key: const Key('deja-signale'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Déjà signalé à côté de vous', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('${ouvrage.type} ${ouvrage.nom.isEmpty ? '' : '· ${ouvrage.nom} '}: $etat. C\'est toujours le cas ?'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: confirme
                      ? const Text('Merci, vous avez confirmé', style: TextStyle(color: AppColors.calme, fontWeight: FontWeight.w700))
                      : FilledButton.icon(
                          onPressed: () => ref.read(confirmesProvider.notifier).confirmer(ouvrage.id),
                          icon: const Icon(Icons.thumb_up_alt_rounded),
                          label: const Text('Oui'),
                        ),
                ),
                const SizedBox(width: 8),
                TextButton(onPressed: () => context.push('/ouvrage/${ouvrage.id}'), child: const Text('Voir le suivi')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Merci extends StatelessWidget {
  const _Merci({required this.type, required this.horsConnexion, required this.onAutre});
  final TypeContribution type;
  final bool horsConnexion;
  final VoidCallback onAutre;

  @override
  Widget build(BuildContext context) {
    final message = horsConnexion
        ? 'Enregistré sur votre téléphone. L\'envoi se fera tout seul dès le retour du réseau.'
        : switch (type) {
            TypeContribution.assistance =>
              'Votre demande est envoyée. Un modérateur la vérifie puis la transmet au service concerné. Suivez-la ci-dessous.',
            _ => 'C\'est enregistré. D\'autres habitants confirmeront avant l\'affichage sur la carte.',
          };
    final couleur = horsConnexion ? AppColors.horsConnexion : AppColors.calme;
    return Card(
      key: const Key('merci'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(horsConnexion ? Icons.cloud_upload_outlined : Icons.check_circle_rounded, size: 56, color: couleur),
            const SizedBox(height: 8),
            Text('Merci !', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 14),
            OutlinedButton(onPressed: onAutre, child: const Text('Signaler autre chose')),
          ],
        ),
      ),
    );
  }
}

/// RM05, T18 : le danger immédiat n'est jamais une demande d'aide.
class _EncadreDanger extends StatelessWidget {
  const _EncadreDanger();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('encadre-danger'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.urgenceClair, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          const Expanded(
            child: Text('Danger immédiat ? N\'envoyez pas de demande.',
                style: TextStyle(color: AppColors.urgence, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.urgence, minimumSize: const Size(0, 44)),
            onPressed: () => launchUrl(Uri(scheme: 'tel', path: '180')),
            icon: const Icon(Icons.phone_rounded),
            label: const Text('180'),
          ),
        ],
      ),
    );
  }
}

/// Compteur – et + : pas de clavier à ouvrir.
class _Compteur extends StatelessWidget {
  const _Compteur({required this.valeur, required this.onChange});
  final int valeur;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Text('Combien de personnes ?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
        IconButton.filledTonal(
          tooltip: 'Une personne de moins',
          onPressed: valeur > 1 ? () => onChange(valeur - 1) : null,
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(
          width: 48,
          child: Text('$valeur',
              key: const Key('nb-personnes'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.primaire)),
        ),
        IconButton.filledTonal(
          tooltip: 'Une personne de plus',
          onPressed: valeur < 50 ? () => onChange(valeur + 1) : null,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}

/// Suivi d'une demande d'aide (GE13, critère T18 : statut visible par le
/// demandeur ; contrat §2.9) : envoyée, vérifiée et transmise par la
/// modération, prise en charge puis résolue par le service.
class _SuiviDemande extends StatelessWidget {
  const _SuiviDemande(this.demande, {this.retour});
  final Contribution demande;
  final RetourDemande? retour;

  static const _libelles = {
    'evacuation': 'Aider à partir',
    'abri': 'Un abri',
    'eau': 'Eau potable',
    'nourriture': 'Nourriture',
  };

  @override
  Widget build(BuildContext context) {
    final etape = etapeDemande(envoyee: demande.statut == StatutEnvoi.envoye, retour: retour);
    final personnes = demande.donnees['nb_personnes'] ?? '1';
    final refusee = etape == EtapeDemande.nonRetenue;
    final atteint = refusee ? 1 : etape.index; // nombre d'étapes franchies
    const etapes = ['Envoyée', 'Vérifiée', 'En charge', 'Résolue'];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${_libelles[demande.donnees['type_besoin']] ?? 'Aide'} · $personnes personne${personnes == '1' ? '' : 's'}',
                style: Theme.of(context).textTheme.titleMedium),
            Text('Demandée le ${formatDate(demande.creeLe)}',
                style: const TextStyle(fontSize: 12, color: AppColors.texteSecondaire)),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final (i, e) in etapes.indexed)
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i < atteint ? (refusee ? AppColors.texteSecondaire : AppColors.donnee) : AppColors.bordure,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(e,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: i == atteint - 1 ? FontWeight.w700 : FontWeight.w400,
                              color: i < atteint ? AppColors.donnee : AppColors.texteSecondaire,
                            )),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              messageDemande(etape, retour),
              key: const Key('statut-demande'),
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rassure l'habitant : ce qu'il a saisi hors connexion n'est pas perdu.
class _MesEnvois extends StatelessWidget {
  const _MesEnvois({required this.enAttente, required this.envoyes});
  final int enAttente;
  final int envoyes;

  @override
  Widget build(BuildContext context) {
    final attente = enAttente > 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Picto(attente ? Icons.cloud_upload_outlined : Icons.cloud_done_rounded,
                couleur: attente ? AppColors.horsConnexion : AppColors.calme, taille: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mes signalements', style: Theme.of(context).textTheme.titleMedium),
                  Text(
                    attente
                        ? '$enAttente en attente du réseau · $envoyes envoyé${envoyes > 1 ? 's' : ''}'
                        : 'Tout est envoyé ($envoyes)',
                    style: const TextStyle(fontSize: 13, color: AppColors.texteSecondaire),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BandeauDanger extends StatelessWidget {
  const _BandeauDanger({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.urgenceClair,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.phone_in_talk_rounded, color: AppColors.urgence),
              SizedBox(width: 10),
              Expanded(
                child: Text('Danger immédiat ? Appelez le 180',
                    style: TextStyle(color: AppColors.urgence, fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.urgence),
            ],
          ),
        ),
      ),
    );
  }
}
