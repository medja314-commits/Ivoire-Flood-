import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/position.dart';
import '../core/widgets/bandeaux.dart';
import 'capteurs.dart';
import 'demo_data.dart';
import 'models.dart';

/// Assistant FloodCi : répond aux questions des habitants à partir des
/// données de l'app (quartier, vigilance, pluie prévue, abris, bons gestes).
///
/// Règles :
/// - un danger immédiat ne passe jamais par l'IA : la réponse « appelez le
///   180 » est donnée tout de suite, sur le téléphone, même sans réseau (RM05) ;
/// - l'assistant n'émet aucune vigilance : il répète ce que l'app sait déjà,
///   avec sa source (RM02) ;
/// - la clé de l'IA n'est jamais dans l'app : les questions passent par la
///   fonction serveur `assistant` (contrat §4). Sans réseau, ou tant que
///   cette fonction n'existe pas, l'assistant local répond.

/// Ce que l'assistant peut proposer de faire : une liste fermée, pour que
/// la réponse d'une IA ne puisse jamais ouvrir autre chose.
enum ActionAssistant {
  urgence('Urgence 180', '/urgence'),
  abris('Voir les abris', '/abris'),
  pluie('Pluie prévue', '/pluie'),
  vigilance('Vigilance du jour', '/vigilance'),
  signaler('Je signale', '/contribuer'),
  conseils('Les bons gestes', '/conseils'),
  carte('Voir la carte', '/carte');

  const ActionAssistant(this.libelle, this.route);
  final String libelle;
  final String route;
}

class MessageAssistant {
  const MessageAssistant({required this.deLHabitant, required this.texte, this.actions = const [], this.source});
  final bool deLHabitant;
  final String texte;
  final List<ActionAssistant> actions;

  /// D'où vient l'information (« prévision Open-Meteo », « SODEXAM »…), affichée sous la réponse.
  final String? source;
}

/// Ce que l'app sait au moment de la question : envoyé au serveur avec la
/// question pour que l'IA réponde à partir de faits, pas d'imagination.
class ContexteAssistant {
  const ContexteAssistant({
    required this.quartier,
    this.vigilance,
    this.pluie48hMm,
    this.sourcePluie,
    this.abriProche,
    this.distanceAbriM,
    this.informations = const [],
    this.fiches = const {},
  });

  final String quartier;
  final Vigilance? vigilance;
  final double? pluie48hMm;
  final String? sourcePluie;
  final Abri? abriProche;
  final double? distanceAbriM;
  final List<String> informations;
  final Map<String, List<FicheConseil>> fiches;
}

/// Minuscules sans accents ni ponctuation : « Où m'abriter ? » → « ou m abriter ».
String normaliser(String s) {
  const accents = {'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'î': 'i', 'ï': 'i',
    'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', '’': ' ', '\'': ' '};
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    b.write(accents[c] ?? c);
  }
  return ' ${b.toString().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r' +'), ' ').trim()} ';
}

bool _contient(String texte, List<String> mots) => mots.any(texte.contains);

const _motsDanger = [
  'emporte', 'coince', 'piege', 'noy', 'au secours', 'aidez moi', 'sauvez', 'blesse', 'effondr', 'eboul',
  'glissement', 'monte vite', 'eau monte', 'sur le toit', 'electrocut', 'urgence', 'en danger', 'mourir', ' mort',
];

/// Danger immédiat : vérifié sur le téléphone avant tout appel au serveur (RM05).
bool estDangerImmediat(String question) => _contient(normaliser(question), _motsDanger);

const reponseDanger = MessageAssistant(
  deLHabitant: false,
  texte: 'Si vous ou quelqu\'un êtes en danger maintenant, appelez tout de suite le 180 (sapeurs-pompiers). '
      'En attendant : montez en hauteur, ne traversez pas l\'eau qui coule, éloignez-vous des caniveaux '
      'et des fils électriques.',
  actions: [ActionAssistant.urgence],
);

