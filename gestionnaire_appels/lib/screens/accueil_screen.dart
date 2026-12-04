import 'dart:async';

import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../widgets/barre_laterale.dart';
import 'agenda_screen.dart';
import 'clavier_screen.dart';
import 'contacts_screen.dart';
import 'journal_screen.dart';
import 'liste_regles_screen.dart';
import 'messages_screen.dart';

/// Structure de l'appli : 5 onglets (Journal, Messages, Contacts, Agenda,
/// Règles) et le bouton rond du clavier.
///  - moins de 700 px de large (téléphone) : NavigationBar en bas ;
///  - au-delà : barre latérale sombre à gauche.
/// Les Paramètres s'ouvrent depuis l'en-tête de chaque page (engrenage).
/// (L'écran d'appel entrant et la barre d'appel en cours sont gérés par
/// CoucheAppels, au-dessus de tout.)
class AccueilScreen extends StatefulWidget {
  const AccueilScreen({super.key});

  /// Largeur à partir de laquelle on passe à la barre latérale.
  static const largeurBarreLaterale = 700.0;

  @override
  State<AccueilScreen> createState() => _AccueilScreenState();
}

class _AccueilScreenState extends State<AccueilScreen> {
  static const _ongletMessages = 1;

  int _onglet = 0;
  late final StreamSubscription<MessageRecu> _abonnementMessages;

  @override
  void initState() {
    super.initState();
    _abonnementMessages = Services.gestionnaire.nouveauxMessages.listen(
      _messageRecu,
    );
  }

  @override
  void dispose() {
    _abonnementMessages.cancel();
    super.dispose();
  }

  void _changerOnglet(int i) {
    setState(() => _onglet = i);
    if (i == _ongletMessages) Services.messages.marquerTousLus();
  }

  /// Petit bandeau en bas à chaque message reçu.
  void _messageRecu(MessageRecu message) {
    if (!mounted) return;
    if (_onglet == _ongletMessages) {
      // Déjà sur l'onglet : le message s'affiche dans la liste.
      Services.messages.marquerTousLus();
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${nomExpediteur(message)} : ${message.texte}'),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Voir',
            onPressed: () => _changerOnglet(_ongletMessages),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final large =
        MediaQuery.sizeOf(context).width >= AccueilScreen.largeurBarreLaterale;

    // IndexedStack garde l'état de chaque onglet.
    final pages = IndexedStack(
      index: _onglet,
      children: const [
        JournalScreen(),
        MessagesScreen(),
        ContactsScreen(),
        AgendaScreen(),
        ListeReglesScreen(),
      ],
    );

    return StreamBuilder<List<MessageRecu>>(
      stream: Services.messages.surveiller(),
      builder: (context, snapshot) {
        final nonLus = (snapshot.data ?? const []).where((m) => !m.lu).length;
        return Scaffold(
          floatingActionButton: FloatingActionButton(
            onPressed: () => ouvrirClavier(context),
            tooltip: 'Clavier',
            child: const Icon(Icons.dialpad_rounded, size: 28),
          ),
          bottomNavigationBar: large
              ? null
              : NavigationBar(
                  selectedIndex: _onglet,
                  onDestinationSelected: _changerOnglet,
                  destinations: [
                    for (var i = 0; i < ongletsAccueil.length; i++)
                      NavigationDestination(
                        icon: _avecPastille(
                          Icon(ongletsAccueil[i].$1),
                          i,
                          nonLus,
                        ),
                        selectedIcon: _avecPastille(
                          Icon(ongletsAccueil[i].$2),
                          i,
                          nonLus,
                        ),
                        label: ongletsAccueil[i].$3,
                      ),
                  ],
                ),
          body: large
              ? Row(
                  children: [
                    BarreLaterale(
                      onglet: _onglet,
                      onChanger: _changerOnglet,
                      pastilles: {_ongletMessages: nonLus},
                    ),
                    Expanded(
                      child: SafeArea(
                        left: false,
                        // Sur grand écran, on garde des lignes lisibles.
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 920),
                            child: pages,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : SafeArea(bottom: false, child: pages),
        );
      },
    );
  }

  /// Pastille rouge des messages non lus sur l'onglet Messages.
  Widget _avecPastille(Widget icone, int onglet, int nonLus) {
    if (onglet != _ongletMessages) return icone;
    return Badge(
      isLabelVisible: nonLus > 0,
      label: Text('$nonLus'),
      child: icone,
    );
  }
}
