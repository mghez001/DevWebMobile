import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../theme.dart';
import '../widgets/en_tete_page.dart';

/// Ouvre le formulaire : nouvelle règle si [regle] est null, sinon modification.
Future<void> ouvrirRegle(BuildContext context, {Regle? regle}) {
  return Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => RegleScreen(regle: regle)),
  );
}

/// Résumé d'une règle en une ligne, ex. « Inconnus · 18:00 → 09:00 → Messagerie ».
String resumeRegle(Regle r) {
  final c = r.condition;
  final morceaux = <String>[
    switch (c.appelant) {
      TypeAppelant.tous => 'Tous',
      TypeAppelant.inconnus => 'Inconnus',
      TypeAppelant.contacts => 'Contacts',
      TypeAppelant.groupe => 'Groupe ${_nomGroupe(c.groupe)}',
      TypeAppelant.numero => 'Numéro ${c.numero ?? '?'}',
      TypeAppelant.masques => 'Masqués',
    },
    if (c.jours != null && c.jours!.isNotEmpty) _resumeJours(c.jours!),
    if (c.plage != null) '${c.plage}',
    if (c.prefixes != null && c.prefixes!.isNotEmpty) 'Préfixes',
    if (c.siVacances) 'En vacances',
    if (c.siCalendrierOccupe) 'En rendez-vous',
  ];
  final a = r.action;
  final action = switch (a.type) {
    TypeAction.sonner => 'Sonner',
    TypeAction.rejeter => 'Rejeter (${a.codeSip})',
    TypeAction.messagerie => 'Messagerie',
    TypeAction.rediriger => 'Renvoyer vers ${a.cible ?? '?'}',
  };
  return '${morceaux.join(' · ')} → $action';
}

const _lettresJours = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

String _resumeJours(Set<int> jours) {
  final tries = jours.toList()..sort();
  return tries.map((j) => _lettresJours[j - 1]).join(' ');
}

String _nomGroupe(GroupeContact? g) => switch (g) {
      GroupeContact.favori => 'Favori',
      GroupeContact.pro => 'Pro',
      GroupeContact.perso => 'Perso',
      GroupeContact.bloque => 'Bloqué',
      null => '?',
    };

/// Formulaire d'une règle : qui appelle, quand, quoi faire.
class RegleScreen extends StatefulWidget {
  const RegleScreen({super.key, this.regle});

  /// Règle à modifier (null = nouvelle règle).
  final Regle? regle;

  @override
  State<RegleScreen> createState() => _RegleScreenState();
}

class _RegleScreenState extends State<RegleScreen> {
  late final Regle? _origine = widget.regle;
  bool get _nouvelle => _origine == null;

  // Champs du formulaire, pré-remplis avec la règle à modifier.
  late final _nom = TextEditingController(text: _origine?.nom ?? '');
  late final _numero =
      TextEditingController(text: _origine?.condition.numero ?? '');
  late final _cible =
      TextEditingController(text: _origine?.action.cible ?? '500');
  late final _message =
      TextEditingController(text: _origine?.action.messageTexte ?? '');
  late final _priorite =
      TextEditingController(text: '${_origine?.priorite ?? 10}');

  late TypeAppelant _appelant =
      _origine?.condition.appelant ?? TypeAppelant.tous;
  late GroupeContact _groupe =
      _origine?.condition.groupe ?? GroupeContact.pro;
  late final Set<int> _jours = {...?_origine?.condition.jours};
  late PlageHoraire? _plage = _origine?.condition.plage;
  late TypeAction _action = _origine?.action.type ?? TypeAction.messagerie;
  late int _codeSip = _origine?.action.codeSip ?? 603;

  @override
  void dispose() {
    _nom.dispose();
    _numero.dispose();
    _cible.dispose();
    _message.dispose();
    _priorite.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  //  Enregistrer / supprimer
  // ------------------------------------------------------------------

  /// Message d'erreur si le formulaire est incomplet, sinon null.
  String? _erreur() {
    if (_nom.text.trim().isEmpty) return 'Donne un nom à la règle.';
    if (_appelant == TypeAppelant.numero && _numero.text.trim().isEmpty) {
      return 'Indique le numéro concerné.';
    }
    if (_action == TypeAction.rediriger && _cible.text.trim().isEmpty) {
      return 'Indique le numéro vers lequel renvoyer.';
    }
    if (int.tryParse(_priorite.text.trim()) == null) {
      return 'La priorité doit être un nombre.';
    }
    return null;
  }

  Future<void> _enregistrer() async {
    final erreur = _erreur();
    if (erreur != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(erreur)));
      return;
    }
    final avant = _origine;
    final message = _message.text.trim();

