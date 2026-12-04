import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/moteur_regles.dart';
import '../services/services.dart';
import '../theme.dart';
import '../widgets/en_tete_page.dart';
import '../widgets/formats.dart';

/// Onglet « Agenda » : les rendez-vous lus dans l'agenda du téléphone,
/// et leur effet sur les appels (règles « rendez-vous » et « vacances »).
class AgendaScreen extends StatelessWidget {
  const AgendaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<EvenementCalendrier>>(
      stream: Services.calendrier.surveiller(),
      builder: (context, snapshot) =>
          _contenu(snapshot.data ?? const <EvenementCalendrier>[]),
    );
  }

  Widget _contenu(List<EvenementCalendrier> liste) {
    final maintenant = Services.maintenant();

    // On garde ce qui n'est pas encore fini, du plus proche au plus lointain.
    final aVenir = liste.where((e) => e.fin.isAfter(maintenant)).toList()
      ..sort((a, b) => a.debut.compareTo(b.debut));

    // Regroupement par jour : « Aujourd'hui », « Demain », « Jeudi 3 décembre »…
    final parJour = <String, List<EvenementCalendrier>>{};
    for (final e in aVenir) {
      final jour = e.debut.isBefore(maintenant) ? maintenant : e.debut;
      parJour.putIfAbsent(_libelleJour(jour, maintenant), () => []).add(e);
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        EnTetePage(
          titre: 'Agenda',
          sousTitre: aVenir.isEmpty
              ? 'Rendez-vous du téléphone'
              : '${aVenir.length} rendez-vous à venir',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: _BandeauEtat(evenements: aVenir, maintenant: maintenant),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
          child: Row(
            children: [
              const Expanded(child: TitreSection('Prochains jours')),
              TextButton.icon(
                onPressed: Services.rafraichirAgenda,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Rafraîchir'),
              ),
            ],
          ),
        ),
        if (aVenir.isEmpty) const _EtatVide(),
        for (final jour in parJour.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 8),
            child: Text(
              jour.key,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Couleurs.texte,
              ),
            ),
          ),
          for (final e in jour.value)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: _CarteEvenement(evenement: e, maintenant: maintenant),
            ),
        ],
      ],
    );
  }
}

// =====================================================================
//  Bandeau « En ce moment » : l'effet de l'agenda sur les appels
// =====================================================================

class _BandeauEtat extends StatelessWidget {
  const _BandeauEtat({required this.evenements, required this.maintenant});

  final List<EvenementCalendrier> evenements;
  final DateTime maintenant;

