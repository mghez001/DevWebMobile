import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestionnaire_appels/main.dart';
import 'package:gestionnaire_appels/models/modeles.dart';
import 'package:gestionnaire_appels/screens/appel_entrant_screen.dart';
import 'package:gestionnaire_appels/screens/liste_regles_screen.dart';
import 'package:gestionnaire_appels/screens/regle_screen.dart';
import 'package:gestionnaire_appels/theme.dart';
import 'package:gestionnaire_appels/services/moteur_regles.dart';
import 'package:gestionnaire_appels/services/services.dart';
import 'package:gestionnaire_appels/widgets/barre_laterale.dart';
import 'package:gestionnaire_appels/widgets/carte_statut.dart';

/// L'accueil sur téléphone (360 px) et sur grand écran (1280 px) :
/// carte de statut, réglages rapides, 5 onglets, aucun débordement.
/// Lancer : flutter test test/accueil_test.dart
void main() {
  setUpAll(() {
    // Le SipService crée un lecteur audio WebRTC (plugin natif) :
    // on répond à sa place, l'appli ne se connecte à rien.
    final messager =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messager.setMockMethodCallHandler(
      const MethodChannel('FlutterWebRTC.Method'),
      (_) async => {'textureId': 1},
    );
    messager.setMockMethodCallHandler(
      const MethodChannel('FlutterWebRTC/Texture1'),
      (_) async => null,
    );
    Services.initialiserPourTests();
  });

  setUp(() {
    // 10:00 : aucune règle par défaut ne s'applique (hors horaires = 18h → 9h).
    Services.simulerHeure(const Heure(10, 0));
  });

  tearDown(() async {
    Services.heureReelle();
    await Services.definirNePasDeranger(false);
    await Services.effacerDemo();
  });

  Future<void> afficher(WidgetTester tester, Size taille) async {
    tester.view.physicalSize = taille;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GestionnaireAppelsApp());
    await tester.pump();
  }

  String phrase(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('phrase-statut'))).data!;

  testWidgets('360x800 : statut, réglages rapides, 5 onglets en bas',
      (tester) async {
    await afficher(tester, const Size(360, 800));

    expect(tester.takeException(), isNull, reason: 'aucun débordement');
    expect(find.byType(CarteStatut), findsOneWidget);
    expect(phrase(tester), 'Ça sonne (heure simulée 10:00)');
    expect(find.text('Ne pas déranger'), findsOneWidget);
    expect(find.text('Renvoi au collègue'), findsOneWidget);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    for (final (_, _, libelle) in ongletsAccueil) {
      expect(find.widgetWithText(NavigationDestination, libelle),
          findsOneWidget);
    }
    expect(find.byType(BarreLaterale), findsNothing);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('360x800 : « Ne pas déranger » en un geste', (tester) async {
    await afficher(tester, const Size(360, 800));

    await tester.tap(find.text('Ne pas déranger'));
    await tester.pump();
    await tester.pump();

    expect(phrase(tester), 'Ne pas déranger : messagerie (heure simulée 10:00)');
    expect(find.text('Ne pas déranger activé'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('360x800 : un rendez-vous de démo change le statut',
      (tester) async {
    await afficher(tester, const Size(360, 800));

    final rdv = await Services.creerRendezVousDemo();
    await tester.pump();
    await tester.pump();

    final fin = '${rdv.fin.hour.toString().padLeft(2, '0')}:'
        '${rdv.fin.minute.toString().padLeft(2, '0')}';
    expect(phrase(tester),
        'En rendez-vous jusqu’à $fin : messagerie + SMS (heure simulée 10:00)');
    expect(tester.takeException(), isNull);
  });

  testWidgets('1280x800 : barre latérale, pas de barre du bas',
      (tester) async {
    await afficher(tester, const Size(1280, 800));

    expect(tester.takeException(), isNull);
    expect(find.byType(BarreLaterale), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(CarteStatut), findsOneWidget);
  });

  testWidgets('360x800 : les 5 onglets et l’éditeur de règle, sans débordement',
      (tester) async {
    await afficher(tester, const Size(360, 800));

    for (final (_, _, libelle) in ongletsAccueil) {
      await tester.tap(find.widgetWithText(NavigationDestination, libelle));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'onglet $libelle');
    }

    // Onglet Règles : ouvrir la règle « Hors horaires ».
    final horsHoraires = find.text('Hors horaires');
    await tester.scrollUntilVisible(
      horsHoraires,
      200,
      scrollable: find.descendant(
        of: find.byType(ListeReglesScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(horsHoraires);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RegleScreen), findsOneWidget);
    // Le premier Scrollable est la liste du formulaire (les champs de
    // texte ont aussi le leur).
    final formulaire = find
        .descendant(
          of: find.byType(RegleScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    for (final bloc in ['Qui', 'Quand', 'Alors']) {
      await tester.scrollUntilVisible(find.text(bloc), 200,
          scrollable: formulaire);
      expect(find.text(bloc), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'bloc $bloc');
    }
    expect(tester.takeException(), isNull, reason: 'éditeur de règle');
  });

  for (final taille in const [Size(360, 800), Size(1280, 720)]) {
    testWidgets('appel entrant ${taille.width.toInt()} px : sans Overlay, '
        'boutons et messages rapides visibles', (tester) async {
      tester.view.physicalSize = taille;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Comme dans CoucheAppels : posé AU-DESSUS du Navigator, donc sans
      // Overlay. Un Tooltip ou un dialogue ici ferait échouer le test.
      await tester.pumpWidget(MaterialApp(
        theme: construireTheme(),
        builder: (_, _) => AppelEntrantScreen(
          appel: AppelEntrant(
            idAppel: 'test',
            numero: '0612345678',
            recuLe: DateTime(2026, 12, 16, 10),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.text('0612345678'), findsOneWidget);
      expect(find.text('Décrocher'), findsOneWidget);
      expect(find.text('Raccrocher'), findsOneWidget);
      expect(find.text('Je suis en réunion, je vous rappelle.'), findsOneWidget);
      expect(find.byType(Tooltip), findsNothing);

      // Boutons larges et bien séparés.
      Rect bouton(String libelle) => tester.getRect(find
          .ancestor(of: find.text(libelle), matching: find.byType(InkWell))
          .first);
      final decrocher = bouton('Décrocher');
      final raccrocher = bouton('Raccrocher');
      expect(decrocher.left - raccrocher.right, greaterThanOrEqualTo(32));
      expect(decrocher.width, greaterThanOrEqualTo(120));
      expect(decrocher.height, greaterThanOrEqualTo(48));
    });
  }

  group('phrase de statut', () {
    Decision par(Regle r) =>
        Decision(action: r.action, regle: r, explication: r.nom);

    test('aucune règle → « Ça sonne »', () {
      expect(phraseStatut(Decision.parDefaut), 'Ça sonne');
    });

    test('rendez-vous → heure de fin + SMS', () {
      expect(
        phraseStatut(par(MoteurDeRegles.regleEnRendezVous),
            finRendezVous: DateTime(2026, 12, 16, 15, 30)),
        'En rendez-vous jusqu’à 15:30 : messagerie + SMS',
      );
    });

    test('hors horaires en heure simulée', () {
      expect(
        phraseStatut(par(MoteurDeRegles.regleHorsHoraires()),
            heureSimulee: DateTime(2026, 12, 16, 19, 0)),
        'Hors horaires : messagerie + SMS (heure simulée 19:00)',
      );
    });

    test('renvoi vers le collègue', () {
      const renvoi = Regle(
        id: Services.idRenvoiCollegue,
        nom: 'Renvoi vers le collègue (500)',
        priorite: 1,
        condition: ConditionRegle(),
        action: ActionRegle(type: TypeAction.rediriger, cible: '500'),
      );
      expect(phraseStatut(par(renvoi)), 'Renvoi vers le collègue (500)');
    });
  });
}
