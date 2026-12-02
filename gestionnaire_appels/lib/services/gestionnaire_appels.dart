import 'dart:async';

import '../models/modeles.dart';
import '../repositories/repositories.dart';
import 'moteur_regles.dart';
import 'sip/sip_service.dart';

/// =====================================================================
///  GestionnaireAppels — l'orchestrateur (le « cerveau »).
///
///  1. écoute les appels entrants du SipService
///  2. construit le ContexteDecision (contacts, règles, calendrier, journal)
///  3. demande la décision au MoteurDeRegles
///  4. l'exécute via le SipService (sonner / rejeter / rediriger / messagerie)
///  5. écrit le résultat dans le journal
///
///  Le FRONT passe par cette classe (jamais directement par sip_ua).
/// =====================================================================
class GestionnaireAppels {
  GestionnaireAppels({
    required this.sip,
    required this.contacts,
    required this.regles,
    required this.calendrier,
    required this.journal,
    MessageRepository? messages,
    this.moteur = const MoteurDeRegles(),
    this.cibleMessagerieParDefaut = 'vm400',
    this.sonnerieParDefaut = const Duration(seconds: 20),
    DateTime Function()? horloge,
  })  : messages = messages ?? MessageRepositoryMemoire(),
        _horloge = horloge ?? DateTime.now;

  final SipService sip;
  final ContactRepository contacts;
  final RegleRepository regles;
  final CalendrierRepository calendrier;
  final JournalRepository journal;

  /// Messages texte reçus (onglet « Messages »).
  final MessageRepository messages;
  final MoteurDeRegles moteur;

  /// Durée de sonnerie quand la règle ne précise rien : passé ce délai
  /// sans réponse, l'appli envoie l'appel sur la messagerie (302).
  /// C'est l'appli qui décide : le Dial d'Asterisk (60 s) n'est qu'un filet.
  final Duration sonnerieParDefaut;

  /// Messagerie utilisée tant qu'aucun compte SIP n'est connu.
  final String cibleMessagerieParDefaut;

  /// Extension Asterisk de la messagerie vocale du compte connecté
  /// (« vm » + numéro, ex. vm500 ; dialplan : _vm[45]XX → VoiceMail).
  String get cibleMessagerie {
    final numero = sip.compte?.utilisateur ?? '';
    return numero.isEmpty ? cibleMessagerieParDefaut : 'vm$numero';
  }

  /// Injectable pour les tests (simuler « 23h un dimanche »…).
  final DateTime Function() _horloge;

  final _aSonner = StreamController<AppelEntrant>.broadcast();
  final _decisions = StreamController<(AppelEntrant, Decision)>.broadcast();
  final _nouveauxMessages = StreamController<MessageRecu>.broadcast();

  /// Appels qui ont sonné et attendent une réponse : id → (appel, décision).
  final Map<String, (AppelEntrant, Decision)> _enAttente = {};
  final Set<String> _decroches = {};
  final Map<String, DateTime> _debutCommunication = {};
  final Map<String, Timer> _minuteurs = {};

  /// Appels sortants en cours : id → (numéro, début).
  final Map<String, (String, DateTime)> _sortants = {};
  final Map<String, DateTime> _bloquesJusqua = {};

  StreamSubscription<AppelEntrant>? _abonnementAppels;
  StreamSubscription<EtatAppel>? _abonnementEtats;
  StreamSubscription<MessageRecu>? _abonnementMessages;

  // ------------------------------------------------------------------
  //  API pour le front
  // ------------------------------------------------------------------

  /// Appels à afficher sur l'écran d'appel (la décision était « sonner »).
  Stream<AppelEntrant> get appelsASonner => _aSonner.stream;

  /// Toutes les décisions prises (utile pour déboguer / afficher un toast).
  Stream<(AppelEntrant, Decision)> get decisions => _decisions.stream;

  /// Chaque message reçu, une fois enregistré (pour afficher un toast).
  Stream<MessageRecu> get nouveauxMessages => _nouveauxMessages.stream;

