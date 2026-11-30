import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../theme.dart';
import '../widgets/en_tete_page.dart';
import 'regle_screen.dart';

/// Paramètres : Ne pas déranger, compte SIP… (d'autres réglages viendront).
class ParametresScreen extends StatelessWidget {
  const ParametresScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        const EnTetePage(
          titre: 'Paramètres',
          sousTitre: 'Réglages du gestionnaire d’appels',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TitreSection('Disponibilité'),
              Carte(
                child: StreamBuilder<List<Regle>>(
                  stream: Services.regles.surveiller(),
                  builder: (context, snapshot) {
                    final actif =
                        Services.nePasDerangerActif(snapshot.data ?? const []);
                    return SwitchListTile(
                      value: actif,
                      onChanged: Services.definirNePasDeranger,
                      secondary: Icon(
                        actif
                            ? Icons.do_not_disturb_on_rounded
                            : Icons.do_not_disturb_off_rounded,
                        color: actif ? Couleurs.signal : Couleurs.texteDoux,
                      ),
                      title: const Text('Ne pas déranger'),
                      subtitle: const Text(
                          'Tous les appels vont sur la messagerie, sauf les favoris'),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Carte(
                child: StreamBuilder<List<Regle>>(
                  stream: Services.regles.surveiller(),
                  builder: (context, snapshot) {
                    final actif =
                        Services.renvoiCollegueActif(snapshot.data ?? const []);
                    return SwitchListTile(
                      value: actif,
                      onChanged: Services.definirRenvoiCollegue,
                      secondary: Icon(
                        Icons.phone_forwarded_rounded,
                        color: actif ? Couleurs.signal : Couleurs.texteDoux,
                      ),
                      title: const Text('Renvoyer vers un collègue'),
                      subtitle: const Text(
                          'Tous les appels sont renvoyés vers le '
                          '${Services.numeroCollegue}, sauf les favoris'),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              const TitreSection('Règles'),
              const _ListeRegles(),
              const SizedBox(height: 24),
              const TitreSection('Compte'),
              Carte(
                child: ListenableBuilder(
                  listenable: Services.etat,
                  builder: (context, _) {
                    final (couleur, texte) =
                        etatConnexionAffiche(Services.etat.connexion);
                    return ListTile(
                      leading: const Icon(Icons.dns_rounded),
                      title: const Text('Serveur SIP'),
                      subtitle: Row(
                        children: [
                          Icon(Icons.circle, size: 9, color: couleur),
                          const SizedBox(width: 6),
                          Text(texte),
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => ouvrirConnexionSip(context),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'D’autres réglages arriveront ici : horaires, calendrier…',
                  style: TextStyle(color: Couleurs.texteDoux, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Liste des règles de l'utilisateur, dans l'ordre où le moteur les teste.
/// Interrupteur = activer / couper ; clic = modifier ; bouton = créer.
class _ListeRegles extends StatelessWidget {
  const _ListeRegles();

  @override
  Widget build(BuildContext context) {
    return Carte(
      child: StreamBuilder<List<Regle>>(
        stream: Services.regles.surveiller(),
        builder: (context, snapshot) {
          final regles = [...?snapshot.data]
            ..sort((a, b) => a.priorite.compareTo(b.priorite));
          return Column(
            children: [
              for (final regle in regles) ...[
                ListTile(
                  onTap: () => ouvrirRegle(context, regle: regle),
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: Couleurs.fond,
                    child: Text(
                      '${regle.priorite}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Couleurs.texteDoux,
                      ),
                    ),
                  ),
                  title: Text(regle.nom),
                  subtitle: Text(resumeRegle(regle)),
                  trailing: Switch(
                    value: regle.active,
                    onChanged: (actif) => Services.regles
                        .enregistrer(regle.copyWith(active: actif)),
                  ),
                ),
                const Divider(height: 1, color: Couleurs.trait),
              ],
              ListTile(
                onTap: () => ouvrirRegle(context),
                leading: const Icon(Icons.add_rounded, color: Couleurs.signal),
                title: const Text(
                  'Nouvelle règle',
                  style: TextStyle(
                    color: Couleurs.signal,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
