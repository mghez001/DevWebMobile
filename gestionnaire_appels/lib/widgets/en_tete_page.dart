import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../screens/parametres_screen.dart';
import '../theme.dart';

/// En-tête des pages : grand titre, sous-titre, heure simulée (mode démo),
/// compte SIP et accès aux Paramètres.
class EnTetePage extends StatelessWidget {
  const EnTetePage({
    super.key,
    required this.titre,
    this.sousTitre,
    this.afficherParametres = true,
  });

  final String titre;
  final String? sousTitre;

  /// Bouton engrenage vers les Paramètres (faux dans Paramètres même).
  final bool afficherParametres;

  @override
  Widget build(BuildContext context) {
    final etroit = MediaQuery.sizeOf(context).width < 700;
    return Padding(
      padding: EdgeInsets.fromLTRB(etroit ? 20 : 28, 20, etroit ? 12 : 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Le titre rétrécit plutôt que d'être coupé (360 px).
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        titre,
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          color: Couleurs.texte,
                        ),
                      ),
                    ),
                    if (sousTitre != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        sousTitre!,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Couleurs.texteDoux,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const BoutonConnexionSip(),
              if (afficherParametres)
                IconButton(
                  tooltip: 'Paramètres',
                  onPressed: () => ouvrirParametres(context),
                  icon: const Icon(
                    Icons.settings_rounded,
                    color: Couleurs.encre,
                  ),
                ),
            ],
          ),
          // Sur toute la largeur : tient sur une ligne même à 360 px.
          const BadgeHeureSimulee(),
        ],
      ),
    );
  }
}

/// Ouvre les Paramètres par-dessus l'onglet en cours.
Future<void> ouvrirParametres(BuildContext context) {
  return Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(),
        body: const SafeArea(top: false, child: ParametresScreen()),
      ),
    ),
  );
}

/// Petit titre de section.
class TitreSection extends StatelessWidget {
  const TitreSection(this.texte, {super.key});

  final String texte;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      child: Semantics(
        header: true,
        child: Text(
          texte.toUpperCase(),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: Couleurs.texteDoux,
          ),
        ),
      ),
    );
  }
}

/// Pastille de filtre (style « pilule »), 48 px de haut.
/// [nombre] : petit compteur affiché à droite (ex. « Manqués 2 »).
class PuceFiltre extends StatelessWidget {
  const PuceFiltre({
    super.key,
    required this.libelle,
    required this.actif,
    required this.onTap,
    this.icone,
    this.nombre,
    this.couleur = Couleurs.encre,
  });

  final String libelle;
  final bool actif;
  final VoidCallback onTap;
  final IconData? icone;
  final int? nombre;