  void demarrer() {
    _abonnementAppels = sip.appelsEntrants.listen(_traiterAppel);
    _abonnementEtats = sip.etatAppels.listen(_suivreEtat);
    _abonnementMessages = sip.messagesRecus.listen((message) async {
      await messages.ajouter(message);
      _nouveauxMessages.add(message);
    });
  }

  Future<void> arreter() async {
    await _abonnementAppels?.cancel();
    await _abonnementEtats?.cancel();
    await _abonnementMessages?.cancel();
    for (final m in _minuteurs.values) {
      m.cancel();
    }
    _minuteurs.clear();
  }

  /// Appel sortant (il sera ajouté au journal à la fin de l'appel).
  Future<String> appeler(String numero) async {
    final id = await sip.appeler(numero);
    // Heure réelle, comme les appels entrants (AppelEntrant.recuLe) :
    // le journal ne doit pas afficher l'heure simulée du mode démo.
    _sortants[id] = (normaliserNumero(numero), DateTime.now());
    return id;
  }
  Future<void> decrocher(String idAppel) => sip.decrocher(idAppel);
  Future<void> raccrocher(String idAppel) => sip.raccrocher(idAppel);

  /// Rejet manuel (bouton « Rejeter » de l'écran d'appel).
  Future<void> rejeter(String idAppel) async {
    final enAttente = _enAttente.remove(idAppel);
    _annulerMinuteur(idAppel);
    await sip.rejeter(idAppel);
    if (enAttente != null) {
      await _journaliser(enAttente.$1, IssueAppel.rejete, 'Rejet manuel');
    }
  }

  /// Rejet manuel avec message (volet « Répondre par message »).
  Future<void> rejeterAvecMessage(String idAppel, String texte) async {
    final enAttente = _enAttente.remove(idAppel);
    _annulerMinuteur(idAppel);
    try {
      if (enAttente != null) {
        await sip.envoyerMessage(enAttente.$1.numero, texte);
      }
    } finally {
      // Même si l'envoi échoue, l'appel doit être terminé.
      await sip.rejeter(idAppel, code: 486, raison: 'Occupé');
    }
    if (enAttente != null) {
      await _journaliser(
          enAttente.$1, IssueAppel.rejete, 'Message rapide : $texte');
    }
  }

  // ------------------------------------------------------------------
  //  Traitement d'un appel entrant
  // ------------------------------------------------------------------

  Future<void> _traiterAppel(AppelEntrant appel) async {
    // ignore: avoid_print
    print('[GA] Gestionnaire : appel entrant reçu $appel');
    try {
      await _traiterAppelSansGarde(appel);
    } catch (e, pile) {
      // ignore: avoid_print
      print('[GA] ERREUR pendant le traitement de $appel : $e\n$pile');
    }
  }

  Future<void> _traiterAppelSansGarde(AppelEntrant appel) async {
    final maintenant = _horloge();
    final ctx = ContexteDecision(
      contacts: contacts.tous,
      regles: regles.tous,
      evenements: calendrier.tous,
      historique: journal.tous,
      maintenant: maintenant,
      dejaEnLigne: _decroches.isNotEmpty,
      bloquesJusqua: Map.unmodifiable(_bloquesJusqua),
    );
    final decision = moteur.decider(appel, ctx);
    // ignore: avoid_print
    print('[GA] Décision : $decision');
    _decisions.add((appel, decision));
    await _executer(appel, decision, maintenant);
  }