    // Les champs absents du formulaire (préfixes, vacances, rendez-vous,
    // blocage…) sont recopiés depuis la règle d'origine pour ne pas les perdre.
    final condition = ConditionRegle(
      appelant: _appelant,
      groupe: _appelant == TypeAppelant.groupe ? _groupe : null,
      numero: _appelant == TypeAppelant.numero ? _numero.text.trim() : null,
      jours: _jours.isEmpty ? null : {..._jours},
      plage: _plage,
      prefixes: avant?.condition.prefixes,
      siCalendrierOccupe: avant?.condition.siCalendrierOccupe ?? false,
      siParticipantEvenement:
          avant?.condition.siParticipantEvenement ?? false,
      appelRepeteDans: avant?.condition.appelRepeteDans,
      nbAppelsMin: avant?.condition.nbAppelsMin,
      nbAppelsFenetre: avant?.condition.nbAppelsFenetre,
      siVacances: avant?.condition.siVacances ?? false,
    );
    final action = ActionRegle(
      type: _action,
      cible: _action == TypeAction.rediriger ? _cible.text.trim() : null,
      messageTexte: message.isEmpty ? null : message,
      envoyerMessageSip: message.isNotEmpty,
      codeSip: _codeSip,
      sonnerPendant: avant?.action.sonnerPendant,
      ensuite: avant?.action.ensuite,
      bloquerPendant: avant?.action.bloquerPendant,
    );

