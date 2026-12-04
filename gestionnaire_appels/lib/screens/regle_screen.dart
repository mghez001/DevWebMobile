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

/// Résumé d'une règle en une phrase, dans l'ordre Qui · Quand → Alors.
/// Ex. « Tout le monde, de 18:00 à 09:00 → messagerie + SMS ».
String resumeRegle(Regle r) {
  final c = r.condition;
  final prefixes = c.prefixes ?? const <String>[];
  final qui = switch (c.appelant) {
    TypeAppelant.tous when prefixes.isNotEmpty =>
      'Numéros en ${prefixes.take(2).join(', ')}'
          '${prefixes.length > 2 ? '… (${prefixes.length} préfixes)' : ''}',
    TypeAppelant.tous => 'Tout le monde',
    TypeAppelant.inconnus => 'Les inconnus',
    TypeAppelant.contacts => 'Les contacts',
    TypeAppelant.groupe => 'Groupe ${nomGroupe(c.groupe)}',
    TypeAppelant.numero => 'Le ${c.numero ?? '?'}',
    TypeAppelant.masques => 'Les numéros masqués',
  };
  final quand = <String>[
    if (c.jours != null && c.jours!.isNotEmpty) _resumeJours(c.jours!),
    if (c.plage != null) 'de ${c.plage!.debut} à ${c.plage!.fin}',
    if (c.siCalendrierOccupe) 'pendant un rendez-vous',
    if (c.siParticipantEvenement) 's’il est dans la réunion',
    if (c.siVacances) 'en vacances',
  ];
  final a = r.action;
  final sms = a.envoyerMessageSip && a.messageTexte != null ? ' + SMS' : '';
  final alors = switch (a.type) {
    TypeAction.sonner => 'sonne',
    TypeAction.rejeter => 'rejet (${a.codeSip})',
    TypeAction.messagerie => 'messagerie',
    TypeAction.rediriger => 'renvoi vers le ${a.cible ?? '?'}',
  };
  return '${[qui, ...quand].join(', ')} → $alors$sms';
}

const _nomsJours = ['Lu', 'Ma', 'Me', 'Je', 'Ve', 'Sa', 'Di'];

String _resumeJours(Set<int> jours) {
  final tries = jours.toList()..sort();
  return tries.map((j) => _nomsJours[j - 1]).join(' ');
}

String nomGroupe(GroupeContact? g) => switch (g) {
  GroupeContact.favori => 'Favori',
  GroupeContact.pro => 'Pro',
  GroupeContact.perso => 'Perso',
  GroupeContact.bloque => 'Bloqué',
  null => '?',
};

