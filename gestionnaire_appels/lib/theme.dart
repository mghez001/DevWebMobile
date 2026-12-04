import 'package:flutter/material.dart';

import 'models/modeles.dart';

/// =====================================================================
///  Direction artistique « Encre & Signal »
///   - Encre : bleu nuit profond pour la barre latérale et l'écran
///     d'appel (sérieux, « standard téléphonique »).
///   - Papier : fond ivoire chaud, cartes blanches arrondies.
///   - Signal : violet, réservé à la marque et à la sélection.
///   - Une couleur par ACTION du moteur, partout (journal, règles,
///     agenda, carte de statut) : voir [couleurDe] et [iconeDe].
///       sonner = vert · messagerie = orange · rejeter = rouge ·
///       rediriger = bleu
///   - Toutes les couleurs de texte passent le contraste AA (≥ 4,5:1)
///     sur blanc et sur le fond ivoire (lisible au vidéoprojecteur).
///   - Chiffres à chasse fixe (heures, numéros).
/// =====================================================================
class Couleurs {
  Couleurs._();

  static const encre = Color(0xFF161A2E);
  static const encreClair = Color(0xFF262B4D);
  static const fond = Color(0xFFF4F2EE);
  static const surface = Colors.white;
  static const trait = Color(0xFFE2DED5);
  static const texte = Color(0xFF1D2033);
  static const texteDoux = Color(0xFF555A70);

  /// Couleur de la marque et de la sélection (aucune action n'est violette).
  static const signal = Color(0xFF5B3FD0);

  // Couleurs des actions (ne pas les utiliser pour autre chose).
  static const vert = Color(0xFF18794E);
  static const orange = Color(0xFFB4500A);
  static const rouge = Color(0xFFC9302C);
  static const bleu = Color(0xFF2457C5);

  /// État intermédiaire (connexion en cours, appel sortant qui sonne).
  static const ambre = Color(0xFFA15C07);
}

/// Couleur d'une action du moteur, la même dans toute l'appli.
Color couleurDe(TypeAction action) => switch (action) {
  TypeAction.sonner => Couleurs.vert,
  TypeAction.messagerie => Couleurs.orange,
  TypeAction.rejeter => Couleurs.rouge,
  TypeAction.rediriger => Couleurs.bleu,
};

/// Icône d'une action du moteur, la même dans toute l'appli.
IconData iconeDe(TypeAction action) => switch (action) {
  TypeAction.sonner => Icons.ring_volume_rounded,
  TypeAction.messagerie => Icons.voicemail_rounded,
  TypeAction.rejeter => Icons.block_rounded,
  TypeAction.rediriger => Icons.phone_forwarded_rounded,
};

/// Nom court d'une action (« Messagerie », « Renvoi »…).
String libelleDe(TypeAction action) => switch (action) {
  TypeAction.sonner => 'Sonner',
  TypeAction.messagerie => 'Messagerie',
  TypeAction.rejeter => 'Rejeter',
  TypeAction.rediriger => 'Renvoi',
};

/// Chiffres à chasse fixe (heures, durées, numéros).
const chiffresFixes = [FontFeature.tabularFigures()];

/// Couleur d'avatar stable à partir d'un nom ou d'un numéro.
Color couleurAvatar(String cle) {
  const palette = [
    Color(0xFF33658A),
    Color(0xFF2F4858),
    Color(0xFF7D5BA6),
    Color(0xFF8A4B14),
    Color(0xFF1F7A70),
    Color(0xFF9E3B38),
    Color(0xFF4D5A61),
  ];
  final somme = cle.codeUnits.fold<int>(0, (a, b) => a + b);
  return palette[somme % palette.length];
}

/// Style commun des champs de saisie.
InputDecoration champ(String libelle, {IconData? icone}) {
  return InputDecoration(
    labelText: libelle,
    prefixIcon: icone == null ? null : Icon(icone, size: 22),
    filled: true,
    fillColor: Couleurs.fond,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  );
}

/// Bandeau court en bas de l'écran après une action
/// (« Règle enregistrée », « Contact ajouté »…).
void confirmer(BuildContext context, String texte) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(texte), duration: const Duration(seconds: 3)),
    );
}

ThemeData construireTheme() {
  final schema = ColorScheme.fromSeed(seedColor: Couleurs.signal).copyWith(
    primary: Couleurs.signal,
    onPrimary: Colors.white,
    secondary: Couleurs.encre,
    onSecondary: Colors.white,
    surface: Couleurs.surface,
    onSurface: Couleurs.texte,
    onSurfaceVariant: Couleurs.texteDoux,
    error: Couleurs.rouge,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: schema);

  // Textes de base à 16 px au moins (vidéoprojecteur).
  final textes = base.textTheme
      .copyWith(
        bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 17),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 16),
        bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 14),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w800,
        ),
        labelLarge: base.textTheme.labelLarge?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        labelMedium: base.textTheme.labelMedium?.copyWith(fontSize: 14),
      )
      .apply(bodyColor: Couleurs.texte, displayColor: Couleurs.texte);

  // Zones tactiles d'au moins 48 px, même dans Chrome (sinon « compact »).
  const tailleMin = Size(48, 48);

  return base.copyWith(
    textTheme: textes,
    scaffoldBackgroundColor: Couleurs.fond,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    dividerTheme: const DividerThemeData(color: Couleurs.trait, thickness: 1),
    appBarTheme: const AppBarTheme(
      backgroundColor: Couleurs.fond,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Couleurs.texte,
      elevation: 0,
    ),
    listTileTheme: const ListTileThemeData(
      minVerticalPadding: 10,
      subtitleTextStyle: TextStyle(fontSize: 15, color: Couleurs.texteDoux),
      titleTextStyle: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: Couleurs.texte,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Couleurs.encre,
      foregroundColor: Colors.white,
      elevation: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: tailleMin,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: tailleMin,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: tailleMin),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Couleurs.surface,
      indicatorColor: Couleurs.signal.withValues(alpha: 0.14),
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (etats) => TextStyle(
          fontSize: 13,
          fontWeight: etats.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
          color: etats.contains(WidgetState.selected)
              ? Couleurs.signal
              : Couleurs.texteDoux,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (etats) => IconThemeData(
          color: etats.contains(WidgetState.selected)
              ? Couleurs.signal
              : Couleurs.texteDoux,
        ),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Couleurs.encre,
      contentTextStyle: TextStyle(fontSize: 16, color: Colors.white),
    ),
  );
}
