/// =====================================================================
///  Données reçues de l'appli + petites analyses.
///
///  On réutilise directement les modèles de l'appli (Dart pur) :
///  le serveur manipule exactement les mêmes objets (Appel, Contact…).
///
///  Les données sont rangées dans des FICHIERS (dossier temporaire du
///  système) et non en mémoire : Claude Desktop lance une instance du
///  serveur MCP par session, une seule peut écouter le port 8090, et
///  toutes doivent pourtant voir les mêmes données.
/// =====================================================================
library;

import 'dart:convert';
import 'dart:io';

import '../../lib/models/modeles.dart';
import '../../lib/models/modeles_json.dart';

// ---------------------------------------------------------------------
//  État d'un compte (= d'un onglet de l'appli)
// ---------------------------------------------------------------------

class EtatCompte {
  EtatCompte({
    required this.compte,
    required this.journal,
    required this.contacts,
    required this.messages,
    required this.recuLe,
  });

  factory EtatCompte.depuisJson(Map<String, Object?> j, {DateTime? recuLe}) {
    List<Map<String, Object?>> liste(String cle) => [
          for (final e in (j[cle] as List? ?? const []))
            (e as Map).cast<String, Object?>(),
        ];
    return EtatCompte(
      compte: normaliserNumero(j['compte'] as String? ?? '?'),
      journal: liste('journal').map(appelDepuisJson).toList()
        ..sort((a, b) => b.debut.compareTo(a.debut)),
      contacts: liste('contacts').map(contactDepuisJson).toList(),
      messages: liste('messages').map(messageDepuisJson).toList()
        ..sort((a, b) => b.recuLe.compareTo(a.recuLe)),
      recuLe: recuLe ?? DateTime.now(),
    );
  }

  /// « données reçues à l'instant / il y a 5 min » : l'appli renvoie son
  /// état toutes les 30 s tant qu'elle tourne. Au-delà d'une minute,
  /// elle est probablement fermée et les données peuvent être anciennes.
  String get fraicheur {
    final minutes = DateTime.now().difference(recuLe).inMinutes;
    if (minutes < 1) return "données de l'appli à jour";
    return "⚠️ dernières données reçues il y a $minutes min : l'appli est "
        'peut-être fermée';
  }

  final String compte;

  /// Du plus récent au plus ancien.
  final List<Appel> journal;
  final List<Contact> contacts;
  final List<MessageRecu> messages;
  final DateTime recuLe;

  Contact? contactDe(String numero) {
    final n = normaliserNumero(numero);
    for (final c in contacts) {
      if (normaliserNumero(c.numero) == n) return c;
    }
    return null;
  }
}

// ---------------------------------------------------------------------
//  Demandes de blocage (outil bloquer_numero)
// ---------------------------------------------------------------------

class DemandeBlocage {
  DemandeBlocage({
    required this.numero,
    required this.compte,
    required this.demandeLe,
    this.raison,
    this.dureeHeures,
  });

  final String numero;
  final String compte;
  final DateTime demandeLe;
  final String? raison;

  /// null = blocage définitif (groupe « Bloqué »).
  final int? dureeHeures;

  Map<String, Object?> toJson() => {
        'numero': numero,
        'compte': compte,
        'demandeLe': demandeLe.toIso8601String(),
        'raison': raison,
        'dureeHeures': dureeHeures,
        'statut': 'en_attente',
      };

  factory DemandeBlocage.depuisJson(Map<String, Object?> j) => DemandeBlocage(
        numero: j['numero'] as String,
        compte: j['compte'] as String,
        demandeLe: DateTime.parse(j['demandeLe'] as String),
        raison: j['raison'] as String?,
        dureeHeures: (j['dureeHeures'] as num?)?.toInt(),
      );
}

// ---------------------------------------------------------------------
//  Stockage partagé entre toutes les instances du serveur MCP
// ---------------------------------------------------------------------
//
//  <dossier temporaire>/gestionnaire_appels_mcp/
//     etat_<onglet>.json        ← un fichier par onglet de l'appli,
//                                 écrit par l'instance qui reçoit
//     demandes_blocage.json     ← écrit par l'outil bloquer_numero
//
//  Chaque outil relit les fichiers : toutes les instances voient donc
//  les mêmes données, quelle que soit celle qui tient le port 8090.
//
//  On range par ONGLET (identifiant envoyé par l'appli) et non par
//  compte : un onglet qui démarre en 400 puis passe en 500 remplace son
//  propre fichier sans écraser celui du vrai onglet 400.

