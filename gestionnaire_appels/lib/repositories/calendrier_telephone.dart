import 'dart:async';

import 'package:device_calendar/device_calendar.dart';

import '../models/modeles.dart';
import 'repositories.dart';

/// Respecte la même interface que CalendrierRepositoryMemoire :

class CalendrierRepositoryTelephone implements CalendrierRepository {
  final _calendrier = DeviceCalendarPlugin();
  List<EvenementCalendrier> _evenements = const [];
  final _flux = StreamController<List<EvenementCalendrier>>.broadcast();

  /// Demande la permission, puis lit les rendez-vous de tous les agendas
  /// du téléphone, d'hier à dans [joursAVenir] jours.
  /// Renvoie false si l'utilisateur refuse la permission.
  Future<bool> charger({int joursAVenir = 7}) async {
    final permission = await _calendrier.requestPermissions();
    if (permission.data != true) return false;

    final agendas = await _calendrier.retrieveCalendars();
    if (!agendas.isSuccess || agendas.data == null) return false;

    final maintenant = DateTime.now();
    final resultat = <EvenementCalendrier>[];

    for (final agenda in agendas.data!) {
      if (agenda.id == null) continue;

      final evenements = await _calendrier.retrieveEvents(
        agenda.id,
        RetrieveEventsParams(
          startDate: maintenant.subtract(const Duration(days: 1)),
          endDate: maintenant.add(Duration(days: joursAVenir)),
        ),
      );
      if (!evenements.isSuccess || evenements.data == null) continue;

      for (final e in evenements.data!) {
        if (e.start == null || e.end == null) continue;
        resultat.add(
          EvenementCalendrier(
            id: '${agenda.id}-${e.eventId}',
            titre: e.title ?? 'Rendez-vous',
            debut: e.start!,
            fin: e.end!,
            occupe: e.allDay != true,
          ),
        );
      }
    }

    _evenements = resultat;
    _flux.add(tous);
    return true;
  }

  @override
  List<EvenementCalendrier> get tous => List.unmodifiable(_evenements);

  @override
  Stream<List<EvenementCalendrier>> surveiller() async* {
    yield tous;
    yield* _flux.stream;
  }

  // Les rendez-vous se créent dans l'appli Agenda du téléphone.
  @override
  Future<void> enregistrer(EvenementCalendrier evenement) async =>
      throw UnsupportedError(
        'Créer le rendez-vous dans l\'agenda du téléphone',
      );

  @override
  Future<void> supprimer(String id) async => throw UnsupportedError(
    'Supprimer le rendez-vous dans l\'agenda du téléphone',
  );
}