/// Réponses calculées sur le téléphone : hors connexion, ou en secours du serveur.
MessageAssistant repondreLocalement(String question, ContexteAssistant c) {
  if (estDangerImmediat(question)) return reponseDanger;
  final q = normaliser(question);

  if (_contient(q, ['abri', 'refuge', 'dormir', 'heberg', 'loger', 'evacu', 'partir', 'ou aller'])) {
    final a = c.abriProche;
    if (a == null) {
      return const MessageAssistant(
        deLHabitant: false,
        texte: 'Aucun abri désigné n\'est ouvert pour le moment. Si vous devez partir, allez chez des proches '
            'en hauteur, loin des caniveaux. En danger, appelez le 180.',
        actions: [ActionAssistant.abris, ActionAssistant.urgence],
      );
    }
    final distance = c.distanceAbriM == null ? '' : ' (à ${formatDistance(c.distanceAbriM!)})';
    return MessageAssistant(
      deLHabitant: false,
      texte: 'L\'abri ouvert le plus proche de ${c.quartier} est ${a.nom}$distance. '
          'Il reste ${a.capacite - a.occupation} places. Prenez vos papiers, vos médicaments et de l\'eau.',
      actions: const [ActionAssistant.abris],
      source: 'Abri désigné par ${a.designePar}',
    );
  }

  if (_contient(q, ['pluie', 'pleuv', 'meteo', 'temps qu', 'averse', 'orage'])) {
    final mm = c.pluie48hMm;
    if (mm == null) {
      return const MessageAssistant(deLHabitant: false, texte: 'Je n\'ai pas de prévision de pluie pour le moment.',
          actions: [ActionAssistant.pluie]);
    }
    final force = mm >= 50 ? 'beaucoup de pluie' : mm >= 15 ? 'de la pluie modérée' : 'peu de pluie';
    return MessageAssistant(
      deLHabitant: false,
      texte: 'Pour ${c.quartier}, on prévoit $force sur 48 heures : environ ${mm.round()} mm. '
          'C\'est une prévision de modèle, pas une vigilance officielle.',
      actions: const [ActionAssistant.pluie],
      source: c.sourcePluie,
    );
  }

  if (_contient(q, ['vigilance', 'alerte', 'sodexam', 'niveau', 'risque', 'inond'])) {
    final v = c.vigilance;
    final infos = c.informations.isEmpty ? '' : '\n\nInformation pour votre quartier : ${c.informations.first}';
    return MessageAssistant(
      deLHabitant: false,
      texte: v == null
          ? 'Aucune vigilance SODEXAM en cours pour ${c.quartier}.$infos'
          : 'Vigilance ${v.niveau.name} en cours (${v.phenomene}) jusqu\'au ${formatDate(v.fin)}.$infos',
      actions: const [ActionAssistant.vigilance],
      source: v == null ? null : 'Bulletin SODEXAM ${v.referenceBulletin}',
    );
  }

  if (_contient(q, ['caniveau', 'dalot', 'ordure', 'bouche', 'signal', 'canal'])) {
    return const MessageAssistant(
      deLHabitant: false,
      texte: 'Ouvrez « Je signale », touchez « Caniveau » puis son état. Le lieu est pris par le GPS, '
          'la photo est facultative. Ça marche aussi sans Internet : l\'envoi se fait au retour du réseau.',
      actions: [ActionAssistant.signaler],
    );
  }

  if (_contient(q, ['besoin', 'nourriture', 'manger', 'eau potable', 'boire', 'aide'])) {
    return const MessageAssistant(
      deLHabitant: false,
      texte: 'Dans « Je signale », touchez « Besoin d\'aide » et choisissez ce qu\'il vous faut. Un modérateur '
          'vérifie la demande et la transmet au service concerné ; vous suivez chaque étape dans l\'app. '
          'En danger, n\'attendez pas : appelez le 180.',
      actions: [ActionAssistant.signaler, ActionAssistant.urgence],
    );
  }

  if (_contient(q, ['numero', 'telephone', 'appeler', 'pompier', 'secours', 'police', 'samu'])) {
    return const MessageAssistant(
      deLHabitant: false,
      texte: 'Sapeurs-pompiers : 180. Les autres numéros vérifiés sont sur l\'écran Urgence, '
          'qui permet aussi de partager votre position.',
      actions: [ActionAssistant.urgence],
    );
  }

  final phase = _contient(q, ['apres', 'retour', 'nettoy', 'rentrer'])
      ? 'Après'
      : _contient(q, ['pendant', 'que faire', 'quoi faire', 'maison'])
          ? 'Pendant'
          : _contient(q, ['prepar', 'avant', 'sac', 'kit', 'proteger'])
              ? 'Avant'
              : null;
  if (phase != null && (c.fiches[phase]?.isNotEmpty ?? false)) {
    final gestes = c.fiches[phase]!.map((f) => '• ${f.titre} : ${f.texte}').join('\n');
    return MessageAssistant(
      deLHabitant: false,
      texte: '${phase == 'Avant' ? 'Pour vous préparer' : phase == 'Pendant' ? 'Pendant une inondation' : 'Après une inondation'} :\n$gestes',
      actions: const [ActionAssistant.conseils],
    );
  }

  if (_contient(q, ['bonjour', 'salut', 'bonsoir', 'merci'])) {
    return MessageAssistant(deLHabitant: false, texte: 'Bonjour ! Je réponds sur ${c.quartier} : pluie, vigilance, abris, bons gestes.');
  }

  return const MessageAssistant(
    deLHabitant: false,
    texte: 'Je n\'ai pas compris. Je peux vous dire où est l\'abri le plus proche, s\'il va pleuvoir, '
        's\'il y a une vigilance, ou comment signaler un caniveau.',
  );
}

