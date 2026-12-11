import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestionnaire_appels/models/modeles.dart';
import 'package:gestionnaire_appels/repositories/repositories.dart';
import 'package:gestionnaire_appels/services/gestionnaire_appels.dart';
import 'package:gestionnaire_appels/services/moteur_regles.dart';
import 'package:gestionnaire_appels/services/services.dart';
import 'package:gestionnaire_appels/services/sip/sip_service.dart';

/// =====================================================================
///  Démo F2 (oral Langages à scripts) : un SMS raté ne doit pas
///  empêcher d'appliquer la décision.
///
///  Lancer : flutter test test/gestionnaire_appels_test.dart
/// =====================================================================

/// Un faux SipService, comme un mannequin de crash-test.
/// Il ne parle à aucun serveur :
///  - son envoi de SMS échoue toujours (on simule un réseau coupé) ;
///  - il note dans des listes (des « carnets ») ce qu'on lui demande.
class FauxSip implements SipService {
  final renvois = <String>[]; // carnet : vers où on a redirigé
  final rejets = <String>[]; // carnet : quels appels on a rejetés

  final _appels = StreamController<AppelEntrant>.broadcast();

  /// Fait « arriver » un appel, comme le ferait Asterisk.
  void simulerAppel(AppelEntrant appel) => _appels.add(appel);

  @override
  Future<void> envoyerMessage(String numero, String texte) async =>
      throw Exception('réseau coupé');

  @override
  Future<void> rediriger(String idAppel, String cible) async =>
      renvois.add(cible);

  @override
  Future<void> rejeter(String idAppel, {int code = 603, String? raison}) async =>
      rejets.add(idAppel);

  @override
  Stream<AppelEntrant> get appelsEntrants => _appels.stream;

  @override
  CompteSip? get compte => const CompteSip(
      serveur: '127.0.0.1', utilisateur: '400', motDePasse: 'test');

  // --- Le reste de l'interface : pas utilisé par ce test ---
  @override
  Stream<EtatConnexion> get etatConnexion => const Stream.empty();
  @override
  Stream<EtatAppel> get etatAppels => const Stream.empty();
  @override
  Stream<MessageRecu> get messagesRecus => const Stream.empty();
  @override
  Future<void> connecter(CompteSip compte) async {}
  @override
  Future<void> deconnecter() async {}
  @override
  Future<String> appeler(String numero) async => 'sortant';
  @override
  Future<void> decrocher(String idAppel) async {}
  @override
  Future<void> raccrocher(String idAppel) async {}
}

void main() {
  test('SMS en échec : l\'appel part quand même en messagerie', () async {
    // 1) Préparer : on est en rendez-vous, avec la vraie règle de la démo
    //    (« en rendez-vous → messagerie + SMS disponible à {fin} »).
    final maintenant = DateTime(2026, 12, 14, 14, 0);
    final sip = FauxSip();
    final gestionnaire = GestionnaireAppels(
      sip: sip,
      contacts: ContactRepositoryMemoire(),
      regles: RegleRepositoryMemoire([MoteurDeRegles.regleEnRendezVous]),
      calendrier:
          CalendrierRepositoryMemoire([Services.rendezVousDemo(maintenant)]),
      journal: JournalRepositoryMemoire(),
      horloge: () => maintenant,
    );
    gestionnaire.demarrer();

    // 2) Déclencher : le 500 appelle.
    sip.simulerAppel(
      AppelEntrant(idAppel: 'appel-1', numero: '500', recuLe: maintenant),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));

    // 3) Vérifier : malgré le SMS raté, l'appel est renvoyé vers la messagerie.
    expect(sip.renvois, ['vm400']);

    await gestionnaire.arreter();
  });
}
