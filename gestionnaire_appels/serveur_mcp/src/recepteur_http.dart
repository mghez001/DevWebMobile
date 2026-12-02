/// =====================================================================
///  Petit serveur HTTP qui reçoit l'état envoyé par l'appli.
///
///   POST /etat              ← l'appli envoie journal + contacts + messages
///   GET  /                  → résumé (pratique pour vérifier dans Chrome)
///   GET  /demandes-blocage  → demandes de blocage faites par l'IA
///                             (le futur « canal retour » : l'appli pourra
///                             venir les lire ici)
///
///  ⚠️ Rien n'est écrit sur la sortie standard : elle est réservée au
///  protocole MCP (dialogue avec Claude Desktop). Les traces vont sur
///  stderr.
/// =====================================================================
library;

import 'dart:convert';
import 'dart:io';

import 'donnees.dart';

void tracer(String message) => stderr.writeln('[serveur_mcp] $message');

/// Démarre l'écoute HTTP. Ne lève jamais d'exception : si le port est
/// déjà pris, le serveur MCP fonctionne quand même (sans données).
Future<HttpServer?> demarrerRecepteurHttp(Donnees donnees,
    {int port = 8090}) async {
  try {
    // Uniquement en local : ni le réseau, ni internet ne peuvent écrire ici.
    // (L'émulateur Android atteint ce port via 10.0.2.2.)
    final serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    tracer('Réception des données de l\'appli sur http://127.0.0.1:$port');
    serveur.listen((requete) => _traiter(requete, donnees));
    return serveur;
  } catch (e) {
    tracer('Impossible d\'écouter sur le port $port ($e). '
        'Les outils MCP répondront sans données.');
    return null;
  }
}

Future<void> _traiter(HttpRequest requete, Donnees donnees) async {
  final reponse = requete.response;
  // L'appli tourne dans Chrome sur une autre origine (localhost:XXXX) :
  // on autorise explicitement ces requêtes (CORS).
  reponse.headers
    ..set('Access-Control-Allow-Origin', '*')
    ..set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
    ..set('Access-Control-Allow-Headers', 'Content-Type')
    ..set('Access-Control-Allow-Private-Network', 'true');

  try {
    switch ((requete.method, requete.uri.path)) {
      case ('OPTIONS', _):
        reponse.statusCode = HttpStatus.noContent;

      case ('POST', '/etat'):
        final corps = await utf8.decoder.bind(requete).join();
        final json = (jsonDecode(corps) as Map).cast<String, Object?>();
        donnees.mettreAJour(json);
        reponse.statusCode = HttpStatus.noContent;

      case ('GET', '/demandes-blocage'):
        _json(reponse, [for (final d in donnees.demandesBlocage) d.toJson()]);

      case ('GET', '/'):
        _json(reponse, {
          'serveur': 'serveur_mcp du gestionnaire d\'appels',
          'comptes': {
            for (final c in donnees.comptes)
              c: {
                'appels': donnees.etat(c)!.journal.length,
                'contacts': donnees.etat(c)!.contacts.length,
                'messages': donnees.etat(c)!.messages.length,
                'recuLe': donnees.etat(c)!.recuLe.toIso8601String(),
              },
          },
          'demandesBlocage': donnees.demandesBlocage.length,
        });

      default:
        reponse.statusCode = HttpStatus.notFound;
    }
  } catch (e) {
    tracer('Requête ${requete.method} ${requete.uri.path} refusée : $e');
    reponse.statusCode = HttpStatus.badRequest;
  }
  await reponse.close();
}

void _json(HttpResponse reponse, Object? valeur) {
  reponse.headers.contentType = ContentType.json;
  reponse.write(const JsonEncoder.withIndent('  ').convert(valeur));
}
