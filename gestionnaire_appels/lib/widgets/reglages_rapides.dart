import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../theme.dart';

/// Active ou coupe « Ne pas déranger », puis le confirme en bas de l'écran.
/// (Utilisé par l'accueil et par Paramètres.)
Future<void> basculerNePasDeranger(BuildContext context, bool actif) async {
  await Services.definirNePasDeranger(actif);
  if (context.mounted) {
    confirmer(
      context,
      actif ? 'Ne pas déranger activé' : 'Ne pas déranger désactivé',
    );
  }
}

/// Active ou coupe le renvoi vers le collègue, puis le confirme.
Future<void> basculerRenvoiCollegue(BuildContext context, bool actif) async {
  await Services.definirRenvoiCollegue(actif);
  if (context.mounted) {
    confirmer(
      context,
      actif
          ? 'Renvoi vers le ${Services.numeroCollegue} activé'
          : 'Renvoi vers le ${Services.numeroCollegue} désactivé',
    );
  }
}

/// Les deux réglages en un geste, sous la carte de statut :
/// « Ne pas déranger » et « Renvoi vers le collègue ».
class ReglagesRapides extends StatelessWidget {
  const ReglagesRapides({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Regle>>(
      stream: Services.regles.surveiller(),
      builder: (context, snapshot) {
        final regles = snapshot.data ?? Services.regles.tous;
        final dnd = Services.nePasDerangerActif(regles);
        final renvoi = Services.renvoiCollegueActif(regles);
        // IntrinsicHeight : les deux tuiles ont la même hauteur, même si
        // un libellé passe sur deux lignes.
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Bascule(
                  libelle: 'Ne pas déranger',
                  aide: 'Messagerie',
                  icone: dnd
                      ? Icons.do_not_disturb_on_rounded
                      : Icons.do_not_disturb_off_rounded,
                  couleur: couleurDe(TypeAction.messagerie),
                  actif: dnd,
                  onChanger: (v) => basculerNePasDeranger(context, v),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Bascule(
                  libelle: 'Renvoi au collègue',
                  aide: 'Vers le ${Services.numeroCollegue}',
                  icone: iconeDe(TypeAction.rediriger),
                  couleur: couleurDe(TypeAction.rediriger),
                  actif: renvoi,
                  onChanger: (v) => basculerRenvoiCollegue(context, v),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Une tuile qui se remplit de couleur quand le réglage est actif
/// (comme les réglages rapides d'un téléphone).
class _Bascule extends StatelessWidget {
  const _Bascule({
    required this.libelle,
    required this.aide,
    required this.icone,
    required this.couleur,
    required this.actif,
    required this.onChanger,
  });

  final String libelle;
  final String aide;
  final IconData icone;
  final Color couleur;
  final bool actif;
  final ValueChanged<bool> onChanger;

  @override
  Widget build(BuildContext context) {
    final avant = actif ? Colors.white : Couleurs.texte;
    final doux = actif ? Colors.white : Couleurs.texteDoux;
    return Semantics(
      toggled: actif,
      button: true,
      label: libelle,
      child: Material(
        color: actif ? couleur : Couleurs.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: actif ? couleur : Couleurs.trait, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => onChanger(!actif),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 76),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  Icon(icone, color: actif ? Colors.white : couleur, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ExcludeSemantics(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            libelle,
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              color: avant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            actif ? 'Activé · $aide' : 'Désactivé',
                            style: TextStyle(fontSize: 14, color: doux),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
