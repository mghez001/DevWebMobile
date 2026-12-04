import 'dart:async';

import 'package:device_calendar/device_calendar.dart';

import '../models/modeles.dart';
import 'repositories.dart';

/// Respecte la même interface que CalendrierRepositoryMemoire.
///
/// Deux sources :
///  - les rendez-vous de l'agenda du téléphone (lus par [charger]) ;
///  - les événements « locaux », créés par l'appli (données de démo).
/// [tous] renvoie les deux. [enregistrer] et [supprimer] n'agissent que
/// sur les événements locaux, et [charger] ne les efface pas.
class CalendrierRepositoryTelephone implements CalendrierRepository {
  final _calendrier = DeviceCalendarPlugin();
  List<EvenementCalendrier> _evenements = const [];
  final _locaux = CalendrierRepositoryMemoire();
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
  List<EvenementCalendrier> get tous =>
      List.unmodifiable([..._evenements, ..._locaux.tous]);

  @override
  Stream<List<EvenementCalendrier>> surveiller() async* {
    yield tous;
    yield* _flux.stream;
  }

  // Les rendez-vous du téléphone se créent dans l'appli Agenda du
  // téléphone : ici, on ne gère que les événements locaux.
  @override
  Future<void> enregistrer(EvenementCalendrier evenement) async {
    await _locaux.enregistrer(evenement);
    _flux.add(tous);
  }

  @override
  Future<void> supprimer(String id) async {
    await _locaux.supprimer(id);
    _flux.add(tous);
  }
}
