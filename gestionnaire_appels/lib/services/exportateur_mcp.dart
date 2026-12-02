import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;

import '../models/modeles.dart';
import '../models/modeles_json.dart';
import '../repositories/repositories.dart';

/// =====================================================================
///  ExportateurMcp — envoie l'état de l'appli au serveur MCP.
///
///  À chaque changement du journal, des contacts ou des messages, l'appli
///  envoie TOUT son état (POST `http://serveur:8090/etat`). Le serveur
///  MCP le garde en mémoire et le donne à l'IA (Claude Desktop) via ses
///  outils. Envoyer tout l'état à chaque fois est simple et sans risque
///  de doublon : le journal tient en quelques kilo-octets.
///
///  Chaque onglet envoie son propre identifiant ([instance]) : le serveur
///  range les données par onglet. Un onglet qui démarre en 400 puis passe
///  en 500 n'écrase donc plus le journal du vrai onglet 400.
///
///  On n'envoie que lorsque le compte SIP est connecté, et tout de suite
///  après chaque (re)connexion : un changement de compte est visible
///  immédiatement par le serveur.
///
///  Si le serveur MCP n'est pas lancé, l'appli fonctionne normalement :
///  l'exportateur réessaie en silence toutes les 2 secondes.
/// =====================================================================
class ExportateurMcp {
  ExportateurMcp({
    required this.journal,
    required this.contacts,
    required this.messages,
    required this.connexion,
    required this.compte,
    required this.hote,
    this.port = 8090,
  });

  final JournalRepository journal;
  final ContactRepository contacts;
  final MessageRepository messages;

  /// État de la connexion SIP : on n'envoie qu'une fois connecté.
  final Stream<EtatConnexion> connexion;

  /// Compte SIP de cet onglet (« 400 », « 500 »…).
  final String Function() compte;

  /// Machine du serveur MCP : la même que le serveur SIP
  /// (127.0.0.1 dans Chrome, 10.0.2.2 depuis l'émulateur Android).
  final String Function() hote;
  final int port;

  /// Renvoi complet périodique : si Claude Desktop a redémarré le serveur
  /// MCP (qui a alors tout oublié), il retrouve les données. Le serveur
  /// oublie un onglet qui n'a rien envoyé depuis 3 minutes.
  static const renvoiPeriodique = Duration(seconds: 30);

  /// Identifiant de cet onglet (ou de cette instance de l'appli).
  final String instance =
      '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';

  final List<StreamSubscription<dynamic>> _abonnements = [];
  Timer? _minuteur;
  bool _connecte = false;
  bool _aEnvoyer = true;
  bool _envoiEnCours = false;
  bool _injoignableSignale = false;
  DateTime _dernierEnvoi = DateTime.fromMillisecondsSinceEpoch(0);

  void demarrer() {
    for (final Stream<Object?> flux in [
      journal.surveiller(),
      contacts.surveiller(),
      messages.surveiller(),
    ]) {
      _abonnements.add(flux.listen((_) => _aEnvoyer = true));
    }
    _abonnements.add(connexion.listen((etat) {
      _connecte = etat == EtatConnexion.connecte;
      if (_connecte) {
        // Nouveau compte (ou reconnexion) : on prévient le serveur tout de suite.
        _aEnvoyer = true;
        _envoyer();
      }
    }));
    _minuteur = Timer.periodic(const Duration(seconds: 2), (_) {
      // Mesuré en temps réel et non en nombre de tics : Chrome ralentit
      // les minuteurs des onglets en arrière-plan.
      if (DateTime.now().difference(_dernierEnvoi) >= renvoiPeriodique) {
        _aEnvoyer = true;
      }
      _envoyer();
    });
  }

  Future<void> _envoyer() async {
    if (!_connecte || !_aEnvoyer || _envoiEnCours) return;
    _envoiEnCours = true;
    final adresse = Uri.parse('http://${hote()}:$port/etat');
    try {
      final corps = jsonEncode({
        'instance': instance,
        'compte': compte(),
        'envoyeLe': DateTime.now().toIso8601String(),
        'journal': [for (final a in journal.tous) a.toJson()],
        'contacts': [for (final c in contacts.tous) c.toJson()],
        'messages': [for (final m in messages.tous) m.toJson()],
      });
      final reponse = await http
          .post(
            adresse,
            headers: {'Content-Type': 'application/json'},
            body: corps,
          )
          .timeout(const Duration(seconds: 3));
      if (reponse.statusCode >= 200 && reponse.statusCode < 300) {
        _aEnvoyer = false;
        _dernierEnvoi = DateTime.now();
        if (_injoignableSignale) {
          debugPrint('[MCP] Serveur MCP joignable à nouveau ($adresse).');
          _injoignableSignale = false;
        }
      }
    } catch (_) {
      if (!_injoignableSignale) {
        debugPrint('[MCP] Serveur MCP injoignable ($adresse) : '
            "l'appli continue normalement et réessaiera.");
        _injoignableSignale = true;
      }
    } finally {
      _envoiEnCours = false;
    }
  }

  void arreter() {
    _minuteur?.cancel();
    for (final a in _abonnements) {
      a.cancel();
    }
  }
}