class Donnees {
  Donnees({Directory? dossier})
      : dossier = dossier ??
            Directory('${Directory.systemTemp.path}'
                '${Platform.pathSeparator}gestionnaire_appels_mcp');

  final Directory dossier;

  /// L'appli renvoie tout toutes les 30 s (60 s si l'onglet est en
  /// arrière-plan) : passé ce délai, l'onglet est considéré comme fermé.
  static const oubliApres = Duration(minutes: 3);

  /// Port HTTP écouté par CETTE instance (null = une autre instance l'a).
  int? portEcoute;

  /// Pourquoi cette instance n'écoute pas (port déjà pris…).
  String? erreurEcoute;

  static final _nomValide = RegExp(r'^[0-9A-Za-z_+-]{1,64}$');

  String _chemin(String nom) => '${dossier.path}${Platform.pathSeparator}$nom';

  File _fichierOnglet(String onglet) => File(_chemin('etat_$onglet.json'));
  File get _fichierDemandes => File(_chemin('demandes_blocage.json'));

  /// Écriture « atomique » : fichier temporaire puis renommage, pour qu'une
  /// autre instance ne lise jamais un fichier à moitié écrit.
  void _ecrire(File fichier, String contenu) {
    dossier.createSync(recursive: true);
    final temporaire = File('${fichier.path}.$pid.tmp');
    temporaire.writeAsStringSync(contenu, flush: true);
    temporaire.renameSync(fichier.path);
  }

  /// Appelé par le récepteur HTTP quand l'appli envoie son état.
  void mettreAJour(Map<String, Object?> json) {
    final etat = EtatCompte.depuisJson(json); // vérifie le format au passage
    // Ancienne appli sans identifiant d'onglet : rangement par compte.
    final onglet = json['instance'] as String? ?? 'compte-${etat.compte}';
    if (!_nomValide.hasMatch(etat.compte) || !_nomValide.hasMatch(onglet)) {
      throw FormatException('Compte ou onglet invalide : '
          '« ${etat.compte} » / « $onglet »');
    }
    _ecrire(_fichierOnglet(onglet), jsonEncode(json));
  }

  /// Onglets encore vivants (relus sur le disque), du plus récent au plus
  /// ancien. Les fichiers d'onglets muets depuis [oubliApres] sont ignorés
  /// (et supprimés quand c'est possible).
  List<EtatCompte> get _actifs {
    final actifs = <EtatCompte>[];
    if (!dossier.existsSync()) return actifs;
    final maintenant = DateTime.now();
    for (final fichier in dossier.listSync().whereType<File>()) {
      final nom = fichier.uri.pathSegments.last;
      if (!nom.startsWith('etat_') || !nom.endsWith('.json')) continue;
      try {
        final recuLe = fichier.lastModifiedSync();
        if (maintenant.difference(recuLe) > oubliApres) {
          fichier.deleteSync();
          continue;
        }
        final json = (jsonDecode(fichier.readAsStringSync()) as Map)
            .cast<String, Object?>();
        actifs.add(EtatCompte.depuisJson(json, recuLe: recuLe));
      } catch (_) {
        // Fichier en cours de remplacement : il sera relu au prochain appel.
      }
    }
    return actifs..sort((a, b) => b.recuLe.compareTo(a.recuLe));
  }

  List<String> get comptes =>
      {for (final e in _actifs) e.compte}.toList()..sort();

  /// État du compte demandé ; sans précision : le 400, sinon le plus récent.
  /// Si deux onglets utilisent le même compte : le dernier à avoir envoyé.
  EtatCompte? etat(String? compte) {
    final actifs = _actifs;
    if (compte != null && compte.trim().isNotEmpty) {
      final c = normaliserNumero(compte);
      return actifs.where((e) => e.compte == c).firstOrNull;
    }
    if (actifs.isEmpty) return null;
    return actifs.where((e) => e.compte == '400').firstOrNull ?? actifs.first;
  }

  /// Demandes de blocage en attente (relues sur le disque).
  List<DemandeBlocage> get demandesBlocage {
    try {
      final fichier = _fichierDemandes;
      if (!fichier.existsSync()) return [];
      return [
        for (final d in jsonDecode(fichier.readAsStringSync()) as List)
          DemandeBlocage.depuisJson((d as Map).cast<String, Object?>()),
      ];
    } catch (_) {
      return [];
    }
  }

