import 'package:flutter_test/flutter_test.dart';

/// =====================================================================
///  Démo F3 (oral Langages à scripts) : le micro ouvert deux fois.
///
///  On ne peut pas ouvrir un vrai micro dans `flutter test`. On reproduit
///  donc les lignes de `_ouvrirMicro()` (lib/services/sip/sip_service_ua.dart)
///  avec un faux navigateur qui met 100 ms à donner le micro, comme
///  getUserMedia qui attend l'autorisation du navigateur.
///
///  Lancer : flutter test test/demo_f3_micro_test.dart
///    - version actuelle → ROUGE (micro ouvert 2 fois)
///    - commenter la version actuelle, décommenter le correctif → VERT
/// =====================================================================

/// Faux `navigator.mediaDevices` : compte les ouvertures du micro.
class FauxNavigateur {
  int ouvertures = 0;

  Future<String> getUserMedia() async {
    ouvertures++;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return 'micro n°$ouvertures';
  }
}

class Micro {
  Micro(this.navigateur);
  final FauxNavigateur navigateur;

  // ---- Version Fausse ----
  String? _micro;
  Future<String> ouvrir() async {
    return _micro ??= await navigateur.getUserMedia();
  }

  // ---- Correctif : on garde le Future, pas son résultat ----
  // Future<String>? _microEnCours;
  // Future<String> ouvrir() => _microEnCours ??= navigateur.getUserMedia();
}

void main() {
  test('deux appels en même temps : le micro est ouvert une seule fois',
      () async {
    final navigateur = FauxNavigateur();
    final micro = Micro(navigateur);

    // Deux appels arrivent presque en même temps : aucun await entre les deux.
    final resultats = await Future.wait([micro.ouvrir(), micro.ouvrir()]);

    expect(
      navigateur.ouvertures,
      1,
      reason: 'le micro a été ouvert ${navigateur.ouvertures} fois',
    );
    expect(resultats[0], resultats[1]);
  });
}
