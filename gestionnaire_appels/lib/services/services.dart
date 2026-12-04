import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;

import '../models/modeles.dart';
import '../repositories/repositories.dart';
import 'etat_appels.dart';
import 'exportateur_mcp.dart';
import 'gestionnaire_appels.dart';
import 'moteur_regles.dart';
import 'sip/sip_service.dart';
import 'sip/sip_service_ua.dart';

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../repositories/calendrier_telephone.dart';

/// =====================================================================
///  Services — un seul exemplaire de chaque service pour toute l'appli
///  (injection de dépendances « à la main »).
///
///  Les écrans font : Services.contacts, Services.etat, …
///  Pour développer sans serveur : remplacer SipServiceUa() par
///  SipServiceFaux() ici, et rien d'autre.
/// =====================================================================
class Services {
  Services._();

  static final SipServiceUa sipUa = SipServiceUa();
  static final SipService sip = sipUa;

  static final ContactRepository contacts = ContactRepositoryMemoire();

  static final RegleRepository regles = RegleRepositoryMemoire([
    MoteurDeRegles.regleNumerosIndesirables(),
    MoteurDeRegles.regleVacances,
    MoteurDeRegles.regleEnRendezVous,
    MoteurDeRegles.regleHorsHoraires(),
  ]);

  /// Android : le vrai agenda du téléphone. Chrome : agenda en mémoire.
  static final CalendrierRepository calendrier = kIsWeb
      ? CalendrierRepositoryMemoire()
      : CalendrierRepositoryTelephone();
  static final JournalRepository journal = JournalRepositoryMemoire();

  static final MessageRepository messages = MessageRepositoryMemoire();

  static final GestionnaireAppels gestionnaire = GestionnaireAppels(
    sip: sip,
    contacts: contacts,
    regles: regles,
    calendrier: calendrier,
    journal: journal,
    messages: messages,
    // Anti-harcèlement : seuil fixé à 3 (décision d'équipe, 30/11/2026).
    // Au 4ᵉ appel sans réponse en 30 min → messagerie + blocage 2 h.
    // 3 plutôt que 10 (valeur par défaut du moteur) : on peut le montrer
    // en démo sans appeler 11 fois.
    moteur: const MoteurDeRegles(seuilHarcelement: 3),
    // Le moteur décide avec l'heure simulée (mode démo), voir plus bas.
    horloge: maintenant,
  );

  // MCP : envoie journal, contacts et messages au serveur MCP (s'il tourne)
  // sur http://<serveur SIP>:8090. Sans serveur MCP, l'appli marche pareil.
  static final ExportateurMcp exportateurMcp = ExportateurMcp(
    journal: journal,
    contacts: contacts,
    messages: messages,
    connexion: sip.etatConnexion,
    compte: () => sipUa.compte?.utilisateur ?? compteParDefaut.utilisateur,
    hote: () => sipUa.compte?.serveur ?? compteParDefaut.serveur,
  );

  /// État affiché par l'interface (appel qui sonne, appel en cours…).
  static late final EtatAppels etat;

  /// À appeler une fois au démarrage (main.dart).
  static void initialiser() {
    gestionnaire.demarrer();
    etat = EtatAppels(gestionnaire, sip);
    // Connexion automatique au démarrage avec le compte par défaut
    // (modifiable ensuite avec le bouton rond en haut à droite).
    sip.connecter(compteParDefaut);
    // MCP : démarre l'envoi des données au serveur MCP.
    exportateurMcp.demarrer();

    // Agenda : lecture au démarrage, puis toutes les minutes.
    rafraichirAgenda();
    Timer.periodic(const Duration(minutes: 1), (_) => rafraichirAgenda());
  }

  /// Tests de widgets : l'état de l'interface seulement, sans connexion
  /// SIP, sans MCP et sans minuteur (à la place de [initialiser]).
  @visibleForTesting
  static void initialiserPourTests() => etat = EtatAppels(gestionnaire, sip);

  /// Relit l'agenda du téléphone. Dans Chrome, ne fait rien.
  static Future<void> rafraichirAgenda() async {
    final agenda = calendrier;
    if (agenda is CalendrierRepositoryTelephone) await agenda.charger();
  }

  /// Compte de test par défaut (serveur Asterisk local).
  static const compteParDefaut = CompteSip(
    serveur: '127.0.0.1',
    utilisateur: '400',
    motDePasse: '400',
    nomAffiche: 'Appli Flutter',
  );

  /// Contact correspondant à un numéro (null si inconnu).
  static Contact? contactDe(String numero) =>
      gestionnaire.moteur.trouverContact(numero, contacts.tous);

  // ------------------------------------------------------------------
  //  Ne pas déranger = une règle utilisateur « tous → messagerie ».
  //  Les favoris passent quand même (règle système, testée avant).
  // ------------------------------------------------------------------

  static const idNePasDeranger = 'ne-pas-deranger';

  static bool nePasDerangerActif(List<Regle> liste) =>
      liste.any((r) => r.id == idNePasDeranger && r.active);

  static Future<void> definirNePasDeranger(bool actif) {
    if (!actif) return regles.supprimer(idNePasDeranger);
    return regles.enregistrer(
      const Regle(
        id: idNePasDeranger,
        nom: 'Ne pas déranger',
        priorite: 100,
        condition: ConditionRegle(),
        action: ActionRegle(type: TypeAction.messagerie),
      ),
    );
  }

