import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../theme.dart';
import 'formats.dart';

/// Comment afficher une entrée du journal.
class PresentationAppel {
  const PresentationAppel({
    required this.icone,
    required this.couleur,
    required this.issue,
    this.motif,
    this.filtre = false,
  });

  final IconData icone;
  final Color couleur;

  /// Ce qui est arrivé, en un mot : « Messagerie », « Décroché · 3 min 07 ».
  final String issue;

  /// Pourquoi, en minuscules : « en rendez-vous », « numéro masqué ».
  final String? motif;

  /// L'appel a été traité automatiquement par une règle.
  final bool filtre;

  /// La phrase du sous-titre : « Messagerie : en rendez-vous ».
  String get phrase => motif == null ? issue : '$issue : $motif';
}

/// « En rendez-vous » → « en rendez-vous ».
String _minuscule(String s) =>
    s.isEmpty ? s : '${s[0].toLowerCase()}${s.substring(1)}';

/// Mêmes couleurs et icônes que les actions des règles (theme.dart) :
/// décroché = sonner (vert), messagerie (orange), rejeté (rouge),
/// renvoyé (bleu). Manqué : rouge ; émis : gris.
PresentationAppel presenter(Appel a) {
  final regle = a.regleAppliquee;
  final motif = regle == null ? null : _minuscule(regle);
  switch (a.issue) {
    case IssueAppel.emis:
      return PresentationAppel(
        icone: Icons.call_made_rounded,
        couleur: Couleurs.texteDoux,
        issue: a.duree > Duration.zero
            ? 'Émis · ${formaterDuree(a.duree)}'
            : 'Émis · sans réponse',
      );
    case IssueAppel.repondu:
      return PresentationAppel(
        icone: iconeDe(TypeAction.sonner),
        couleur: couleurDe(TypeAction.sonner),
        issue: motif == null
            ? 'Décroché · ${formaterDuree(a.duree)}'
            : 'Décroché · ${formaterDuree(a.duree)} · $motif',
      );
    case IssueAppel.manque:
      return PresentationAppel(
        icone: Icons.call_missed_rounded,
        couleur: Couleurs.rouge,
        issue: motif == null ? 'Manqué' : 'Manqué · $motif',
      );
    case IssueAppel.rejete:
      if (regle == null || regle == 'Rejet manuel') {
        return PresentationAppel(
          icone: iconeDe(TypeAction.rejeter),
          couleur: couleurDe(TypeAction.rejeter),
          issue: 'Refusé par vous',
        );
      }
      const prefixeMessage = 'Message rapide : ';
      if (regle.startsWith(prefixeMessage)) {
        return PresentationAppel(
          icone: Icons.sms_rounded,
          couleur: couleurDe(TypeAction.rejeter),
          issue: 'Refusé avec un message',
          motif: '« ${regle.substring(prefixeMessage.length)} »',
        );
      }
      return PresentationAppel(
        icone: iconeDe(TypeAction.rejeter),
        couleur: couleurDe(TypeAction.rejeter),
        issue: 'Rejeté',
        motif: motif,
        filtre: true,
      );
    case IssueAppel.redirige:
      return PresentationAppel(
        icone: iconeDe(TypeAction.rediriger),
        couleur: couleurDe(TypeAction.rediriger),
        issue: 'Transféré',
        motif: motif,
        filtre: true,
      );
    case IssueAppel.messagerie:
      return PresentationAppel(
        icone: iconeDe(TypeAction.messagerie),
        couleur: couleurDe(TypeAction.messagerie),
        issue: 'Messagerie',
        motif: motif,
        filtre: true,
      );
  }
}

/// Lance un appel et affiche un message en cas d'échec.
Future<void> appelerDepuis(BuildContext context, String numero) async {
  final messager = ScaffoldMessenger.maybeOf(context);
  try {
    await Services.etat.appeler(numero);
  } catch (e) {
    final texte = e is StateError ? e.message : '$e';
    messager?.showSnackBar(
      SnackBar(content: Text('Appel impossible : $texte')),
    );
  }
}

/// Avatar rond avec l'initiale, couleur stable selon le nom.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.nom, this.taille = 44});

  final String nom;
  final double taille;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: taille,
      height: taille,
      decoration: BoxDecoration(
        color: couleurAvatar(nom),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initiale(nom),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: taille * 0.4,
        ),
      ),
    );
  }
}

/// Une ligne du journal : qui (nom ou numéro), l'issue (icône + couleur),
/// l'heure, et en sous-titre la règle qui a décidé
/// (« Messagerie : en rendez-vous »).
class LigneJournal extends StatelessWidget {
  const LigneJournal({
    super.key,
    required this.appel,
    this.afficherNom = true,
    this.onTap,
  });

  final Appel appel;

  /// false dans la fiche d'un contact : on affiche la date à la place du nom.
  final bool afficherNom;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = presenter(appel);
    final masque = estNumeroMasque(appel.numero);
    final contact = masque ? null : Services.contactDe(appel.numero);
    final titre = !afficherNom
        ? libelleJour(appel.debut, DateTime.now())
        : masque
        ? 'Numéro masqué'
        : contact?.nom ?? appel.numero;
    final heure = heureMinute(appel.debut);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: onTap != null,
        child: Material(
          color: Couleurs.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
              child: Row(
                children: [
                  // Icône de l'issue dans un rond de sa couleur
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: p.couleur.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(p.icone, color: p.couleur, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      titre,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: Couleurs.texte,
                                      ),
                                    ),
                                  ),
                                  if (contact?.estDans(GroupeContact.favori) ??
                                      false)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 6),
                                      child: Icon(
                                        Icons.star_rounded,
                                        size: 18,
                                        color: Couleurs.signal,
                                      ),
                                    ),
                                  if (contact?.estDans(GroupeContact.bloque) ??
                                      false)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 6),
                                      child: Icon(
                                        Icons.block_rounded,
                                        size: 17,
                                        color: Couleurs.rouge,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              heure,
                              style: const TextStyle(
                                fontSize: 15,
                                color: Couleurs.texteDoux,
                                fontFeatures: chiffresFixes,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: p.issue,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: p.couleur,
                                ),
                              ),
                              if (p.motif != null)
                                TextSpan(text: ' : ${p.motif}'),
                            ],
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.3,
                            color: Couleurs.texteDoux,
                            fontFeatures: chiffresFixes,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!masque)
                    IconButton(
                      tooltip: 'Rappeler',
                      onPressed: () => appelerDepuis(context, appel.numero),
                      icon: const Icon(
                        Icons.call_rounded,
                        color: Couleurs.encre,
                        size: 22,
                      ),
                    )
                  else
                    const SizedBox(width: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
