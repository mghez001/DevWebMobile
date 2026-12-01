/// =====================================================================
///  Données reçues de l'appli + petites analyses.
///
///  On réutilise directement les modèles de l'appli (Dart pur) :
///  le serveur manipule exactement les mêmes objets (Appel, Contact…).
/// =====================================================================
library;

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

  factory EtatCompte.depuisJson(Map<String, Object?> j) {
    List<Map<String, Object?>> liste(String cle) => [
          for (final e in (j[cle] as List? ?? const []))
            (e as Map).cast<String, Object?>(),
        ];
    return EtatCompte(
      compte: j['compte'] as String? ?? '?',
      journal: liste('journal').map(appelDepuisJson).toList()
        ..sort((a, b) => b.debut.compareTo(a.debut)),
      contacts: liste('contacts').map(contactDepuisJson).toList(),
      messages: liste('messages').map(messageDepuisJson).toList()
        ..sort((a, b) => b.recuLe.compareTo(a.recuLe)),
      recuLe: DateTime.now(),
    );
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
}

// ---------------------------------------------------------------------
//  Stockage en mémoire, partagé entre le récepteur HTTP et les outils MCP
// ---------------------------------------------------------------------

class Donnees {
  final Map<String, EtatCompte> _parCompte = {};
  final List<DemandeBlocage> demandesBlocage = [];

  void mettreAJour(Map<String, Object?> json) {
    final etat = EtatCompte.depuisJson(json);
    _parCompte[etat.compte] = etat;
  }

  List<String> get comptes => _parCompte.keys.toList()..sort();

  /// État du compte demandé ; sans précision : le 400, sinon le plus récent.
  EtatCompte? etat(String? compte) {
    if (compte != null && compte.trim().isNotEmpty) {
      return _parCompte[normaliserNumero(compte)];
    }
    if (_parCompte.isEmpty) return null;
    return _parCompte['400'] ??
        (_parCompte.values.toList()
              ..sort((a, b) => b.recuLe.compareTo(a.recuLe)))
            .first;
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
    demandesBlocage.removeWhere(
        (d) => d.numero == demande.numero && d.compte == demande.compte);
    demandesBlocage.add(demande);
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