  // ------------------------------------------------------------------
  //  Renvoi vers un collègue = une règle utilisateur « tous → 500 ».
  //  L'appli répond 302 avec « Contact: <sip:500@serveur> » et Asterisk
  //  fait sonner le 500. Priorité 1 : testée avant « Hors horaires » (20)
  //  et « Ne pas déranger » (100), car le moteur commence par la plus petite.
  // ------------------------------------------------------------------

  static const idRenvoiCollegue = 'renvoi-collegue';
  static const numeroCollegue = '500';

  static bool renvoiCollegueActif(List<Regle> liste) =>
      liste.any((r) => r.id == idRenvoiCollegue && r.active);

  static Future<void> definirRenvoiCollegue(bool actif) {
    if (!actif) return regles.supprimer(idRenvoiCollegue);
    return regles.enregistrer(const Regle(
      id: idRenvoiCollegue,
      nom: 'Renvoi vers le collègue ($numeroCollegue)',
      priorite: 1,
      condition: ConditionRegle(),
      action: ActionRegle(type: TypeAction.rediriger, cible: numeroCollegue),
    ));
  }

  // ------------------------------------------------------------------
  //  Mode démo : simuler l'heure.
  //  On garde un DÉCALAGE par rapport à l'heure réelle : l'heure simulée
  //  continue donc d'avancer normalement (19:00, 19:01…).
  //  Seul le moteur de règles l'utilise (plages horaires, jours,
  //  rendez-vous) ; le journal garde l'heure réelle des appels.
  // ------------------------------------------------------------------

  /// Décalage appliqué à l'heure réelle (null = heure réelle).
  static final decalageHeure = ValueNotifier<Duration?>(null);

  /// Heure vue par le moteur de règles (réelle ou simulée).
  static DateTime maintenant() =>
      DateTime.now().add(decalageHeure.value ?? Duration.zero);

  /// Fait comme s'il était [heure] le [jour] (1 = lundi … 7 = dimanche)
  /// de la semaine en cours. [jour] null = aujourd'hui.
  static void simulerHeure(Heure heure, {int? jour}) {
    final reel = DateTime.now();
    final date = reel.add(Duration(days: (jour ?? reel.weekday) - reel.weekday));
    final cible =
        DateTime(date.year, date.month, date.day, heure.heures, heure.minutes);
    decalageHeure.value = cible.difference(reel);
  }

  /// Revenir à l'heure réelle.
  static void heureReelle() => decalageHeure.value = null;

  // ------------------------------------------------------------------
  //  Mode démo : rendez-vous et vacances.
  //  Crée un événement « en cours » (d'après Services.maintenant(), donc
  //  aussi en heure simulée) dans l'agenda de l'appli. Marche dans Chrome
  //  (agenda en mémoire) comme sur Android (événement local, gardé à
  //  chaque relecture de l'agenda du téléphone).
  //  Les ids commencent par « demo- » : effacerDemo() les retrouve.
  // ------------------------------------------------------------------

  static const prefixeDemo = 'demo-';

  /// Réunion occupée en cours : commencée il y a 15 min, finit à l'heure
  /// « ronde » (quart d'heure) qui suit maintenant + 45 min.
  /// Exemple : à 14:07 → de 13:52 à 15:00. Le 500 y participe.
  static EvenementCalendrier rendezVousDemo(DateTime maintenant) {
    final d = maintenant.subtract(const Duration(minutes: 15));
    final f = maintenant.add(const Duration(minutes: 45));
    return EvenementCalendrier(
      id: '${prefixeDemo}rendez-vous',
      titre: 'Réunion (démo)',
      debut: DateTime(d.year, d.month, d.day, d.hour, d.minute),
      fin: DateTime(f.year, f.month, f.day, f.hour, (f.minute / 15).ceil() * 15),
      occupe: true,
      participants: const {'500'},
    );
  }

  /// Vacances en cours : d'hier minuit à dans 7 jours minuit
  /// (le SMS annonce alors « de retour le » jour J + 7).
  static EvenementCalendrier vacancesDemo(DateTime maintenant) {
    return EvenementCalendrier(
      id: '${prefixeDemo}vacances',
      titre: 'Vacances',
      debut: DateTime(maintenant.year, maintenant.month, maintenant.day - 1),
      fin: DateTime(maintenant.year, maintenant.month, maintenant.day + 7),
      occupe: false,
    );
  }

  /// Ajoute (ou remplace) le rendez-vous de démo.
  static Future<EvenementCalendrier> creerRendezVousDemo() async {
    final e = rendezVousDemo(maintenant());
    await calendrier.enregistrer(e);
    return e;
  }

  /// Ajoute (ou remplace) les vacances de démo.
  static Future<EvenementCalendrier> creerVacancesDemo() async {
    final e = vacancesDemo(maintenant());
    await calendrier.enregistrer(e);
    return e;
  }

  /// Supprime tous les événements de démo. Renvoie leur nombre.
  static Future<int> effacerDemo() async {
    final ids = [
      for (final e in calendrier.tous)
        if (e.id.startsWith(prefixeDemo)) e.id,
    ];
    for (final id in ids) {
      await calendrier.supprimer(id);
    }
    return ids.length;
  }
}