/// Formulaire d'une règle, en trois blocs comme dans le moteur :
/// QUI appelle, QUAND, ALORS (que faire).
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
  late final _numero = TextEditingController(
    text: _origine?.condition.numero ?? '',
  );
  late final _cible = TextEditingController(
    text: _origine?.action.cible ?? '500',
  );
  late final _message = TextEditingController(
    text: _origine?.action.messageTexte ?? '',
  );
  late final _priorite = TextEditingController(
    text: '${_origine?.priorite ?? 10}',
  );

  late TypeAppelant _appelant =
      _origine?.condition.appelant ?? TypeAppelant.tous;
  late GroupeContact _groupe = _origine?.condition.groupe ?? GroupeContact.pro;
  late final Set<int> _jours = {...?_origine?.condition.jours};
  late PlageHoraire? _plage = _origine?.condition.plage;
  late bool _rendezVous = _origine?.condition.siCalendrierOccupe ?? false;
  late bool _vacances = _origine?.condition.siVacances ?? false;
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
      confirmer(context, erreur);
      return;
    }
    final avant = _origine;
    final message = _message.text.trim();

    // Les champs absents du formulaire (préfixes, participant, blocage…)
    // sont recopiés depuis la règle d'origine pour ne pas les perdre.
    final condition = ConditionRegle(
      appelant: _appelant,
      groupe: _appelant == TypeAppelant.groupe ? _groupe : null,
      numero: _appelant == TypeAppelant.numero ? _numero.text.trim() : null,
      jours: _jours.isEmpty ? null : {..._jours},
      plage: _plage,
      prefixes: avant?.condition.prefixes,
      siCalendrierOccupe: _rendezVous,
      siParticipantEvenement: avant?.condition.siParticipantEvenement ?? false,
      appelRepeteDans: avant?.condition.appelRepeteDans,
      nbAppelsMin: avant?.condition.nbAppelsMin,
      nbAppelsFenetre: avant?.condition.nbAppelsFenetre,
      siVacances: _vacances,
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

    final nom = _nom.text.trim();
    await Services.regles.enregistrer(
      Regle(
        id: avant?.id ?? 'regle-${DateTime.now().millisecondsSinceEpoch}',
        nom: nom,
        priorite: int.parse(_priorite.text.trim()),
        active: avant?.active ?? true,
        condition: condition,
        action: action,
      ),
    );
    if (!mounted) return;
    confirmer(
      context,
      _nouvelle ? 'Règle « $nom » créée' : 'Règle « $nom » enregistrée',
    );
    Navigator.pop(context);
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
    if (!mounted) return;
    confirmer(context, 'Règle « ${_origine.nom} » supprimée');
    Navigator.pop(context);
  }

  Future<void> _choisirHeure({required bool debut}) async {
    final plage = _plage ?? const PlageHoraire(Heure(18, 0), Heure(9, 0));
    final actuelle = debut ? plage.debut : plage.fin;
    final choix = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: actuelle.heures, minute: actuelle.minutes),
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
    final prefixes = _origine?.condition.prefixes ?? const <String>[];
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (!_nouvelle)
            IconButton(
              tooltip: 'Supprimer',
              onPressed: _supprimer,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      // Bouton toujours visible en bas (formulaire long sur téléphone).
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _enregistrer,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_nouvelle ? 'Créer la règle' : 'Enregistrer'),
                ),
              ),
            ),
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                child: Text(
                  _nouvelle ? 'Nouvelle règle' : 'Modifier la règle',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: Couleurs.texte,
                  ),
                ),
              ),
              TextField(
                controller: _nom,
                autofocus: _nouvelle,
                style: const TextStyle(fontSize: 17),
                // Fond blanc : le champ est posé sur le fond ivoire de la page.
                decoration: champ(
                  'Nom de la règle',
                  icone: Icons.label_outline_rounded,
                ).copyWith(fillColor: Couleurs.surface),
              ),
              const SizedBox(height: 20),

              // ---- QUI ----
              _Bloc(
                titre: 'Qui',
                question: 'Qui appelle ?',
                icone: Icons.person_search_rounded,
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
                      decoration: champ('Numéro', icone: Icons.dialpad_rounded),
                    ),
                  ],
                  if (prefixes.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Seulement les numéros qui commencent par : '
                      '${prefixes.join(', ')}',
                      style: const TextStyle(
                        fontSize: 15,
                        color: Couleurs.texteDoux,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),

              // ---- QUAND ----
              _Bloc(
                titre: 'Quand',
                question: 'À quel moment ?',
                icone: Icons.schedule_rounded,
                children: [
                  const Text(
                    'Jours (aucun = tous les jours)',
                    style: TextStyle(fontSize: 15, color: Couleurs.texteDoux),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 8,
                    children: [
                      for (var j = 1; j <= 7; j++)
                        PuceFiltre(
                          libelle: _nomsJours[j - 1],
                          actif: _jours.contains(j),
                          onTap: () => setState(() {
                            if (!_jours.remove(j)) _jours.add(j);
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('De', style: TextStyle(fontSize: 16)),
                        OutlinedButton(
                          onPressed: () => _choisirHeure(debut: true),
                          child: Text('${plage.debut}'),
                        ),
                        const Text('à', style: TextStyle(fontSize: 16)),
                        OutlinedButton(
                          onPressed: () => _choisirHeure(debut: false),
                          child: Text('${plage.fin}'),
                        ),
                      ],
                    ),
                  SwitchListTile(
                    value: _rendezVous,
                    onChanged: (v) => setState(() => _rendezVous = v),
                    title: const Text('Pendant un rendez-vous'),
                    subtitle: const Text('Un événement « occupé » de l’agenda'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  SwitchListTile(
                    value: _vacances,
                    onChanged: (v) => setState(() => _vacances = v),
                    title: const Text('Pendant les vacances'),
                    subtitle: const Text(
                      'Un événement « vacances » ou « congé »',
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ---- ALORS ----
              _Bloc(
                titre: 'Alors',
                question: 'Que faire de l’appel ?',
                icone: Icons.call_split_rounded,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (type, libelle) in const [
                        (TypeAction.sonner, 'Sonner'),
                        (TypeAction.messagerie, 'Messagerie'),
                        (TypeAction.rejeter, 'Rejeter'),
                        (TypeAction.rediriger, 'Renvoyer'),
                      ])
                        PuceFiltre(
                          libelle: libelle,
                          icone: iconeDe(type),
                          couleur: couleurDe(type),
                          actif: _action == type,
                          onTap: () => setState(() => _action = type),
                        ),
                    ],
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
                      decoration: champ(
                        'Renvoyer vers le numéro',
                        icone: Icons.phone_forwarded_rounded,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: _message,
                    // Le champ grandit avec le texte : rien n'est coupé.
                    maxLines: null,
                    minLines: 2,
                    decoration: champ(
                      'SMS à l’appelant (facultatif)',
                      icone: Icons.sms_outlined,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Envoyé en plus de l’action. Remplacés automatiquement : '
                    '{nom} → nom du contact, {fin} → fin du rendez-vous, '
                    '{retour} → date de retour de vacances.',
                    style: TextStyle(fontSize: 14, color: Couleurs.texteDoux),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ---- Priorité ----
              TextField(
                controller: _priorite,
                keyboardType: TextInputType.number,
                decoration: champ(
                  'Priorité',
                  icone: Icons.low_priority_rounded,
                ).copyWith(fillColor: Couleurs.surface),
              ),
              const SizedBox(height: 6),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Plus le nombre est petit, plus la règle est testée tôt. '
                  'La première règle qui correspond décide.',
                  style: TextStyle(fontSize: 14, color: Couleurs.texteDoux),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un bloc nommé du formulaire (Qui / Quand / Alors).
class _Bloc extends StatelessWidget {
  const _Bloc({
    required this.titre,
    required this.question,
    required this.icone,
    required this.children,
  });

  final String titre;
  final String question;
  final IconData icone;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Carte(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Couleurs.encre,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icone, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Text(
                  titre,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Couleurs.texte,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    question,
                    style: const TextStyle(
                      fontSize: 15,
                      color: Couleurs.texteDoux,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}
