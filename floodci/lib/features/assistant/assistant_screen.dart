import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/composants.dart';
import '../../data/assistant.dart';

/// Assistant FloodCi : des réponses courtes, tirées des données de l'app,
/// et toujours une porte vers le 180 en cas de danger (RM05).
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _saisie = TextEditingController();
  final _defilement = ScrollController();

  static const _suggestions = [
    'Où m\'abriter ?',
    'Va-t-il pleuvoir ?',
    'Y a-t-il une vigilance ?',
    'Que préparer avant ?',
    'Comment signaler un caniveau ?',
  ];

  @override
  void dispose() {
    _saisie.dispose();
    _defilement.dispose();
    super.dispose();
  }

  Future<void> _envoyer(String question) async {
    _saisie.clear();
    await ref.read(conversationProvider.notifier).envoyer(question);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_defilement.hasClients) {
        _defilement.animateTo(_defilement.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(conversationProvider);
    return Scaffold(
      backgroundColor: AppColors.fond,
      appBar: AppBar(title: const Text('Assistant FloodCi')),
      body: SafeArea(
        child: Column(
          children: [
            _BandeauDanger(onTap: () => launchUrl(Uri(scheme: 'tel', path: '180'))),
            Expanded(
              child: ListView(
                controller: _defilement,
                padding: const EdgeInsets.all(16),
                children: [
                  for (final m in messages) _Bulle(m),
                  if (messages.length == 1) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in _suggestions)
                          ActionChip(label: Text(s), onPressed: () => _envoyer(s), backgroundColor: Colors.white),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Source('Réponses automatiques, à vérifier. Ne remplace pas les consignes officielles.'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('question'),
                      controller: _saisie,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _envoyer,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Votre question…',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const Key('envoyer-question'),
                    tooltip: 'Envoyer',
                    onPressed: () => _envoyer(_saisie.text),
                    icon: const Icon(Icons.send_rounded),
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
      child: InkWell(
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.phone_in_talk_rounded, color: AppColors.urgence),
              SizedBox(width: 10),
              Expanded(
                child: Text('En danger ? N\'attendez pas de réponse : appelez le 180.',
                    style: TextStyle(color: AppColors.urgence, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bulle extends StatelessWidget {
  const _Bulle(this.m);
  final MessageAssistant m;

  @override
  Widget build(BuildContext context) {
    final moi = m.deLHabitant;
    return Align(
      alignment: moi ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: moi ? AppColors.primaire : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(moi ? 18 : 4),
              bottomRight: Radius.circular(moi ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m.texte, style: TextStyle(fontSize: 14, color: moi ? Colors.white : AppColors.texte, height: 1.35)),
              if (m.source != null) ...[
                const SizedBox(height: 6),
                Source('Source : ${m.source}'),
              ],
              if (m.actions.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in m.actions)
                      a == ActionAssistant.urgence
                          ? FilledButton.icon(
                              style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.urgence, minimumSize: const Size(0, 44)),
                              onPressed: () => context.push(a.route),
                              icon: const Icon(Icons.call_rounded),
                              label: Text(a.libelle),
                            )
                          : OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                              onPressed: () => a.route == '/contribuer' || a.route == '/carte' || a.route == '/conseils'
                                  ? context.go(a.route)
                                  : context.push(a.route),
                              child: Text(a.libelle),
                            ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