  @override
  Widget build(BuildContext context) {
    final enCours = evenements.where((e) => e.enCours(maintenant)).toList();
    final vacances = enCours.where(_estVacances).toList();
    final rendezVous =
        enCours.where((e) => e.occupe && !_estVacances(e)).toList()
          ..sort((a, b) => b.fin.compareTo(a.fin));

    // Même priorité que le moteur : vacances, puis rendez-vous.
    final IconData icone;
    final Color couleur;
    final String titre;
    final String detail;
    if (vacances.isNotEmpty) {
      final fin = vacances
          .map((e) => e.fin)
          .reduce((a, b) => a.isAfter(b) ? a : b);
      icone = Icons.beach_access_rounded;
      couleur = couleurDe(TypeAction.messagerie);
      titre = 'En vacances';
      detail =
          'Retour le ${_jourMois(_jourRetour(fin))} · '
          'les appels vont sur la messagerie';
    } else if (rendezVous.isNotEmpty) {
      final e = rendezVous.first;
      icone = Icons.event_busy_rounded;
      couleur = couleurDe(TypeAction.messagerie);
      titre = 'En rendez-vous jusqu\'à ${heureMinute(e.fin)}';
      detail = '« ${e.titre} » · messagerie + SMS à l\'appelant';
    } else {
      icone = Icons.check_circle_rounded;
      couleur = couleurDe(TypeAction.sonner);
      titre = 'Disponible';
      detail = 'Aucun rendez-vous en cours';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Couleurs.encre, Couleurs.encreClair],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: couleur,
              shape: BoxShape.circle,
            ),
            child: Icon(icone, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'EN CE MOMENT',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  titre,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
//  Carte d'un rendez-vous
// =====================================================================

class _CarteEvenement extends StatelessWidget {
  const _CarteEvenement({required this.evenement, required this.maintenant});

  final EvenementCalendrier evenement;
  final DateTime maintenant;

  @override
  Widget build(BuildContext context) {
    final e = evenement;
    final enCours = e.enCours(maintenant);
    final vacances = _estVacances(e);
    final journee = _journeeEntiere(e);
    // Un rendez-vous ou des vacances envoient sur la messagerie (orange) ;
    // un événement sans effet reste gris.
    final couleur = vacances || e.occupe
        ? couleurDe(TypeAction.messagerie)
        : Couleurs.texteDoux;

    return Carte(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Colonne des heures
            SizedBox(
              width: 64,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: journee
                    ? const [
                        Text(
                          'Journée',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Couleurs.texte,
                          ),
                        ),
                      ]
                    : [
                        Text(
                          heureMinute(e.debut),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Couleurs.texte,
                            fontFeatures: chiffresFixes,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          heureMinute(e.fin),
                          style: const TextStyle(
                            fontSize: 15,
                            color: Couleurs.texteDoux,
                            fontFeatures: chiffresFixes,
                          ),
                        ),
                      ],
              ),
            ),
            // Barre de couleur
            Container(
              width: 4,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: couleur,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Titre, dates et pastilles
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.titre,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Couleurs.texte,
                    ),
                  ),
                  if (journee && e.fin.difference(e.debut).inDays > 1) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Du ${_jourMois(e.debut)} au '
                      '${_jourMois(_jourRetour(e.fin).subtract(const Duration(days: 1)))}',
                      style: const TextStyle(
                        fontSize: 15,
                        color: Couleurs.texteDoux,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (enCours) const _Puce('En cours', Couleurs.signal),
                      if (vacances)
                        _Puce('Vacances : messagerie',
                            couleurDe(TypeAction.messagerie))
                      else if (e.occupe)
                        _Puce('Appels : messagerie',
                            couleurDe(TypeAction.messagerie))
                      else
                        const _Puce(
                          'Sans effet sur les appels',
                          Couleurs.texteDoux,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Petite pastille colorée (« En cours », « Vacances »…).
class _Puce extends StatelessWidget {
  const _Puce(this.texte, this.couleur);

  final String texte;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        texte,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: couleur,
        ),
      ),
    );
  }
}

/// Affiché quand il n'y a aucun rendez-vous.
class _EtatVide extends StatelessWidget {
  const _EtatVide();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 40, 28, 0),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Couleurs.surface,
              shape: BoxShape.circle,
              border: Border.all(color: Couleurs.trait),
            ),
            child: const Icon(
              Icons.event_available_rounded,
              size: 30,
              color: Couleurs.texteDoux,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Aucun rendez-vous',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Couleurs.texte,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Les rendez-vous des 7 prochains jours de l\'agenda du téléphone '
            'apparaîtront ici.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Couleurs.texteDoux),
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: () => ouvrirParametres(context),
            child: const Text('Ouvrir le mode démo'),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
//  Petits outils
// =====================================================================

/// Un titre « vacances », « congé »… (mêmes mots que le moteur de règles).
bool _estVacances(EvenementCalendrier e) {
  final titre = e.titre.toLowerCase();
  return MoteurDeRegles.motsVacances.any(titre.contains);
}

/// Événement « journée entière » : commence et finit à minuit.
bool _journeeEntiere(EvenementCalendrier e) =>
    e.debut.hour == 0 &&
    e.debut.minute == 0 &&
    e.fin.hour == 0 &&
    e.fin.minute == 0 &&
    e.fin.difference(e.debut).inHours >= 24;

/// Jour de retour, calculé comme dans le moteur (message {retour}).
DateTime _jourRetour(DateTime fin) =>
    fin.hour == 0 && fin.minute == 0 ? fin : fin.add(const Duration(days: 1));

/// « 06/01 »
String _jourMois(DateTime t) =>
    '${deuxChiffres(t.day)}/${deuxChiffres(t.month)}';

/// « Aujourd'hui », « Demain » ou « Jeudi 3 décembre ».
String _libelleJour(DateTime jour, DateTime maintenant) {
  final a = DateTime.utc(jour.year, jour.month, jour.day);
  final b = DateTime.utc(maintenant.year, maintenant.month, maintenant.day);
  final ecart = a.difference(b).inDays;
  if (ecart == 0) return "Aujourd'hui";
  if (ecart == 1) return 'Demain';
  return capitaliser(dateLongue(jour));
}
