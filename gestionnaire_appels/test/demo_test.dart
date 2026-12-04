import 'package:flutter_test/flutter_test.dart';
import 'package:gestionnaire_appels/models/modeles.dart';
import 'package:gestionnaire_appels/services/moteur_regles.dart';
import 'package:gestionnaire_appels/services/services.dart';
import 'package:gestionnaire_appels/widgets/formats.dart';

/// Données de démo (Paramètres → Mode démo) : le moteur doit envoyer
/// l'appel sur la messagerie, avec le bon SMS.
/// Lancer : flutter test test/demo_test.dart
void main() {
  const moteur = MoteurDeRegles();
  const regles = [MoteurDeRegles.regleVacances, MoteurDeRegles.regleEnRendezVous];

  AppelEntrant appelDe(String numero, DateTime t) =>
      AppelEntrant(idAppel: 'id-$numero', numero: numero, recuLe: t);

  final mercredi14h07 = DateTime(2026, 11, 12, 14, 7);

  group('événements de démo', () {
    test('rendez-vous : en cours, fin arrondie au quart d\'heure', () {
      final e = Services.rendezVousDemo(mercredi14h07);
      expect(e.id, startsWith('demo-'));
      expect(e.debut, DateTime(2026, 11, 12, 13, 52));
      expect(e.fin, DateTime(2026, 11, 12, 15, 0));
      expect(e.occupe, isTrue);
      expect(e.participants, contains('500'));
      expect(e.enCours(mercredi14h07), isTrue);
    });

    test('rendez-vous : toujours au moins 45 min restantes', () {
      for (var minute = 0; minute < 60; minute++) {
        final t = DateTime(2026, 11, 12, 23, minute, 30);
        final e = Services.rendezVousDemo(t);
        expect(e.enCours(t), isTrue, reason: 'à 23:$minute');
        expect(e.fin.minute % 15, 0);
        expect(
          e.fin.difference(t),
          greaterThanOrEqualTo(const Duration(minutes: 44)),
        );
      }
    });

    test('vacances : en cours, sur plusieurs jours', () {
      final e = Services.vacancesDemo(mercredi14h07);
      expect(e.id, startsWith('demo-'));
      expect(MoteurDeRegles.motsVacances.any(e.titre.toLowerCase().contains),
          isTrue);
      expect(e.enCours(mercredi14h07), isTrue);
      expect(e.fin.difference(e.debut).inDays, greaterThan(1));
    });
  });

  group('moteur', () {
    test('appel pendant le rendez-vous de démo → messagerie + heure de fin',
        () {
      final d = moteur.decider(
        appelDe('500', mercredi14h07),
        ContexteDecision(
          maintenant: mercredi14h07,
          evenements: [Services.rendezVousDemo(mercredi14h07)],
          regles: regles,
        ),
      );
      expect(d.action.type, TypeAction.messagerie);
      expect(d.regle?.id, MoteurDeRegles.regleEnRendezVous.id);
      expect(d.action.messageTexte, contains('disponible à 15:00'));
    });

    test('appel pendant les vacances de démo → messagerie + « de retour le »',
        () {
      final d = moteur.decider(
        appelDe('500', mercredi14h07),
        ContexteDecision(
          maintenant: mercredi14h07,
          evenements: [Services.vacancesDemo(mercredi14h07)],
          regles: regles,
        ),
      );
      expect(d.action.type, TypeAction.messagerie);
      expect(d.regle?.id, MoteurDeRegles.regleVacances.id);
      expect(d.action.messageTexte, contains('de retour le 19/11'));
    });
  });

  // Le parcours complet : boutons du Mode démo → agenda de l'appli → moteur.
  group('Services (heure réelle)', () {
    tearDown(Services.effacerDemo);

    ContexteDecision contexte() => ContexteDecision(
          maintenant: Services.maintenant(),
          evenements: Services.calendrier.tous,
          regles: regles,
        );

    test('creerRendezVousDemo → messagerie avec l\'heure de fin', () async {
      final e = await Services.creerRendezVousDemo();
      expect(Services.calendrier.tous.map((x) => x.id), contains(e.id));

      final d = moteur.decider(appelDe('500', DateTime.now()), contexte());
      expect(d.action.type, TypeAction.messagerie);
      expect(d.action.messageTexte, contains(heureMinute(e.fin)));
    });

    test('creerVacancesDemo → messagerie avec « de retour le »', () async {
      await Services.creerVacancesDemo();
      final d = moteur.decider(appelDe('500', DateTime.now()), contexte());
      expect(d.action.type, TypeAction.messagerie);
      expect(d.action.messageTexte, contains('de retour le'));
    });

    test('effacerDemo → le téléphone sonne de nouveau', () async {
      await Services.creerRendezVousDemo();
      await Services.creerVacancesDemo();
      expect(await Services.effacerDemo(), 2);
      expect(
        Services.calendrier.tous.where((e) => e.id.startsWith('demo-')),
        isEmpty,
      );
      final d = moteur.decider(appelDe('500', DateTime.now()), contexte());
      expect(d.action.type, TypeAction.sonner);
    });
  });
}
