import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../theme.dart';
import '../widgets/fiche_contact.dart' show groupesAffiches;
import '../widgets/formats.dart';

/// Écran plein, bloquant, affiché quand un appel sonne.
///
/// ⚠️ Cet écran est posé AU-DESSUS du Navigator (voir CoucheAppels) :
/// pas de Tooltip, pas de champ texte, pas de dialogue ici (il n'y a pas
/// d'Overlay à ce niveau). Tout est donc visible directement à l'écran,
/// y compris les messages rapides.
class AppelEntrantScreen extends StatefulWidget {
  const AppelEntrantScreen({super.key, required this.appel});

  final AppelEntrant appel;

  @override
  State<AppelEntrantScreen> createState() => _AppelEntrantScreenState();
}

class _AppelEntrantScreenState extends State<AppelEntrantScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ondes = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  static const _messagesRapides = [
    'Je suis occupé, je vous rappelle plus tard.',
    'Je suis en réunion, je vous rappelle.',
    'Je ne peux pas répondre, écrivez-moi.',
  ];

  @override
  void dispose() {
    _ondes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appel = widget.appel;
    final masque = appel.estMasque;
    final contact = masque ? null : Services.contactDe(appel.numero);
    final nom = masque
        ? 'Numéro masqué'
        : contact?.nom ?? appel.nomAffiche ?? appel.numero;
    final groupes = contact?.groupes
        .map((g) => groupesAffiches[g]!.$1)
        .join(' · ');
    final vert = couleurDe(TypeAction.sonner);

    return Material(
      color: Couleurs.encre,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, contraintes) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: contraintes.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  // Colonne de 480 px au plus, centrée (écran large).
                  padding: EdgeInsets.symmetric(
                    horizontal: math.max(24, (contraintes.maxWidth - 480) / 2),
                    vertical: 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'APPEL ENTRANT',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Avatar avec des ondes qui s'élargissent
                      Center(
                        child: SizedBox(
                          width: 160,
                          height: 160,
                          child: AnimatedBuilder(
                            animation: _ondes,
                            builder: (context, _) => Stack(
                              alignment: Alignment.center,
                              children: [
                                for (final decalage in const [0.0, 0.5])
                                  _Onde(
                                    progression: (_ondes.value + decalage) % 1,
                                    couleur: vert,
                                  ),
                                Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    color: vert,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: masque
                                      ? const Icon(
                                          Icons.visibility_off_rounded,
                                          color: Colors.white,
                                          size: 42,
                                        )
                                      : Text(
                                          initiale(nom),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 42,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Nom (ou numéro) en très gros : il rétrécit plutôt
                      // que d'être coupé.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          nom,
                          key: const Key('nom-appelant'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            fontFeatures: chiffresFixes,
                          ),
                        ),
                      ),
                      if (!masque && nom != appel.numero)
                        Text(
                          appel.numero,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 20,
                            fontFeatures: chiffresFixes,
                          ),
                        ),
                      if (groupes != null && groupes.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Couleurs.encreClair,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              groupes,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      const SizedBox(height: 24),
                      // Message rapide : visible, sans menu caché.
                      const Text(
                        'Refuser avec un message',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final texte in _messagesRapides)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _MessageRapide(
                            texte: texte,
                            onTap: () =>
                                Services.etat.refuserAvecMessage(texte),
                          ),
                        ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: _GrosBouton(
                              couleur: couleurDe(TypeAction.rejeter),
                              icone: Icons.call_end_rounded,
                              libelle: 'Raccrocher',
                              onTap: Services.etat.refuser,
                            ),
                          ),
                          // Bien séparés : pas de mauvais geste.
                          const SizedBox(width: 32),
                          Expanded(
                            child: _GrosBouton(
                              couleur: vert,
                              icone: Icons.call_rounded,
                              libelle: 'Décrocher',
                              onTap: Services.etat.decrocher,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Onde extends StatelessWidget {
  const _Onde({required this.progression, required this.couleur});

  final double progression;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final taille = 96 + 64 * progression;
    return Opacity(
      opacity: (1 - progression).clamp(0.0, 1.0),
      child: Container(
        width: taille,
        height: taille,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: couleur.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

/// Décrocher / Raccrocher : large, haut, icône + libellé.
class _GrosBouton extends StatelessWidget {
  const _GrosBouton({
    required this.couleur,
    required this.icone,
    required this.libelle,
    required this.onTap,
  });

  final Color couleur;
  final IconData icone;
  final String libelle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: libelle,
      excludeSemantics: true,
      child: Material(
        color: couleur,
        borderRadius: BorderRadius.circular(24),
        elevation: 6,
        shadowColor: couleur.withValues(alpha: 0.5),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: SizedBox(
            height: 96,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icone, color: Colors.white, size: 36),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    libelle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Un message rapide : refuse l'appel et envoie ce texte à l'appelant.
class _MessageRapide extends StatelessWidget {
  const _MessageRapide({required this.texte, required this.onTap});

  final String texte;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Couleurs.encreClair,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.sms_outlined, color: Colors.white, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    texte,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
