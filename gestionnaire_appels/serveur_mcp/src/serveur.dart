/// =====================================================================
///  Le serveur MCP : les outils que l'IA peut appeler.
///
///  Chaque outil = une description (Tool) + une fonction qui répond.
///  Les réponses sont du texte en français : c'est l'IA qui analyse,
///  résume et conseille à partir de ces données.
/// =====================================================================
library;

import 'dart:async';

import 'package:dart_mcp/server.dart';

import '../../lib/models/modeles.dart';
import 'donnees.dart';

const _instructions = '''
Serveur MCP du projet « Gestionnaire d'appels » (appli Flutter + serveur SIP
Asterisk). Il donne accès, pour chaque compte SIP de l'appli (400, 500…), au
journal des appels, aux contacts (avec leurs groupes : favori, bloque, pro,
perso) et aux messages texte reçus.

Chaque appel du journal indique son issue (décroché, manqué, rejeté, redirigé,
envoyé sur la messagerie, émis) et, le cas échéant, la règle du moteur qui a
décidé (ex. « Contact bloqué », « Numéros indésirables », « Ne pas déranger »,
« Numéro masqué », anti-harcèlement…).

Repères :
- « anonymous » ou « Numéro masqué » : l'appelant a masqué son numéro.
- Les préfixes 0162, 0163, 0270, 0271, 0377, 0378, 0424, 0425, 0568, 0569,
  0948, 0949 sont réservés au démarchage commercial (ARCEP).
- bloquer_numero ENREGISTRE seulement une demande : l'application ne
  l'applique pas encore toute seule. Demande confirmation à l'utilisateur
  avant de l'appeler, et précise-lui que c'est une demande.

Réponds en français.''';

