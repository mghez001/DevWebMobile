import 'package:flutter/material.dart';

import '../models/modeles.dart';
import '../services/services.dart';
import '../theme.dart';
import '../widgets/en_tete_page.dart';
import '../widgets/formats.dart';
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
              const TitreSection('Mode démo'),
              const _ModeDemo(),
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

/// Simuler l'heure : montrer « hors horaires » ou « le week-end » en pleine
/// journée. Seul le moteur de règles voit l'heure simulée.
/// Données de démo : un rendez-vous ou des vacances en cours (onglet Agenda).
class _ModeDemo extends StatelessWidget {
  const _ModeDemo();

  static const _jours = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  static Future<void> _demo(
    BuildContext context,
    Future<String> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final texte = await action();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texte)));
  }

  Future<void> _choisirHeure(BuildContext context) async {
    final m = Services.maintenant();
    final choix = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m.hour, minute: m.minute),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (choix == null) return;
    Services.simulerHeure(Heure(choix.hour, choix.minute), jour: m.weekday);
  }

  @override
  Widget build(BuildContext context) {
    return Carte(
      child: ValueListenableBuilder<Duration?>(
        valueListenable: Services.decalageHeure,
        builder: (context, decalage, _) {
          final actif = decalage != null;
          final m = Services.maintenant();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                value: actif,
                onChanged: (oui) => oui
                    ? Services.simulerHeure(const Heure(19, 0))
                    : Services.heureReelle(),
                secondary: Icon(
                  Icons.schedule_rounded,
                  color: actif ? Couleurs.signal : Couleurs.texteDoux,
                ),
                title: const Text('Simuler l’heure'),
                subtitle: const Text(
                    'Les règles se comportent comme s’il était l’heure choisie '
                    '(le journal garde l’heure réelle)'),
              ),
              if (actif)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (var j = 1; j <= 7; j++)
                        PuceFiltre(
                          libelle: _jours[j - 1],
                          actif: m.weekday == j,
                          onTap: () => Services.simulerHeure(
                              Heure(m.hour, m.minute),
                              jour: j),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _choisirHeure(context),
                        icon: const Icon(Icons.edit_rounded, size: 16),
                        label: Text('${Heure(m.hour, m.minute)}'),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 1, color: Couleurs.trait),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _demo(context, () async {
                        final e = await Services.creerRendezVousDemo();
                        return 'Rendez-vous en cours jusqu’à '
                            '${heureMinute(e.fin)} (onglet Agenda)';
                      }),
                      icon: const Icon(Icons.event_busy_rounded, size: 16),
                      label: const Text('Rendez-vous en cours'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _demo(context, () async {
                        final e = await Services.creerVacancesDemo();
                        return 'Vacances en cours, retour le '
                            '${deuxChiffres(e.fin.day)}/'
                            '${deuxChiffres(e.fin.month)} (onglet Agenda)';
                      }),
                      icon: const Icon(Icons.beach_access_rounded, size: 16),
                      label: const Text('Vacances en cours'),
                    ),
                    TextButton.icon(
                      onPressed: () => _demo(context, () async {
                        final n = await Services.effacerDemo();
                        return n == 0
                            ? 'Aucune donnée de démo à effacer'
                            : 'Données de démo effacées ($n)';
                      }),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text('Effacer les données de démo'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