  /// Couleur de fond quand la pastille est choisie.
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final couleurTexte = actif ? Colors.white : Couleurs.texte;
    return Semantics(
      selected: actif,
      button: true,
      child: Material(
        color: actif ? couleur : Couleurs.surface,
        shape: StadiumBorder(
          side: BorderSide(color: actif ? couleur : Couleurs.trait, width: 1.5),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icone != null) ...[
                    Icon(
                      icone,
                      size: 20,
                      color: actif ? Colors.white : couleur,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    libelle,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: couleurTexte,
                    ),
                  ),
                  if (nombre != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '$nombre',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: actif ? Colors.white : Couleurs.texteDoux,
                        fontFeatures: chiffresFixes,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Carte blanche arrondie (conteneur des sections).
class Carte extends StatelessWidget {
  const Carte({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    // Un Material (et non un Container coloré) : les ListTile et
    // interrupteurs placés dedans ont besoin d'un Material comme parent
    // direct pour dessiner leur fond et leurs effets d'appui.
    return Material(
      color: Couleurs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Couleurs.trait),
      ),
      clipBehavior: Clip.antiAlias,
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );
  }
}

/// Liste vide : une icône, un message et un bouton d'action
/// (« Aucun contact » → « Ajouter un contact »).
class EtatVide extends StatelessWidget {
  const EtatVide({
    super.key,
    required this.icone,
    required this.titre,
    required this.texte,
    this.action,
    this.onAction,
  });

  final IconData icone;
  final String titre;
  final String texte;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 32, 28, 16),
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
            child: Icon(icone, size: 32, color: Couleurs.texteDoux),
          ),
          const SizedBox(height: 16),
          Text(
            titre,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Couleurs.texte,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            texte,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: Couleurs.texteDoux),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton.tonal(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}

/// Pastille « Heure simulée : jeu. 19:02 » sous le titre, seulement en
/// mode démo (Paramètres → Mode démo). Un appui ouvre les Paramètres.
/// Rafraîchie toutes les 15 s.
class BadgeHeureSimulee extends StatelessWidget {
  const BadgeHeureSimulee({super.key});

  static const _jours = [
    'lun.',
    'mar.',
    'mer.',
    'jeu.',
    'ven.',
    'sam.',
    'dim.',
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Duration?>(
      valueListenable: Services.decalageHeure,
      builder: (context, decalage, _) {
        if (decalage == null) return const SizedBox.shrink();
        return StreamBuilder<void>(
          stream: Stream.periodic(const Duration(seconds: 15)),
          builder: (context, _) {
            final m = Services.maintenant();
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Material(
                color: Couleurs.signal,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => ouvrirParametres(context),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Heure simulée : ${_jours[m.weekday - 1]} '
                            '${Heure(m.hour, m.minute)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              fontFeatures: chiffresFixes,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// =====================================================================
//  Connexion SIP : bouton rond + fenêtre
// =====================================================================

(Color, String) etatConnexionAffiche(EtatConnexion etat) => switch (etat) {
  EtatConnexion.connecte => (Couleurs.vert, 'Connecté'),
  EtatConnexion.connexion => (Couleurs.ambre, 'Connexion…'),
  EtatConnexion.erreur => (Couleurs.rouge, 'Erreur de connexion'),
  EtatConnexion.deconnecte => (Couleurs.texteDoux, 'Déconnecté'),
};

/// Bouton en haut à droite : numéro du compte connecté (ex. « 400 »)
/// + pastille de couleur selon l'état de la connexion.
class BoutonConnexionSip extends StatelessWidget {
  const BoutonConnexionSip({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Services.etat,
      builder: (context, _) {
        final (couleur, texte) = etatConnexionAffiche(Services.etat.connexion);
        // Numéro du compte utilisé (ex. « 400 »), affiché à côté de l'icône.
        final numero = Services.sip.compte?.utilisateur;
        return Tooltip(
          message: numero == null
              ? 'Serveur SIP : $texte'
              : 'Compte $numero · Serveur SIP : $texte',
          child: Material(
            color: Couleurs.surface,
            shape: const StadiumBorder(side: BorderSide(color: Couleurs.trait)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => ouvrirConnexionSip(context),
              child: SizedBox(
                height: 48,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.account_circle_rounded,
                        color: Couleurs.encre,
                        size: 24,
                      ),
                      if (numero != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          numero,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Couleurs.texte,
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: couleur,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> ouvrirConnexionSip(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _DialogueConnexion(),
  );
}

class _DialogueConnexion extends StatefulWidget {
  const _DialogueConnexion();

  @override
  State<_DialogueConnexion> createState() => _DialogueConnexionState();
}

class _DialogueConnexionState extends State<_DialogueConnexion> {
  // Valeurs mémorisées entre deux ouvertures de la fenêtre.
  static String _ip = Services.compteParDefaut.serveur;
  static String _compte = Services.compteParDefaut.utilisateur;
  static String _motDePasse = Services.compteParDefaut.motDePasse;

  late final _ipCtrl = TextEditingController(text: _ip);
  late final _compteCtrl = TextEditingController(text: _compte);
  late final _mdpCtrl = TextEditingController(text: _motDePasse);

  /// Case « Afficher le mot de passe » cochée ?
  bool _voirMdp = false;

  @override
  void dispose() {
    _ipCtrl.dispose();
    _compteCtrl.dispose();
    _mdpCtrl.dispose();
    super.dispose();
  }

  Future<void> _connecter() {
    _ip = _ipCtrl.text.trim();
    _compte = _compteCtrl.text.trim();
    _motDePasse = _mdpCtrl.text;
    return Services.sip.connecter(
      CompteSip(
        serveur: _ip,
        utilisateur: _compte,
        motDePasse: _motDePasse,
        nomAffiche: Services.compteParDefaut.nomAffiche,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Services.etat,
      builder: (context, _) {
        final etat = Services.etat.connexion;
        final (couleur, texte) = etatConnexionAffiche(etat);
        final connecte = etat == EtatConnexion.connecte;

        return AlertDialog(
          backgroundColor: Couleurs.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text('Serveur SIP'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: couleur.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.circle, size: 10, color: couleur),
                      const SizedBox(width: 10),
                      Text(
                        texte,
                        style: TextStyle(
                          color: couleur,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _ipCtrl,
                  enabled: !connecte,
                  decoration: champ(
                    'Adresse du serveur',
                    icone: Icons.dns_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _compteCtrl,
                  enabled: !connecte,
                  decoration: champ(
                    'Compte',
                    icone: Icons.person_outline_rounded,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _mdpCtrl,
                  enabled: !connecte,
                  obscureText: !_voirMdp,
                  decoration: champ(
                    'Mot de passe',
                    icone: Icons.lock_outline_rounded,
                  ),
                ),
                // Case à cocher sous le mot de passe, alignée à droite.
                Align(
                  alignment: Alignment.centerRight,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _voirMdp = !_voirMdp),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: _voirMdp,
                          onChanged: (v) =>
                              setState(() => _voirMdp = v ?? false),
                        ),
                        const Text('Afficher le mot de passe'),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fermer'),
            ),
            if (connecte)
              FilledButton(
                onPressed: Services.sip.deconnecter,
                style: FilledButton.styleFrom(backgroundColor: Couleurs.rouge),
                child: const Text('Se déconnecter'),
              )
            else
              FilledButton(
                onPressed: etat == EtatConnexion.connexion ? null : _connecter,
                child: const Text('Se connecter'),
              ),
          ],
        );
      },
    );
  }
}
