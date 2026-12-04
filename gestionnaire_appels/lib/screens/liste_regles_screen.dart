import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../theme.dart';
import '../widgets/en_tete_page.dart';
import 'regle_screen.dart';

/// Onglet « Règles » : les règles de l'utilisateur, dans l'ordre où le
/// moteur les teste. Interrupteur = activer / couper ; appui = modifier ;
/// bouton = créer (formulaire de regle_screen.dart).
class ListeReglesScreen extends StatelessWidget {
  const ListeReglesScreen({super.key});

  Future<void> _activer(BuildContext context, Regle regle, bool actif) async {
    await Services.regles.enregistrer(regle.copyWith(active: actif));
    if (context.mounted) {
      confirmer(
        context,
        'Règle « ${regle.nom} » ${actif ? 'activée' : 'désactivée'}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Regle>>(
      stream: Services.regles.surveiller(),
      builder: (context, snapshot) {
        final regles = [...?snapshot.data]
          ..sort((a, b) => a.priorite.compareTo(b.priorite));
        final actives = regles.where((r) => r.active).length;
        return ListView(
          padding: const EdgeInsets.only(bottom: 110),
          children: [
            EnTetePage(
              titre: 'Règles',
              sousTitre: regles.isEmpty
                  ? 'Ce que le moteur fait de vos appels'
                  : '$actives active${actives > 1 ? 's' : ''} sur ${regles.length}',
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: _ReglesSysteme(),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: TitreSection('Vos règles, dans l’ordre'),
                  ),
                  FilledButton.icon(
                    onPressed: () => ouvrirRegle(context),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Nouvelle'),
                  ),
                ],
              ),
            ),
            if (regles.isEmpty)
              EtatVide(
                icone: Icons.rule_rounded,
                titre: 'Aucune règle',
                texte: 'Sans règle, tous les appels sonnent normalement.',
                action: 'Créer une règle',
                onAction: () => ouvrirRegle(context),
              ),
            for (final regle in regles)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: _CarteRegle(
                  regle: regle,
                  onActiver: (v) => _activer(context, regle, v),
                ),
              ),
            if (regles.isNotEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(28, 8, 28, 0),
                child: Text(
                  'La première règle active qui correspond décide. '
                  'Aucune ne correspond : le téléphone sonne.',
                  style: TextStyle(fontSize: 15, color: Couleurs.texteDoux),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Rappel : les règles système passent avant celles de l'utilisateur.
class _ReglesSysteme extends StatelessWidget {
  const _ReglesSysteme();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Couleurs.signal.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Couleurs.signal.withValues(alpha: 0.25)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, color: Couleurs.signal, size: 26),
          SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Toujours testées d’abord : ',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text:
                        'les favoris sonnent, les contacts bloqués, numéros '
                        'masqués et appels insistants vont sur la messagerie.',
                  ),
                ],
              ),
              style: TextStyle(
                fontSize: 16,
                color: Couleurs.texte,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Une règle : icône et couleur de son action, nom, résumé en une phrase,
/// interrupteur.
class _CarteRegle extends StatelessWidget {
  const _CarteRegle({required this.regle, required this.onActiver});

  final Regle regle;
  final ValueChanged<bool> onActiver;

  @override
  Widget build(BuildContext context) {
    final type = regle.action.type;
    final couleur = regle.active ? couleurDe(type) : Couleurs.texteDoux;
    return Semantics(
      button: true,
      hint: 'Modifier la règle',
      child: Material(
        color: Couleurs.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => ouvrirRegle(context, regle: regle),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: couleur.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(iconeDe(type), color: couleur, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        regle.nom,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: regle.active
                              ? Couleurs.texte
                              : Couleurs.texteDoux,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        resumeRegle(regle),
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.3,
                          color: Couleurs.texteDoux,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        regle.active
                            ? 'Priorité ${regle.priorite}'
                            : 'Priorité ${regle.priorite} · désactivée',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Couleurs.texteDoux,
                          fontFeatures: chiffresFixes,
                        ),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  label: 'Activer « ${regle.nom} »',
                  child: Switch(value: regle.active, onChanged: onActiver),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
