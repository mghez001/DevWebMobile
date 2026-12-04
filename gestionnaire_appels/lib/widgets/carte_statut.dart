import 'dart:async';

import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../theme.dart';
import 'formats.dart';

/// =====================================================================
///  Carte « En ce moment » : ce qui arriverait à un appel d'un inconnu,
///  en une phrase (« Ne pas déranger : messagerie »).
///
///  Rien n'est recalculé ici : on demande au moteur ce qu'il déciderait,
///  avec les mêmes données que le GestionnaireAppels et l'heure du mode
///  démo (Services.maintenant()).
/// =====================================================================

/// Numéro fictif d'un inconnu : le premier qui n'est pas dans les contacts.
String numeroInconnu(List<Contact> contacts) {
  for (var i = 1; ; i++) {
    final numero = '06000000${deuxChiffres(i)}';
    if (Services.gestionnaire.moteur.trouverContact(numero, contacts) == null) {
      return numero;
    }
  }
}

/// Photo de l'instant : les mêmes listes que le GestionnaireAppels.
ContexteDecision contexteActuel() => ContexteDecision(
  contacts: Services.contacts.tous,
  regles: Services.regles.tous,
  evenements: Services.calendrier.tous,
  historique: Services.journal.tous,
  maintenant: Services.maintenant(),
);

/// Ce que le moteur déciderait maintenant pour un appel d'un inconnu.
Decision decisionPourUnInconnu(ContexteDecision ctx) {
  final appel = AppelEntrant(
    idAppel: 'apercu-statut',
    numero: numeroInconnu(ctx.contacts),
    recuLe: ctx.maintenant,
  );
  return Services.gestionnaire.moteur.decider(appel, ctx);
}

/// La décision en une phrase :
/// « Ça sonne », « Ne pas déranger : messagerie »,
/// « En rendez-vous jusqu'à 15:30 : messagerie + SMS »,
/// « Hors horaires : messagerie + SMS (heure simulée 19:00) ».
///  - [finRendezVous] : fin du rendez-vous en cours, s'il y en a un ;
///  - [heureSimulee] : l'heure du mode démo (null = heure réelle).
String phraseStatut(
  Decision d, {
  DateTime? finRendezVous,
  DateTime? heureSimulee,
}) {
  final a = d.action;
  final regle = d.regle;
  final sms = a.envoyerMessageSip && a.messageTexte != null ? ' + SMS' : '';

  final String phrase;
  if (a.type == TypeAction.sonner) {
    phrase = regle == null ? 'Ça sonne' : 'Ça sonne : ${regle.nom}';
  } else if (regle?.id == Services.idRenvoiCollegue) {
    phrase = 'Renvoi vers le collègue (${a.cible})$sms';
  } else {
    var cause = regle?.nom ?? d.explication;
    if (finRendezVous != null &&
        (regle?.condition.siCalendrierOccupe ?? false)) {
      cause = '$cause jusqu’à ${heureMinute(finRendezVous)}';
    }
    final quoi = switch (a.type) {
      TypeAction.messagerie => 'messagerie',
      TypeAction.rejeter => 'rejeté',
      TypeAction.rediriger => 'renvoi vers le ${a.cible ?? '?'}',
      TypeAction.sonner => 'ça sonne',
    };
    phrase = '$cause : $quoi$sms';
  }
  return heureSimulee == null
      ? phrase
      : '$phrase (heure simulée ${heureMinute(heureSimulee)})';
}

/// La carte, en haut de l'accueil. Se met à jour quand les règles,
/// l'agenda, les contacts ou l'heure simulée changent (et chaque minute).
class CarteStatut extends StatefulWidget {
  const CarteStatut({super.key});

  @override
  State<CarteStatut> createState() => _CarteStatutState();
}

class _CarteStatutState extends State<CarteStatut> {
  final List<StreamSubscription<Object?>> _abonnements = [];
  late final Timer _minuteur;

  void _rafraichir() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _abonnements.addAll([
      Services.regles.surveiller().listen((_) => _rafraichir()),
      Services.calendrier.surveiller().listen((_) => _rafraichir()),
      Services.contacts.surveiller().listen((_) => _rafraichir()),
    ]);
    Services.decalageHeure.addListener(_rafraichir);
    // L'heure avance : « Hors horaires » commence, un rendez-vous finit…
    _minuteur = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _rafraichir(),
    );
  }

  @override
  void dispose() {
    for (final a in _abonnements) {
      a.cancel();
    }
    Services.decalageHeure.removeListener(_rafraichir);
    _minuteur.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctx = contexteActuel();
    final decision = decisionPourUnInconnu(ctx);
    final type = decision.action.type;
    final couleur = couleurDe(type);
    final phrase = phraseStatut(
      decision,
      finRendezVous: Services.gestionnaire.moteur.evenementEnCours(ctx)?.fin,
      heureSimulee: Services.decalageHeure.value == null
          ? null
          : ctx.maintenant,
    );

    return Semantics(
      container: true,
      liveRegion: true,
      label: 'En ce moment, si un inconnu appelle : $phrase',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              couleur.withValues(alpha: 0.08),
              Couleurs.surface,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: couleur.withValues(alpha: 0.45),
              width: 1.5,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: couleur,
                  shape: BoxShape.circle,
                ),
                child: Icon(iconeDe(type), color: Colors.white, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Si un inconnu appelle maintenant',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Couleurs.texteDoux,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      phrase,
                      key: const Key('phrase-statut'),
                      style: const TextStyle(
                        fontSize: 22,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: Couleurs.texte,
                      ),
                    ),
                    if (type != TypeAction.sonner) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'Les favoris sonnent quand même.',
                        style: TextStyle(
                          fontSize: 15,
                          color: Couleurs.texteDoux,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