base class ServeurGestionnaireAppels extends MCPServer with ToolsSupport {
  ServeurGestionnaireAppels(super.channel, {required this.donnees})
      : super.fromStreamChannel(
          implementation: Implementation(
            name: 'gestionnaire-appels',
            version: '1.0.0',
          ),
          instructions: _instructions,
        ) {
    registerTool(_outilJournal, _journal);
    registerTool(_outilStatistiques, _statistiques);
    registerTool(_outilFiltres, _filtres);
    registerTool(_outilHistorique, _historique);
    registerTool(_outilBloquer, _bloquer);
  }

  final Donnees donnees;

  // ===================================================================
  //  Paramètres communs
  // ===================================================================

  static final _periode = Schema.string(
    description: "Période : « aujourdhui », « hier », « 7jours » ou « tout » "
        '(par défaut : tout, c.-à-d. depuis le lancement de l\'appli).',
  );

  static final _compte = Schema.string(
    description: 'Compte SIP de l\'appli à consulter (ex. « 400 » ou « 500 »). '
        'Par défaut : le 400, sinon le dernier compte qui a envoyé ses données.',
  );

  String? _arg(CallToolRequest r, String cle) {
    final v = r.arguments?[cle];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  CallToolResult _texte(String texte) =>
      CallToolResult(content: [TextContent(text: texte)]);

  /// Message clair quand il n'y a pas de données, avec la cause probable.
  CallToolResult _sansDonnees(String? compte) {
    if (compte != null && donnees.comptes.isNotEmpty) {
      return _texte('Aucune donnée pour le compte $compte. '
          'Comptes disponibles : ${donnees.comptes.join(', ')}.');
    }
    final reception = donnees.portEcoute != null
        ? 'cette instance écoute sur http://127.0.0.1:${donnees.portEcoute}'
        : 'une autre instance du serveur MCP tient le port 8090 et partage '
            'ses données ici (${donnees.erreurEcoute ?? ''})';
    return _texte("Aucune donnée reçue de l'application. Causes possibles : "
        "appli non lancée, ou lancée avant le branchement de l'exportateur "
        '(la redémarrer), ou appli sur un vrai téléphone (le serveur '
        "n'écoute que sur cet ordinateur ; Chrome et l'émulateur Android "
        'fonctionnent). Vérification : http://127.0.0.1:8090/ doit lister le '
        'compte dans Chrome. [Réception : $reception]');
  }

  // ===================================================================
  //  1. journal_appels
  // ===================================================================

  final _outilJournal = Tool(
    name: 'journal_appels',
    description: "Liste les appels du journal de l'appli (du plus récent au "
        "plus ancien), avec leur issue et la règle du moteur qui a décidé.",
    annotations: ToolAnnotations(readOnlyHint: true, title: "Journal d'appels"),
    inputSchema: Schema.object(
      properties: {
        'periode': _periode,
        'filtre': Schema.string(
          description: '« tous » (défaut), « manques », « filtres » '
              '(traités automatiquement par une règle), « repondus » ou '
              '« emis ».',
        ),
        'compte': _compte,
      },
    ),
  );

  FutureOr<CallToolResult> _journal(CallToolRequest r) {
    final etat = donnees.etat(_arg(r, 'compte'));
    if (etat == null) return _sansDonnees(_arg(r, 'compte'));

    final periode = Periode.lire(_arg(r, 'periode'));
    final filtre = (_arg(r, 'filtre') ?? 'tous').toLowerCase();
    final maintenant = DateTime.now();

    final appels = etat.journal.where((a) {
      if (!periode.contient(a.debut, maintenant)) return false;
      return switch (filtre) {
        'manques' || 'manque' => a.issue == IssueAppel.manque,
        'filtres' || 'filtre' => estFiltre(a),
        'repondus' || 'repondu' => a.issue == IssueAppel.repondu,
        'emis' => a.sens == SensAppel.sortant,
        _ => true,
      };
    }).toList();

    if (appels.isEmpty) {
      return _texte('Compte ${etat.compte} : aucun appel ($filtre) '
          '${periode.libelle} (${etat.fraicheur}).');
    }
    const max = 50;
    return _texte([
      'Compte ${etat.compte} (${etat.fraicheur}) : ${appels.length} appel(s) '
          '($filtre) ${periode.libelle}'
          '${appels.length > max ? ' — les $max plus récents' : ''} :',
      for (final a in appels.take(max)) decrireAppel(a, etat),
    ].join('\n'));
  }

  // ===================================================================
  //  2. statistiques
  // ===================================================================

  final _outilStatistiques = Tool(
    name: 'statistiques',
    description: "Bilan chiffré des appels : volumes par issue, temps passé "
        'en communication, appelants les plus fréquents et règles du moteur '
        'les plus déclenchées.',
    annotations: ToolAnnotations(readOnlyHint: true, title: 'Statistiques'),
    inputSchema: Schema.object(
      properties: {'periode': _periode, 'compte': _compte},
    ),
  );

  FutureOr<CallToolResult> _statistiques(CallToolRequest r) {
    final etat = donnees.etat(_arg(r, 'compte'));
    if (etat == null) return _sansDonnees(_arg(r, 'compte'));

    final periode = Periode.lire(_arg(r, 'periode'));
    final maintenant = DateTime.now();
    final appels = etat.journal
        .where((a) => periode.contient(a.debut, maintenant))
        .toList();
    final recus = appels.where((a) => a.sens == SensAppel.entrant).toList();

    int nb(IssueAppel issue) => appels.where((a) => a.issue == issue).length;
    final enCommunication =
        appels.fold(Duration.zero, (total, a) => total + a.duree);

    // Appelants les plus fréquents (appels reçus).
    final parNumero = <String, int>{};
    for (final a in recus) {
      parNumero.update(a.numero, (n) => n + 1, ifAbsent: () => 1);
    }
    final topAppelants = parNumero.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Règles les plus déclenchées.
    final parRegle = <String, int>{};
    for (final a in appels.where((a) => a.regleAppliquee != null)) {
      parRegle.update(a.regleAppliquee!, (n) => n + 1, ifAbsent: () => 1);
    }
    final topRegles = parRegle.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return _texte([
      'Statistiques du compte ${etat.compte} ${periode.libelle} '
          '(${etat.fraicheur}) :',
      '- ${appels.length} appel(s) : ${recus.length} reçu(s), '
          '${appels.length - recus.length} émis',
      '- décrochés : ${nb(IssueAppel.repondu)} · manqués : ${nb(IssueAppel.manque)}',
      '- filtrés automatiquement : ${appels.where(estFiltre).length} '
          '(messagerie : ${nb(IssueAppel.messagerie)}, redirigés : '
          '${nb(IssueAppel.redirige)}, rejetés : ${nb(IssueAppel.rejete)})',
      '- temps total en communication : ${duree(enCommunication)}',
      '- messages texte reçus : ${etat.messages.where((m) => periode.contient(m.recuLe, maintenant)).length}',
      if (topAppelants.isNotEmpty) 'Appelants les plus fréquents :',
      for (final e in topAppelants.take(5))
        '  - ${designer(e.key, etat)} : ${e.value} appel(s)',
      if (topRegles.isNotEmpty) 'Règles du moteur les plus déclenchées :',
      for (final e in topRegles.take(5)) '  - ${e.key} : ${e.value} fois',
    ].join('\n'));
  }

  // ===================================================================
  //  3. appels_filtres
  // ===================================================================

  final _outilFiltres = Tool(
    name: 'appels_filtres',
    description: 'Appels interceptés automatiquement par le moteur de règles '
        '(messagerie, redirection, rejet), regroupés par règle, avec les '
        'numéros concernés.',
    annotations:
        ToolAnnotations(readOnlyHint: true, title: 'Appels filtrés'),
    inputSchema: Schema.object(
      properties: {'periode': _periode, 'compte': _compte},
    ),
  );

  FutureOr<CallToolResult> _filtres(CallToolRequest r) {
    final etat = donnees.etat(_arg(r, 'compte'));
    if (etat == null) return _sansDonnees(_arg(r, 'compte'));

    final periode = Periode.lire(_arg(r, 'periode'));
    final maintenant = DateTime.now();
    final filtres = etat.journal
        .where((a) => estFiltre(a) && periode.contient(a.debut, maintenant))
        .toList();
    if (filtres.isEmpty) {
      return _texte('Compte ${etat.compte} : aucun appel filtré '
          '${periode.libelle}.');
    }

    final parRegle = <String, List<Appel>>{};
    for (final a in filtres) {
      parRegle.putIfAbsent(a.regleAppliquee ?? 'Sans règle', () => []).add(a);
    }

    return _texte([
      'Compte ${etat.compte} : ${filtres.length} appel(s) filtré(s) '
          '${periode.libelle} :',
      for (final e in parRegle.entries) ...[
        '',
        '« ${e.key} » — ${e.value.length} appel(s) :',
        for (final a in e.value) '  ${decrireAppel(a, etat)}',
      ],
    ].join('\n'));
  }

  // ===================================================================
  //  4. historique_numero
  // ===================================================================

  final _outilHistorique = Tool(
    name: 'historique_numero',
    description: "Tout ce que l'on sait d'un numéro : fiche contact et "
        'groupes, appels échangés, messages texte reçus, demande de blocage '
        'éventuelle.',
    annotations:
        ToolAnnotations(readOnlyHint: true, title: "Historique d'un numéro"),
    inputSchema: Schema.object(
      properties: {
        'numero': Schema.string(
          description: 'Numéro à examiner (ex. « 500 », « 0162123456 »).',
        ),
        'compte': _compte,
      },
      required: ['numero'],
    ),
  );

  FutureOr<CallToolResult> _historique(CallToolRequest r) {
    final etat = donnees.etat(_arg(r, 'compte'));
    if (etat == null) return _sansDonnees(_arg(r, 'compte'));

    final numero = normaliserNumero(_arg(r, 'numero') ?? '');
    final appels = etat.journal
        .where((a) => normaliserNumero(a.numero) == numero)
        .toList();
    final messages = etat.messages
        .where((m) => normaliserNumero(m.numero) == numero)
        .toList();
    final demande = donnees.demandesBlocage
        .where((d) => d.numero == numero && d.compte == etat.compte)
        .firstOrNull;
    final contact = etat.contactDe(numero);

    return _texte([
      'Numéro $numero, vu depuis le compte ${etat.compte} :',
      contact == null
          ? '- pas dans les contacts'
          : '- contact « ${contact.nom} », groupes : '
              '${contact.groupes.isEmpty ? 'aucun' : contact.groupes.map((g) => g.name).join(', ')}',
      if (demande != null)
        '- demande de blocage en attente depuis ${dateHeure(demande.demandeLe)}'
            '${demande.raison == null ? '' : ' (« ${demande.raison} »)'}',
      '- ${appels.length} appel(s) :',
      for (final a in appels) '  ${decrireAppel(a, etat)}',
      '- ${messages.length} message(s) texte reçu(s) :',
      for (final m in messages) '  - ${dateHeure(m.recuLe)} : « ${m.texte} »',
    ].join('\n'));
  }

  // ===================================================================
  //  5. bloquer_numero (sans canal retour pour l'instant)
  // ===================================================================

  final _outilBloquer = Tool(
    name: 'bloquer_numero',
    description: "Enregistre une DEMANDE de blocage d'un numéro (démarcheur, "
        "harceleur…). Pour l'instant, la demande est seulement mémorisée par "
        "le serveur : l'appli ne l'applique pas encore automatiquement.",
    annotations: ToolAnnotations(
      title: 'Bloquer un numéro',
      readOnlyHint: false,
      destructiveHint: false,
      idempotentHint: true,
    ),
    inputSchema: Schema.object(
      properties: {
        'numero': Schema.string(description: 'Numéro à bloquer.'),
        'raison': Schema.string(
          description: 'Pourquoi bloquer (ex. « démarchage », « 6 appels '
              'sans réponse en 20 min »).',
        ),
        'duree_heures': Schema.int(
          description: 'Durée du blocage en heures. Absent = définitif.',
          minimum: 1,
        ),
        'compte': _compte,
      },
      required: ['numero'],
    ),
  );

  FutureOr<CallToolResult> _bloquer(CallToolRequest r) {
    final numeroBrut = _arg(r, 'numero');
    if (numeroBrut == null || estMasque(normaliserNumero(numeroBrut))) {
      return CallToolResult(
        content: [
          TextContent(
            text: 'Numéro invalide : on ne peut pas bloquer un numéro '
                'masqué (la règle « Numéro masqué » les traite déjà).',
          ),
        ],
        isError: true,
      );
    }
    final etat = donnees.etat(_arg(r, 'compte'));
    final compte = etat?.compte ?? _arg(r, 'compte') ?? '400';
    final duree = r.arguments?['duree_heures'];

    final demande = donnees.demanderBlocage(
      numero: numeroBrut,
      compte: compte,
      raison: _arg(r, 'raison'),
      dureeHeures: duree is num ? duree.toInt() : null,
    );

    return _texte([
      'Demande de blocage enregistrée pour ${demande.numero} '
          '(compte $compte, ${demande.dureeHeures == null ? 'définitif' : 'pendant ${demande.dureeHeures} h'}).',
      "⚠️ L'application ne l'applique pas encore automatiquement : la "
          'demande est en attente sur le serveur MCP (GET /demandes-blocage).',
      'Demandes en attente : ${donnees.demandesBlocage.map((d) => '${d.numero} (${d.compte})').join(', ')}.',
    ].join('\n'));
  }
}