/// Accès à l'assistant. La version serveur (IA) appellera la fonction
/// `assistant` (contrat §4) ; la clé de l'IA reste sur le serveur.
abstract class ServiceAssistant {
  Future<MessageAssistant> repondre(String question, ContexteAssistant contexte, List<MessageAssistant> historique);
}

class AssistantLocal implements ServiceAssistant {
  const AssistantLocal();
  @override
  Future<MessageAssistant> repondre(String question, ContexteAssistant contexte, List<MessageAssistant> historique) async =>
      repondreLocalement(question, contexte);
}

/// En attendant la fonction serveur, l'assistant local répond.
final serviceAssistantProvider = Provider<ServiceAssistant>((ref) => const AssistantLocal());

final contexteAssistantProvider = Provider<ContexteAssistant>((ref) {
  final zone = ref.watch(zoneSuivieProvider);
  final prevision = ref.watch(previsionProvider);
  final ouverts = ref.watch(abrisProvider).where((a) => a.ouvert && !a.plein).toList()
    ..sort((a, b) => distanceM(zone.centre, a.position).compareTo(distanceM(zone.centre, b.position)));
  final abri = ouverts.firstOrNull;
  return ContexteAssistant(
    quartier: zone.libelle,
    vigilance: ref.watch(vigilanceProvider),
    pluie48hMm: prevision.cumul48hMm,
    sourcePluie: prevision.source,
    abriProche: abri,
    distanceAbriM: abri == null ? null : distanceM(zone.centre, abri.position),
    informations: ref.watch(informationsQuartierProvider).map((i) => i.message).toList(),
    fiches: ref.watch(fichesProvider),
  );
});

const messageAccueil = MessageAssistant(
  deLHabitant: false,
  texte: 'Bonjour, je suis l\'assistant FloodCi. Posez-moi une question sur la pluie, les abris, '
      'la vigilance ou les bons gestes.',
);

final conversationProvider = NotifierProvider<Conversation, List<MessageAssistant>>(Conversation.new);

class Conversation extends Notifier<List<MessageAssistant>> {
  bool enCours = false;

  @override
  List<MessageAssistant> build() => const [messageAccueil];

  Future<void> envoyer(String question) async {
    final q = question.trim();
    if (q.isEmpty || enCours) return;
    final historique = state;
    state = [...state, MessageAssistant(deLHabitant: true, texte: q)];
    // Danger immédiat : réponse sur le téléphone, sans attendre le serveur (RM05).
    if (estDangerImmediat(q)) {
      state = [...state, reponseDanger];
      return;
    }
    final contexte = ref.read(contexteAssistantProvider);
    enCours = true;
    MessageAssistant reponse;
    try {
      reponse = await ref
          .read(serviceAssistantProvider)
          .repondre(q, contexte, historique)
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      // Serveur injoignable : l'assistant local prend le relais.
      reponse = repondreLocalement(q, contexte);
    } finally {
      enCours = false;
    }
    if (ref.mounted) state = [...state, reponse];
  }
}
