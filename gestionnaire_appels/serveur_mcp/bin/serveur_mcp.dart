/// =====================================================================
///  Point d'entrée du serveur MCP du gestionnaire d'appels.
///
///  Claude Desktop lance ce programme et dialogue avec lui par
///  l'entrée / la sortie standard (protocole MCP). En parallèle, le
///  programme écoute l'appli sur http://127.0.0.1:8090.
///
///  Compiler :  dart compile exe bin/serveur_mcp.dart -o serveur_mcp.exe
///  Port HTTP : variable d'environnement MCP_PORT_HTTP (8090 par défaut)
/// =====================================================================
library;

import 'dart:io' as io;

import 'package:dart_mcp/stdio.dart';

import '../src/donnees.dart';
import '../src/recepteur_http.dart';
import '../src/serveur.dart';

Future<void> main() async {
  final port =
      int.tryParse(io.Platform.environment['MCP_PORT_HTTP'] ?? '') ?? 8090;

  final donnees = Donnees();
  await demarrerRecepteurHttp(donnees, port: port);

  ServeurGestionnaireAppels(
    stdioChannel(input: io.stdin, output: io.stdout),
    donnees: donnees,
  );
  tracer('Serveur MCP prêt (5 outils).');
}
