---
marp: true
theme: default
paginate: true
size: 16:9
style: |
  section { font-size: 26px; }
  pre, code { font-size: 0.78em; }
  h1 { color: #1e3a5f; }
  h2 { color: #1e3a5f; }
  .petit { font-size: 0.75em; color: #666; }
  .bien { color: #1b7f3b; font-weight: bold; }
  .bug { color: #c0392b; font-weight: bold; }
  .vuln { color: #8e44ad; font-weight: bold; }
---

<!-- _paginate: false -->

# Peut-on faire confiance à notre code ?

## Revue de code du Call Manager (Dart / Flutter)

Langages à scripts · 14 décembre 2026
Dimitri · Mathieu · Mattis · Noussayba

---

<!-- footer: Accroche · Dimitri -->

# 23h. Ta règle « nuit » est active.

Tout part sur la messagerie… sauf les **favoris**, qui sonnent toujours.

Ton téléphone sonne : **« Maman »**.

Sauf que ce n'est pas Maman.

<!-- Raconter la scène, laisser 2 secondes de silence avant la dernière phrase. -->

---

# Le numéro affiché est écrit par l'appelant

En SIP, le numéro est une simple ligne de texte (en-tête `From`).
Notre propre serveur le fait déjà, pour nos tests :

```
; extensions.conf
exten => 9400,1,Set(CALLERID(num)=0162123456)
 same => n,Dial(PJSIP/400)
```

Remplacez `0162123456` par le numéro de Maman… et la règle « nuit » est contournée.

<!-- On reviendra à cette scène en F4 et en conclusion. -->

---

# Le Call Manager en une slide

- L'appli **décide seule** du sort d'un appel entrant : sonner, messagerie ou rejet
- Selon **qui** appelle, **quand**, l'**agenda** et les **règles** de l'utilisateur
- Flutter / Dart côté appli, Asterisk (Docker) côté serveur

<p class="petit">Le trajet d'un appel et l'architecture sont traités dans les oraux Dev web et Archi.</p>

---

# Notre grille de lecture

| <span class="bien">Bonnes pratiques</span> | <span class="bug">Erreurs</span> | <span class="vuln">Vulnérabilités</span> |
|---|---|---|
| lisibilité, robustesse, élégance | ce qui plante ou se tait | ce qu'un attaquant exploite |

4 fragments, dans l'ordre où un appel les traverse :

1. **F1** le moteur qui décide
2. **F2** le code qui applique la décision
3. **F3** le traducteur SIP
4. **F4** la configuration

---

<!-- footer: F1 · Le moteur de règles · Mathieu -->

# F1 · Le moteur de règles

```dart
Decision decider(AppelEntrant appel, ContexteDecision ctx) {
  final systeme = reglesSysteme(appel, ctx);   // 1. règles système
  if (systeme != null) return systeme;
  for (final regle in regles) {                  // 2. règles de l'utilisateur
    if (conditionVerifiee(regle.condition, appel, ctx)) return Decision(...);
  }
  return Decision.parDefaut;                     // 3. sinon : on laisse sonner
}
```

<p class="petit">services/moteur_regles.dart</p>

<!-- Le cœur de l'appli : un appel + le contexte en entrée, une décision en sortie. -->

---

# <span class="bien">✔ Une fonction pure, donc testable</span>

```dart
// 1. On fabrique une situation : mercredi 23h, une règle « nuit »
final situation = ContexteDecision(maintenant: mercredi23h, regles: [nuit]);
// 2. On appelle decider
final d = moteur.decider(appelDe('300'), situation);
// 3. On vérifie la réponse
expect(d.action.type, TypeAction.messagerie);
```

- L'heure est **donnée** à `decider`, pas lue par elle
- Même entrée → même sortie, aucun effet de bord
- **19 tests**, sans téléphone ni serveur

<!-- En entreprise : on peut modifier une règle sans peur de tout casser. -->

---

# <span class="bug">✘ La règle qui ne se déclenche jamais</span>

```dart
bool appelRepeteCorrespond(ConditionRegle c, AppelEntrant appel, ContexteDecision ctx) {
  if (c.appelRepeteDans == null) return true;
  return false; // TODO                                  ◀ toujours faux
}
```

- La règle « rappel dans les 3 min = urgence » est proposée… mais jamais appliquée
- Aucune erreur, aucun message
- Le test qui l'aurait vu est désactivé : `skip`

**Un oubli qui ne plante pas est plus dangereux qu'un crash.**

---

# <span class="bug">Correctif, en direct</span>

```dart
return appelsDe(appel.numero, ctx.maintenant.subtract(c.appelRepeteDans!), ctx)
    .isNotEmpty;
```

1. On enlève le `skip` → `flutter test` → **rouge**
2. On corrige la ligne
3. On relance → **vert**

<!-- Démo dans VS Code. Vidéo de secours prête. -->

---

# <span class="bug">⚠ Le `!` : « fais-moi confiance »</span>

Avant :
```dart
if (c.jours == null) return true;
return c.jours!.contains(ctx.maintenant.weekday);    ◀ plante si le test bouge
```

Après (pattern Dart 3, vu en cours) :
```dart
if (c.jours case final jours?) return jours.contains(ctx.maintenant.weekday);
return true;
```

Le compilateur vérifie lui-même que `jours` n'est pas null.

---

# <span class="vuln">Faille · Un message qui en dit trop</span>

```dart
static const regleVacances = Regle(
  condition: ConditionRegle(siVacances: true),   // appelant = tous, par défaut
  action: ActionRegle(messageTexte: 'Je suis en vacances. Retour le {retour}.'),
);
```

N'importe quel numéro, même inconnu, reçoit « en vacances, retour le 24/12 ».

**Parade** : message détaillé pour les contacts seulement
```dart
condition: ConditionRegle(siVacances: true, appelant: TypeAppelant.contacts),
```
Principe : **minimisation des données** (RGPD).

<!-- Transition : « Le moteur décide bien. Mais qui applique la décision, et que se passe-t-il quand ça rate ? » -->

---

<!-- footer: F2 · La gestion d'erreurs · Dimitri -->

# F2 · `_executer()` applique la décision

```dart
Future<void> _executer(AppelEntrant appel, Decision decision, DateTime maintenant) async {
  final action = decision.action;
  if (action.envoyerMessageSip && action.messageTexte != null) {
    await sip.envoyerMessage(appel.numero, action.messageTexte!);   // SMS éventuel
  }
  switch (action.type) {
    case TypeAction.sonner:     ...   // écran + minuteur de 20 s
    case TypeAction.rejeter:    await sip.rejeter(appel.idAppel, code: action.codeSip);
    case TypeAction.rediriger:  ...   // 302 vers un autre numéro
    case TypeAction.messagerie: await sip.rediriger(appel.idAppel, cibleMessagerie);
  }
}
```

<p class="petit">services/gestionnaire_appels.dart</p>

<!-- Le moteur décide, _executer agit. Si elle rate, l'appelant reste en suspens. -->

---

# <span class="bien">✔ Exhaustif et prudent</span>

- `switch` **exhaustif** sur l'enum : si un cas manque, ça ne compile pas
- **Repli prudent** si une règle est mal remplie :

```dart
case TypeAction.rediriger:
  final cible = action.cible;
  if (cible == null) {
    // Règle mal configurée : on laisse sonner plutôt que de perdre l'appel.
    _aSonner.add(appel);
    return;
  }
```

→ **dégradation gracieuse** : en cas de doute, l'issue la moins grave.

---

# <span class="bug">✘ Le SMS envoyé avant l'action</span>

```dart
await sip.envoyerMessage(appel.numero, texte);   // ① peut lever une exception
...
await sip.rediriger(appel.idAppel, 'vm400');     // ② jamais exécuté si ① plante
```

→ l'appelant entend sonner **60 s** (le filet d'Asterisk), rien dans le journal

Correctif : le SMS est un bonus, l'appel passe avant
```dart
try {
  await sip.envoyerMessage(appel.numero, texte);
} catch (e) {
  print('SMS non envoyé : $e');
}
```

<!-- DÉMO (1 min 30) : flutter test test/gestionnaire_appels_test.dart → ROUGE (attendu [vm400], obtenu []).
On ajoute le try/catch dans _executer (gestionnaire_appels.dart) → on relance → VERT.
Phrase : « On remplace le vrai SipService par un faux dont l'envoi de SMS échoue toujours. Le test vérifie qu'on renvoie quand même l'appel en messagerie. »
Note : rejeterAvecMessage() protège déjà le rejet avec un finally → une incohérence dans notre propre code. -->

---

# <span class="bug">✘ L'erreur asynchrone perdue</span>

```dart
_minuteurs[appel.idAppel] = Timer(delai, () {
  if (_decroches.contains(appel.idAppel)) return;
  _executer(appel, Decision(action: ensuite, ...), _horloge());   ◀ pas de await
});
```

- `_executer()` renvoie un `Future` que personne n'attend
- Si la redirection plante : aucune trace, appel sans issue
- = une **Promise rejetée sans `.catch`** (cours JavaScript)

```dart
_executer(...).catchError((e) => _journaliserErreur(appel, e));
```

---

# <span class="bug">✘ Le `catch` qui avale tout</span>

```dart
try {
  await _traiterAppelSansGarde(appel);
} catch (e, pile) {
  print('[GA] ERREUR pendant le traitement de $appel : $e');   ◀ et ensuite ?
}
```

L'erreur est vue… mais l'appel reste bloqué.

**Correctif** : en cas d'erreur, appliquer la décision par défaut (laisser sonner).

---

# <span class="vuln">Faille · Le SMS automatique, amplificateur</span>

- `_executer()` envoie un SMS **au numéro annoncé** par l'appelant
- Avec l'usurpation de l'accroche : nos messages partent vers le numéro choisi par l'attaquant, à chaque appel

**Parade** : limiter les SMS par numéro et par heure, n'envoyer qu'aux appelants authentifiés.

<!-- Transition : « Toutes ces erreurs viennent du réseau. Voyons le code qui parle au réseau. » -->

---

<!-- footer: F3 · L'asynchrone · Mattis -->

# F3 · `SipServiceUa`, le traducteur SIP

- Traduit les **callbacks** de `sip_ua` en objets du projet, publiés dans des `Stream`s
- Exécute les ordres du Gestionnaire : décrocher, rejeter, rediriger

→ du **code de colle** entre deux composants : le rôle même d'un langage de script.

<p class="petit">services/sip/sip_service_ua.dart</p>

---

# <span class="bien">✔ Adaptateur et Completer</span>

`class SipServiceUa implements SipService` : le reste de l'appli ne connaît que l'interface.

```dart
final attente = Completer<String>();
_prochainSortant = attente;              // complété plus tard dans callStateChanged
await _helper.call(_uri(numero), ...);
return attente.future.timeout(const Duration(seconds: 5));
```

= le `new Promise((resolve) => ...)` du cours JavaScript, avec un `timeout`.

---

# <span class="bug">✘ Le micro ouvert deux fois</span>

```dart
Future<MediaStream> _ouvrirMicro() async {
  return _micro ??= await navigator.mediaDevices.getUserMedia({'audio': true});
}
```

Deux appels presque simultanés → les deux voient `_micro == null` → deux ouvertures.

**Race condition**, même avec un seul thread : chaque `await` rend la main.

**Correctif** : garder le `Future`, pas son résultat.
```dart
Future<MediaStream>? _microEnCours;
Future<MediaStream> _ouvrirMicro() =>
    _microEnCours ??= navigator.mediaDevices.getUserMedia({'audio': true});
```

<!-- DÉMO (1 min) : flutter test test/demo_f3_micro_test.dart → ROUGE (« le micro a été ouvert 2 fois »).
Dans le test, on commente la version actuelle et on décommente le correctif (Ctrl+/) → on relance → VERT.
Phrase : « On ne peut pas ouvrir un vrai micro dans un test : on reproduit les mêmes lignes avec un faux micro qui met 100 ms à s'ouvrir, et on lance deux appels en même temps. » -->

---

# <span class="bug">✘ Deux erreurs discrètes</span>

Un enum testé comme du texte :
```dart
final entrant = call.direction.toString().toLowerCase().contains('incoming');
```
→ `call.direction == Direction.incoming`, vérifié par le compilateur.

Un échec qui se fait passer pour un succès :
`_terminer()` attrape tout et fait un `debugPrint` → le journal écrit « redirigé » même si la redirection a échoué.
→ laisser l'erreur remonter jusqu'au Gestionnaire (F2).

---

# <span class="vuln">Faille · La connexion en clair</span>

```dart
String get urlWebSocket => 'ws://$serveur:$portWebSocket/ws';   // modeles.dart
reglages.webSocketSettings.allowBadCertificate = true;       // sip_service_ua.dart
```

- `ws://` : identifiant, mot de passe SIP et messages lisibles sur le Wi-Fi
- `allowBadCertificate` : un faux serveur serait accepté

**Parade** : `wss://` sur le port 8089, **déjà activé** côté Asterisk, avec un vrai certificat.

<!-- Transition : « On chiffre la connexion. Mais encore faut-il que les clés soient bien gardées. » -->

---

<!-- footer: F4 · Configuration et secrets · Noussayba -->

# F4 · La configuration

Les fichiers qui **assemblent** et **font tourner** le projet.

| Côté application (Dart) | Côté serveur (Asterisk) |
|---|---|
| `services.dart` : branche les services entre eux | `pjsip.conf` : les comptes SIP et leurs mots de passe |
| `pubspec.yaml` : les dépendances | `extensions.conf` : les règles d'appel du serveur (plan de numérotation) |
| | `keys/` : les clés du chiffrement TLS |

<!-- « Je vais parler de la configuration : pas une fonction cette fois, mais les fichiers qui assemblent l'appli et le serveur. Côté appli, services.dart crée un seul exemplaire de chaque service et les branche au gestionnaire d'appels (injection de dépendances à la main) ; pubspec.yaml liste les dépendances. Côté serveur, pjsip.conf déclare les comptes, extensions.conf dit quoi faire selon le numéro appelé, et les clés servent au chiffrement. C'est dans cette configuration qu'on trouve nos failles les plus graves. » -->

---

# <span class="bien">✔ Un environnement reproductible</span>

```yaml
sip_ua:                    # pubspec.yaml
  git:
    url: https://github.com/flutter-webrtc/dart-sip-ua.git
    ref: 7128d9020f475cd0224315a6c9d21ee8d12c8e77
```

- `sip_ua`, la bibliothèque SIP, est fixée sur un **commit précis**
- Asterisk tourne dans un **conteneur Docker**
- → toute l'équipe a **exactement les mêmes versions**

<p class="petit">Petit défaut : le paquet flutter_contacts est déclaré, mais utilisé nulle part.</p>

<!-- « Plus de "ça marche chez moi mais pas chez toi". » -->

---

# <span class="vuln">Faille 1 · Les mots de passe</span>

```dart
static const compteParDefaut = CompteSip(   // services.dart
  serveur: '127.0.0.1',
  utilisateur: '400',
  motDePasse: '400',                         // écrit en dur
);
```
```
[400]                 ; pjsip.conf
type=auth
username=400
password=400          ; idem pour 300, 500, 600
```

`bind=0.0.0.0` (pjsip.conf) : le serveur accepte tout le réseau → sur le même Wi-Fi, n'importe qui s'enregistre comme **400**.

**Parade** : aucun mot de passe dans le code, l'utilisateur le saisit à la connexion ; côté serveur, un mot de passe long et différent par compte.

---

# <span class="vuln">Faille 2 · La clé privée dans Git</span>

```
$ git ls-files | grep key
gestionnaire_appels/serveur_asterisk/configuration/keys/asterisk.key
```

- La clé privée **prouve l'identité** de notre serveur (TLS)
- Qui clone le dépôt peut **se faire passer pour notre serveur**
- La retirer dans un nouveau commit ne suffit pas : elle reste dans l'**historique**

**Parade** : nouvelle clé gardée hors de Git (`.gitignore`), historique nettoyé, scan des secrets avant chaque push.

---

# <span class="vuln">Faille 3 · L'usurpation, en direct</span>

```
exten => 9401,1,Set(CALLERID(num)=0612345678)  ; extensions.conf
 same => n,Dial(PJSIP/400)
```

**Démo** : 23h, règle « Hors horaires »… et pourtant « Maman » sonne.

- Le numéro de l'appelant n'est qu'un **texte** dans l'en-tête `From`
- Le moteur le croit : favori → **sonne toujours**

**Parade** : ne croire qu'une identité **garantie** (par Asterisk pour nos comptes, par l'opérateur pour l'extérieur).

<!-- Vidéo de secours prête. Transition : « Et dans le vrai réseau téléphonique ? » -->

---

<!-- footer: Bilan et ouvertures · Dimitri -->

# Bilan

| | Bonne pratique | Erreur | Vulnérabilité |
|---|---|---|---|
| **F1** moteur | fonction pure, 19 tests | TODO silencieux, `!` | fuite d'info |
| **F2** `_executer` | `switch` exhaustif, repli | SMS avant l'action, `Future` perdu, `catch` muet | SMS amplificateur |
| **F3** `SipServiceUa` | adaptateur, `Completer` | race sur le micro, enum en texte | `ws://` en clair |
| **F4** config | versions épinglées | paquets inutilisés | mots de passe, clé, usurpation |

**Le fil commun : un programme qui se tait quand il échoue.**

---

# Ouvertures

- **Les outils** : `dart analyze` (règle `unawaited_futures`), scan de secrets, push protection GitHub → à chaque commit, en entreprise
- **Le vrai réseau** : depuis octobre 2024, l'ARCEP impose aux opérateurs l'**authentification des numéros** (MAN, standard STIR/SHAKEN) → notre parade, à l'échelle d'un pays
- **Le nom du module** : nos bugs sont surtout dans le **code de colle**, là où travaille un langage de script

---

<!-- footer: Conclusion · Noussayba -->

# Conclusion : retour à 23h

- Identité garantie par le serveur → le faux « Maman » n'est plus reconnu → **messagerie**
- Correctifs de F2 et F3 → **aucun appel ne reste sans issue**

**Une appli qui décide à votre place doit être plus exigeante que vous.**

---

<!-- footer: "" -->
<!-- _paginate: false -->

# Merci

Questions ?
