import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../widgets/carte_statut.dart';
import '../widgets/en_tete_page.dart';
import '../widgets/fiche_contact.dart';
import '../widgets/formats.dart';
import '../widgets/ligne_journal.dart';
import '../widgets/reglages_rapides.dart';
import 'clavier_screen.dart';
import 'contact_detail_screen.dart';

enum _Filtre { tous, manques, filtres, emis }

/// Page d'accueil : ce qui arrive à un appel maintenant (carte de statut),
/// les deux réglages rapides, puis le journal d'appels groupé par jour.
class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  _Filtre _filtre = _Filtre.tous;

  static bool _garde(_Filtre f, Appel a) => switch (f) {
        _Filtre.tous => true,
        _Filtre.manques => a.issue == IssueAppel.manque,
        _Filtre.filtres => presenter(a).filtre,
        _Filtre.emis => a.sens == SensAppel.sortant,
      };

  static const _libellesFiltres = {
    _Filtre.tous: 'Tous',
    _Filtre.manques: 'Manqués',
    _Filtre.filtres: 'Filtrés',
    _Filtre.emis: 'Émis',
  };

  void _ouvrir(Appel appel) {
    if (estNumeroMasque(appel.numero)) return;
    final contact = Services.contactDe(appel.numero);
    if (contact == null) {
      ouvrirFicheContact(context, numero: appel.numero);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ContactDetailScreen(idContact: contact.id),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // On écoute aussi les contacts : un nom ajouté s'affiche tout de suite.
    return StreamBuilder<List<Contact>>(
      stream: Services.contacts.surveiller(),
      builder: (context, _) => StreamBuilder<List<Appel>>(
        stream: Services.journal.surveiller(),
        builder: (context, snapshot) => _contenu(snapshot.data ?? const []),
      ),
    );
  }

  Widget _contenu(List<Appel> journal) {
    final maintenant = DateTime.now();
    final appels = [...journal]..sort((a, b) => b.debut.compareTo(a.debut));
    final visibles = appels.where((a) => _garde(_filtre, a)).toList();

    // Regroupement par jour (l'ordre d'insertion est conservé).
    final parJour = <String, List<Appel>>{};
    for (final a in visibles) {
      parJour.putIfAbsent(libelleJour(a.debut, maintenant), () => []).add(a);
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        EnTetePage(
          titre: 'Journal',
          sousTitre:
              '${salutation(maintenant)} · ${capitaliser(dateLongue(maintenant))}',
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CarteStatut(),
              SizedBox(height: 12),
              ReglagesRapides(),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: TitreSection('Appels'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _Filtre.values)
                PuceFiltre(
                  libelle: _libellesFiltres[f]!,
                  nombre: appels.where((a) => _garde(f, a)).length,
                  actif: _filtre == f,
                  onTap: () => setState(() => _filtre = f),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        if (visibles.isEmpty)
          _filtre == _Filtre.tous
              ? EtatVide(
                  icone: Icons.call_outlined,
                  titre: 'Aucun appel pour le moment',
                  texte: 'Les appels reçus et émis, et ce que le moteur en a '
                      'fait, apparaîtront ici.',
                  action: 'Composer un numéro',
                  onAction: () => ouvrirClavier(context),
                )
              : EtatVide(
                  icone: Icons.filter_alt_off_outlined,
                  titre: 'Aucun appel dans ce filtre',
                  texte: 'Essayez un autre filtre.',
                  action: 'Voir tous les appels',
                  onAction: () => setState(() => _filtre = _Filtre.tous),
                ),
        for (final jour in parJour.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: TitreSection(jour.key),
          ),
          for (final appel in jour.value)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: LigneJournal(appel: appel, onTap: () => _ouvrir(appel)),
            ),
        ],
      ],
    );
  }
}