  DemandeBlocage demanderBlocage({
    required String numero,
    required String compte,
    String? raison,
    int? dureeHeures,
  }) {
    final demande = DemandeBlocage(
      numero: normaliserNumero(numero),
      compte: compte,
      demandeLe: DateTime.now(),
      raison: raison,
      dureeHeures: dureeHeures,
    );
    // Une seule demande par numéro et par compte : la plus récente.
    final liste = demandesBlocage
      ..removeWhere(
          (d) => d.numero == demande.numero && d.compte == demande.compte)
      ..add(demande);
    _ecrire(_fichierDemandes, jsonEncode([for (final d in liste) d.toJson()]));
    return demande;
  }
}

// ---------------------------------------------------------------------
//  Périodes
// ---------------------------------------------------------------------

enum Periode {
  aujourdhui("aujourd'hui"),
  hier('hier'),
  septJours('les 7 derniers jours'),
  tout('depuis le lancement de l\'appli');

  const Periode(this.libelle);
  final String libelle;

  static Periode lire(String? texte) {
    final t = (texte ?? '').toLowerCase().replaceAll(RegExp(r"[\s'’_-]"), '');
    return switch (t) {
      'aujourdhui' || 'today' => Periode.aujourdhui,
      'hier' || 'yesterday' => Periode.hier,
      '7jours' || 'semaine' || '7j' || 'week' => Periode.septJours,
      _ => Periode.tout,
    };
  }

  bool contient(DateTime t, DateTime maintenant) {
    final jour = DateTime(maintenant.year, maintenant.month, maintenant.day);
    return switch (this) {
      Periode.aujourdhui => !t.isBefore(jour),
      Periode.hier => !t.isBefore(jour.subtract(const Duration(days: 1))) &&
          t.isBefore(jour),
      Periode.septJours => t.isAfter(maintenant.subtract(const Duration(days: 7))),
      Periode.tout => true,
    };
  }
}

// ---------------------------------------------------------------------
//  Petites fonctions d'analyse et de mise en forme
// ---------------------------------------------------------------------

bool estMasque(String numero) =>
    numero.isEmpty || numero == 'anonymous' || numero == 'unknown';

/// L'appel a été traité automatiquement par une règle du moteur.
bool estFiltre(Appel a) => switch (a.issue) {
      IssueAppel.redirige || IssueAppel.messagerie => true,
      IssueAppel.rejete =>
        a.regleAppliquee != null && a.regleAppliquee != 'Rejet manuel',
      _ => false,
    };

String libelleIssue(IssueAppel issue) => switch (issue) {
      IssueAppel.repondu => 'décroché',
      IssueAppel.manque => 'manqué',
      IssueAppel.rejete => 'rejeté',
      IssueAppel.redirige => 'redirigé',
      IssueAppel.messagerie => 'envoyé sur la messagerie',
      IssueAppel.emis => 'appel émis',
    };

String deux(int n) => n.toString().padLeft(2, '0');

String dateHeure(DateTime t) =>
    '${deux(t.day)}/${deux(t.month)} ${deux(t.hour)}:${deux(t.minute)}';

String duree(Duration d) => d.inSeconds < 60
    ? '${d.inSeconds} s'
    : '${d.inMinutes} min ${deux(d.inSeconds % 60)}';

/// « Lucas (300) [favori, pro] », « Numéro masqué » ou « 0162123456 ».
String designer(String numero, EtatCompte e) {
  if (estMasque(numero)) return 'Numéro masqué';
  final c = e.contactDe(numero);
  if (c == null) return '$numero (inconnu)';
  final groupes = c.groupes.isEmpty
      ? ''
      : ' [${c.groupes.map((g) => g.name).join(', ')}]';
  return '${c.nom} ($numero)$groupes';
}

/// Une ligne lisible pour l'IA.
String decrireAppel(Appel a, EtatCompte e) {
  final sens = a.sens == SensAppel.entrant ? 'reçu de' : 'émis vers';
  final detail = a.duree > Duration.zero ? ' (${duree(a.duree)})' : '';
  final regle =
      a.regleAppliquee == null ? '' : ' · règle : ${a.regleAppliquee}';
  return '- ${dateHeure(a.debut)} · $sens ${designer(a.numero, e)} · '
      '${libelleIssue(a.issue)}$detail$regle';
}