    await Services.regles.enregistrer(Regle(
      id: avant?.id ?? 'regle-${DateTime.now().millisecondsSinceEpoch}',
      nom: _nom.text.trim(),
      priorite: int.parse(_priorite.text.trim()),
      active: avant?.active ?? true,
      condition: condition,
      action: action,
    ));
    if (mounted) Navigator.pop(context);
  }

  Future<void> _supprimer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la règle ?'),
        content: Text('« ${_origine!.nom} » sera supprimée.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Couleurs.rouge),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await Services.regles.supprimer(_origine!.id);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _choisirHeure({required bool debut}) async {
    final plage = _plage ?? const PlageHoraire(Heure(18, 0), Heure(9, 0));
    final actuelle = debut ? plage.debut : plage.fin;
    final choix = await showTimePicker(
      context: context,
      initialTime:
          TimeOfDay(hour: actuelle.heures, minute: actuelle.minutes),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (choix == null) return;
    final heure = Heure(choix.hour, choix.minute);
    setState(() {
      _plage = debut
          ? PlageHoraire(heure, plage.fin)
          : PlageHoraire(plage.debut, heure);
    });
  }

  // ------------------------------------------------------------------
  //  Interface
  // ------------------------------------------------------------------

  /// Une rangée de pastilles à choix unique.
  Widget _choix<T>(
    List<(T, String)> options,
    T valeur,
    ValueChanged<T> choisir,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (v, libelle) in options)
          PuceFiltre(
            libelle: libelle,
            actif: v == valeur,
            onTap: () => setState(() => choisir(v)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final plage = _plage;
    return Scaffold(
      backgroundColor: Couleurs.fond,
      appBar: AppBar(
        backgroundColor: Couleurs.fond,
        actions: [
          if (!_nouvelle)
            IconButton(
              tooltip: 'Supprimer',
              onPressed: _supprimer,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 20, 20),
            child: Text(
              _nouvelle ? 'Nouvelle règle' : 'Modifier la règle',
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                color: Couleurs.texte,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ---- Nom ----
                TextField(
                  controller: _nom,
                  autofocus: _nouvelle,
                  decoration: champ('Nom de la règle',
                      icone: Icons.label_outline_rounded),
                ),
                const SizedBox(height: 24),

                // ---- Qui appelle ----
                const TitreSection('Qui appelle'),
                Carte(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _choix(
                        const [
                          (TypeAppelant.tous, 'Tout le monde'),
                          (TypeAppelant.inconnus, 'Inconnus'),
                          (TypeAppelant.contacts, 'Contacts'),
                          (TypeAppelant.groupe, 'Un groupe'),
                          (TypeAppelant.numero, 'Un numéro'),
                          (TypeAppelant.masques, 'Masqués'),
                        ],
                        _appelant,
                        (v) => _appelant = v,
                      ),
                      if (_appelant == TypeAppelant.groupe) ...[
                        const SizedBox(height: 16),
                        _choix(
                          const [
                            (GroupeContact.favori, 'Favori'),
                            (GroupeContact.pro, 'Pro'),
                            (GroupeContact.perso, 'Perso'),
                            (GroupeContact.bloque, 'Bloqué'),
                          ],
                          _groupe,
                          (v) => _groupe = v,
                        ),
                      ],
                      if (_appelant == TypeAppelant.numero) ...[
                        const SizedBox(height: 16),
                        TextField(
                          controller: _numero,
                          keyboardType: TextInputType.phone,
                          decoration: champ('Numéro',
                              icone: Icons.dialpad_rounded),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // ---- Quand ----
                const TitreSection('Quand'),
                Carte(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Jours (aucun = tous les jours)',
                          style: TextStyle(color: Couleurs.texteDoux)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var j = 1; j <= 7; j++)
                            PuceFiltre(
                              libelle: _lettresJours[j - 1],
                              actif: _jours.contains(j),
                              onTap: () => setState(() {
                                if (!_jours.remove(j)) _jours.add(j);
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SwitchListTile(
                        value: plage != null,
                        onChanged: (oui) => setState(() {
                          _plage = oui
                              ? const PlageHoraire(Heure(18, 0), Heure(9, 0))
                              : null;
                        }),
                        title: const Text('Seulement à certaines heures'),
                        contentPadding: EdgeInsets.zero,
                      ),
                      if (plage != null)
                        Row(
                          children: [
                            const Text('De '),
                            OutlinedButton(
                              onPressed: () => _choisirHeure(debut: true),
                              child: Text('${plage.debut}'),
                            ),
                            const Text('  à  '),
                            OutlinedButton(
                              onPressed: () => _choisirHeure(debut: false),
                              child: Text('${plage.fin}'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // ---- Action ----
                const TitreSection('Que faire'),
                Carte(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _choix(
                        const [
                          (TypeAction.sonner, 'Sonner'),
                          (TypeAction.messagerie, 'Messagerie vocale'),
                          (TypeAction.rejeter, 'Rejeter'),
                          (TypeAction.rediriger, 'Renvoyer'),
                        ],
                        _action,
                        (v) => _action = v,
                      ),
                      if (_action == TypeAction.rejeter) ...[
                        const SizedBox(height: 16),
                        _choix(
                          const [
                            (603, 'Refus (603)'),
                            (486, 'Occupé (486)'),
                            (480, 'Indisponible (480)'),
                          ],
                          _codeSip,
                          (v) => _codeSip = v,
                        ),
                      ],
                      if (_action == TypeAction.rediriger) ...[
                        const SizedBox(height: 16),
                        TextField(
                          controller: _cible,
                          keyboardType: TextInputType.phone,
                          decoration: champ('Renvoyer vers le numéro',
                              icone: Icons.phone_forwarded_rounded),
                        ),
                      ],
                      const SizedBox(height: 16),
                      TextField(
                        controller: _message,
                        maxLines: 3,
                        minLines: 1,
                        decoration: champ(
                            'SMS envoyé à l’appelant (facultatif)',
                            icone: Icons.sms_outlined),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Message texte envoyé en plus de l’action ci-dessus. '
                        'Remplacés automatiquement : {nom} → nom du contact, '
                        '{fin} → heure de fin du rendez-vous en cours, '
                        '{retour} → date de retour de vacances.',
                        style:
                            TextStyle(fontSize: 12, color: Couleurs.texteDoux),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // ---- Priorité ----
                const TitreSection('Priorité'),
                TextField(
                  controller: _priorite,
                  keyboardType: TextInputType.number,
                  decoration: champ('Priorité',
                      icone: Icons.low_priority_rounded),
                ),
                const SizedBox(height: 6),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Plus le nombre est petit, plus la règle est testée tôt. '
                    'La première règle qui correspond décide.',
                    style: TextStyle(fontSize: 12, color: Couleurs.texteDoux),
                  ),
                ),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: _enregistrer,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_nouvelle ? 'Créer la règle' : 'Enregistrer'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
