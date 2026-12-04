import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestionnaire_appels/models/modeles.dart';
import 'package:gestionnaire_appels/repositories/calendrier_telephone.dart';

/// CalendrierRepositoryTelephone sans téléphone : on remplace le canal du
/// plugin device_calendar par une fausse réponse (un agenda, un rendez-vous).
/// Lancer : flutter test test/calendrier_telephone_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const canal = MethodChannel('plugins.builttoroam.com/device_calendar');
  final debut = DateTime.now().add(const Duration(hours: 1));
  final fin = debut.add(const Duration(hours: 1));

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (appel) async {
      switch (appel.method) {
        case 'requestPermissions':
          return true;
        case 'retrieveCalendars':
          return jsonEncode([
            {'id': 'a1', 'name': 'Perso', 'isReadOnly': false},
          ]);
        case 'retrieveEvents':
          return jsonEncode([
            {
              'eventId': 'e1',
              'calendarId': 'a1',
              'eventTitle': 'Cours de maths',
              'eventStartDate': debut.millisecondsSinceEpoch,
              'eventEndDate': fin.millisecondsSinceEpoch,
              'eventAllDay': false,
            },
          ]);
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, null);
  });

  final demo = EvenementCalendrier(
    id: 'demo-rendez-vous',
    titre: 'Réunion (démo)',
    debut: DateTime(2026, 11, 12, 13, 52),
    fin: DateTime(2026, 11, 12, 15, 0),
  );

  List<String> ids(CalendrierRepositoryTelephone agenda) =>
      agenda.tous.map((e) => e.id).toList();

  test('charger lit l\'agenda du téléphone', () async {
    final agenda = CalendrierRepositoryTelephone();
    expect(await agenda.charger(), isTrue);
    expect(ids(agenda), ['a1-e1']);
    expect(agenda.tous.single.titre, 'Cours de maths');
  });

  test('enregistrer / supprimer agissent sur les événements locaux', () async {
    final agenda = CalendrierRepositoryTelephone();
    await agenda.enregistrer(demo);
    expect(ids(agenda), ['demo-rendez-vous']);

    // Même id : remplacé, pas dupliqué.
    await agenda.enregistrer(demo);
    expect(ids(agenda), ['demo-rendez-vous']);

    await agenda.supprimer('demo-rendez-vous');
    expect(agenda.tous, isEmpty);
  });

  test('charger n\'efface pas les événements locaux', () async {
    final agenda = CalendrierRepositoryTelephone();
    await agenda.enregistrer(demo);
    await agenda.charger();
    await agenda.charger(); // comme le rafraîchissement de chaque minute
    expect(ids(agenda), unorderedEquals(['a1-e1', 'demo-rendez-vous']));
  });

  test('supprimer un événement du téléphone ne fait rien', () async {
    final agenda = CalendrierRepositoryTelephone();
    await agenda.charger();
    await agenda.supprimer('a1-e1');
    expect(ids(agenda), ['a1-e1']);
  });

  test('surveiller annonce chaque changement', () async {
    final agenda = CalendrierRepositoryTelephone();
    final vus = <List<String>>[];
    final abonnement = agenda
        .surveiller()
        .listen((liste) => vus.add(liste.map((e) => e.id).toList()));
    await pumpEventQueue();

    await agenda.enregistrer(demo);
    await agenda.charger();
    await agenda.supprimer('demo-rendez-vous');
    await pumpEventQueue();
    await abonnement.cancel();

    expect(vus, [
      <String>[],
      ['demo-rendez-vous'],
      ['a1-e1', 'demo-rendez-vous'],
      ['a1-e1'],
    ]);
  });
}
