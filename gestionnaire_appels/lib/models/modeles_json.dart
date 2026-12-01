/// =====================================================================
///  Conversion JSON des modèles échangés avec le serveur MCP.
///
///  Fichier SÉPARÉ de modeles.dart pour ne pas toucher au contrat commun.
///  Dart pur (aucun import Flutter) : il est utilisé à la fois par
///  l'appli (envoi) et par le serveur MCP (réception), qui l'importe
///  directement depuis ce dossier.
/// =====================================================================
library;

import 'modeles.dart';

// ---------------------------------------------------------------------
//  Appel (une ligne du journal)
// ---------------------------------------------------------------------

extension AppelJson on Appel {
  Map<String, Object?> toJson() => {
        'id': id,
        'sens': sens.name,
        'numero': numero,
        'nomContact': nomContact,
        'debut': debut.toIso8601String(),
        'dureeSecondes': duree.inSeconds,
        'issue': issue.name,
        'regleAppliquee': regleAppliquee,
      };
}

Appel appelDepuisJson(Map<String, Object?> j) => Appel(
      id: j['id'] as String,
      sens: SensAppel.values.byName(j['sens'] as String),
      numero: j['numero'] as String,
      nomContact: j['nomContact'] as String?,
      debut: DateTime.parse(j['debut'] as String),
      duree: Duration(seconds: (j['dureeSecondes'] as num?)?.toInt() ?? 0),
      issue: IssueAppel.values.byName(j['issue'] as String),
      regleAppliquee: j['regleAppliquee'] as String?,
    );

// ---------------------------------------------------------------------
//  Contact
// ---------------------------------------------------------------------

extension ContactJson on Contact {
  Map<String, Object?> toJson() => {
        'id': id,
        'nom': nom,
        'numero': numero,
        'groupes': [for (final g in groupes) g.name],
      };
}

Contact contactDepuisJson(Map<String, Object?> j) => Contact(
      id: j['id'] as String,
      nom: j['nom'] as String,
      numero: j['numero'] as String,
      groupes: {
        for (final g in (j['groupes'] as List? ?? const []))
          GroupeContact.values.byName(g as String),
      },
    );

// ---------------------------------------------------------------------
//  Message reçu (MESSAGE SIP)
// ---------------------------------------------------------------------

extension MessageRecuJson on MessageRecu {
  Map<String, Object?> toJson() => {
        'id': id,
        'numero': numero,
        'nomAffiche': nomAffiche,
        'texte': texte,
        'recuLe': recuLe.toIso8601String(),
        'lu': lu,
      };
}

MessageRecu messageDepuisJson(Map<String, Object?> j) => MessageRecu(
      id: j['id'] as String,
      numero: j['numero'] as String,
      nomAffiche: j['nomAffiche'] as String?,
      texte: j['texte'] as String,
      recuLe: DateTime.parse(j['recuLe'] as String),
      lu: j['lu'] as bool? ?? false,
    );