  Future<void> _executer(
      AppelEntrant appel, Decision decision, DateTime maintenant) async {
    final action = decision.action;

    if (action.bloquerPendant != null) {
      _bloquesJusqua[appel.numero] = maintenant.add(action.bloquerPendant!);
    }

    if (action.envoyerMessageSip && action.messageTexte != null) {
      await sip.envoyerMessage(appel.numero, action.messageTexte!);
    }

    switch (action.type) {
      case TypeAction.sonner:
        _enAttente[appel.idAppel] = (appel, decision);
        _aSonner.add(appel);
        // « Sonner X secondes, puis… » (renvoi sur non-réponse).
        // Sans précision dans la règle : sonnerieParDefaut, puis messagerie.
        final delai = action.sonnerPendant ?? sonnerieParDefaut;
        final ensuite =
            action.ensuite ?? const ActionRegle(type: TypeAction.messagerie);
        final explication = identical(decision, Decision.parDefaut)
            ? 'Pas de réponse en ${delai.inSeconds} s'
            : '${decision.explication} (sans réponse)';
        _minuteurs[appel.idAppel] = Timer(delai, () {
          if (_decroches.contains(appel.idAppel)) return;
          _enAttente.remove(appel.idAppel);
          _executer(
            appel,
            Decision(
              action: ensuite,
              regle: decision.regle,
              explication: explication,
            ),
            _horloge(),
          );
        });

      case TypeAction.rejeter:
        await sip.rejeter(appel.idAppel,
            code: action.codeSip, raison: action.messageTexte);
        await _journaliser(appel, IssueAppel.rejete, decision.explication);

      case TypeAction.rediriger:
        final cible = action.cible;
        if (cible == null) {
          // Règle mal configurée : on laisse sonner plutôt que de perdre l'appel.
          _enAttente[appel.idAppel] = (appel, decision);
          _aSonner.add(appel);
          return;
        }
        await sip.rediriger(appel.idAppel, cible);
        await _journaliser(appel, IssueAppel.redirige, decision.explication);

      case TypeAction.messagerie:
        await sip.rediriger(appel.idAppel, action.cible ?? cibleMessagerie);
        await _journaliser(appel, IssueAppel.messagerie, decision.explication);
    }
  }

  // ------------------------------------------------------------------
  //  Suivi des appels qui ont sonné (répondu / manqué)
  // ------------------------------------------------------------------

  Future<void> _suivreEtat(EtatAppel etat) async {
    final id = etat.idAppel;
    switch (etat.statut) {
      case StatutAppel.sonne:
        break;
      case StatutAppel.enCours:
        _decroches.add(id);
        _debutCommunication[id] = _horloge();
        _annulerMinuteur(id);
      case StatutAppel.termine:
      case StatutAppel.echec:
        _annulerMinuteur(id);
        final repondu = _decroches.remove(id);
        final debut = _debutCommunication.remove(id);
        final duree =
            debut == null ? Duration.zero : _horloge().difference(debut);

        // Appel entrant qui a sonné → répondu ou manqué.
        final enAttente = _enAttente.remove(id);
        if (enAttente != null) {
          final decision = enAttente.$2;
          await _journaliser(
            enAttente.$1,
            repondu ? IssueAppel.repondu : IssueAppel.manque,
            // Explication du moteur (ex. « Favori (Maman) : sonne toujours »),
            // sauf pour la sonnerie par défaut qui n'apporte rien.
            identical(decision, Decision.parDefaut) ? null : decision.explication,
            duree: duree,
          );
        }

        // Appel sortant terminé.
        final sortant = _sortants.remove(id);
        if (sortant != null) {
          await journal.ajouter(Appel(
            id: id,
            sens: SensAppel.sortant,
            numero: sortant.$1,
            nomContact: moteur.trouverContact(sortant.$1, contacts.tous)?.nom,
            debut: sortant.$2,
            duree: duree,
            issue: IssueAppel.emis,
          ));
        }
    }
  }

  void _annulerMinuteur(String idAppel) {
    _minuteurs.remove(idAppel)?.cancel();
  }

  Future<void> _journaliser(
      AppelEntrant appel, IssueAppel issue, String? regle,
      {Duration duree = Duration.zero}) {
    final contact = moteur.trouverContact(appel.numero, contacts.tous);
    return journal.ajouter(Appel(
      id: appel.idAppel,
      sens: SensAppel.entrant,
      numero: appel.numero,
      nomContact: contact?.nom,
      debut: appel.recuLe,
      duree: duree,
      issue: issue,
      regleAppliquee: regle,
    ));
  }
}
