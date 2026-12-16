---
marp: true
theme: default
paginate: true
size: 16:9
style: |
  section { font-size: 26px; }
  pre, code { font-size: 0.8em; }
  h1, h2 { color: #1e3a5f; }
  table { font-size: 0.85em; }
  .petit { font-size: 0.75em; color: #666; }
  .cle { color: #1e3a5f; font-weight: bold; }
  .question { font-size: 1.6em; color: #1e3a5f; font-weight: bold; text-align: center; margin-top: 1.5em; }
---

<!-- _paginate: false -->

# Le Call Manager

## Un téléphone qui décide quoi faire de chaque appel

Dev web et mobile · 16 décembre 2026
Dimitri · Matthieu · Mattis · Noussayba

---

<!-- footer: 1 · Accroche · Dimitri -->

# Mardi, 14h

Vous êtes en réunion client. En une heure, votre téléphone sonne **4 fois** :

- un numéro **inconnu**
- votre **mère**
- un **démarcheur**
- quelqu'un qui **rappelle en boucle**

<span class="cle">Que devrait faire votre téléphone pour chacun ?</span>

<!-- Raconter sans lire. Laisser une seconde de silence après la question. -->

---

# Le Call Manager

<style scoped>h1 { margin-bottom: 0.2em; } p { margin: 0.3em 0; } ul { margin: 0.1em 0; font-size: 0.8em; } li { margin: 0; } .deux-col { display: flex; gap: 1.2em; align-items: flex-start; } .deux-col table { font-size: 0.75em; margin: 0; } .deux-col > div:last-child { flex: 1; } .deux-col pre { font-size: 0.62em; margin: 0; } .deux-col pre code { font-size: 1em; }</style>

<span class="cle">Exemple de règle</span>

<div class="deux-col">
<div>

| Qui | Quand | → Alors |
|---|---|---|
| un inconnu | le week-end | messagerie |

</div>
<div>

```dart
// Une vraie règle du code (moteur_regles.dart)
Regle(nom: 'En rendez-vous', priorite: 5,
  condition: ConditionRegle(
    siCalendrierOccupe: true),            // Quand
  action: ActionRegle(
    type: TypeAction.messagerie,          // → Alors
    messageTexte: '… disponible à {fin}'))
```

</div>
</div>

<span class="cle">Les 5 mots de la suite</span>
- **Règle** : Qui + Quand → Alors
- **Moteur** : teste les règles par priorité, la 1ʳᵉ qui correspond gagne (aucune ? ça sonne)
- **Journal** : affiche la règle qui a décidé chaque appel
- **SIP** : le protocole des appels (comme HTTP pour le web)
- **Asterisk** : notre opérateur téléphonique (dans Docker)

<!-- Idée : poser les 5 mots avant la démo, pour que tout le reste s'y raccroche. Transition : les 4 questions du sujet, montrées en direct. -->

---

# Le plan

<style scoped>.deux-col { display: flex; gap: 1.2em; align-items: flex-start; margin-top: 0.6em; } .deux-col table { font-size: 0.72em; margin: 0; } .encadre { flex: 1; border: 2px solid #1e3a5f; border-radius: 10px; padding: 0.5em 0.9em; font-size: 0.75em; } .encadre ol { margin: 0.3em 0 0 0; padding-left: 1.3em; } .encadre li { margin: 0.25em 0; }</style>

<div class="deux-col">
<div>

| | Par | Partie |
|---|---|---|
| **1** | les 4 | Démo : contacts · réunion · notification · blocage **→** |
| **2** | Matthieu | Comment ça marche : du schéma au code |
| **3** | Mattis | Expérience télécom |
| **4** | Noussayba | Compétences acquises |
| **5** | Dimitri | Améliorations, ouvertures et conclusion |

</div>
<div class="encadre">

<span class="cle">Les 4 questions du sujet</span>

1. L'appelant est-il dans les **contacts** ?
2. L'appel tombe-t-il pendant une **réunion** ?
3. Comment **notifier** l'appel ?
4. Faut-il **bloquer** l'appelant ?

</div>
</div>

---

<!-- footer: 2 · Démo 1 · Matthieu -->

<div class="question">L'appelant est-il dans les contacts ?</div>
 
---
 
# Démo 1 : contacts et favoris
 
1) Un **inconnu** (le 500) appelle → l'écran d'appel s'affiche, on décroche
2) On ajoute le 500 en **Favori** + on active **Ne pas déranger**
3) Le 500 rappelle → **ça sonne quand même**
4) Onglet **Règles** : Qui / Quand / Alors, modifiables
   Le favori est une **règle système** : il passe avant tout
 
**Journal** : « Décroché · … · favori (…) : sonne toujours »


<!-- Onglet 1 = 400 (reçoit), onglet 2 = 500 (appelle). -->

---

<!-- footer: 2 · Démo 2 · Noussayba -->

<div class="question">L'appel tombe-t-il pendant une réunion ?</div>

---

# Démo 2 : le rendez-vous

1) ⚙ Paramètres → Mode démo → **Rendez-vous en cours**
2) L'accueil annonce : « En rendez-vous jusqu'à **15:30** : messagerie + SMS »
3) Le **500** appelle → **messagerie**, et il reçoit :
   « … Je serai de nouveau disponible à **15:30**. … »
4) Onglet **Agenda** : « Réunion (démo) »

**Journal** : « Messagerie : en rendez-vous »

<!-- Avant la démo : Contacts → 500 → décocher Favori (sinon il sonne toujours, à cause de la démo 1). -->

---

# Ce qui s'est passé

**Agenda** → un événement « occupé » en cours → règle **« En rendez-vous »** → **messagerie + SMS**

- **15:30 n'est pas écrit en dur** : le message contient `{fin}`, remplacé par l'heure de fin du rendez-vous
- Sur Android, l'appli lit le **vrai agenda** du téléphone (paquet `device_calendar`) ; en démo, un rendez-vous simulé

---

<!-- footer: 2 · Démo 3 · Dimitri -->

<div class="question">Comment notifier l'appel ?</div>

---

# Démo 3 : trois façons de notifier

1) **L'écran plein** : nom en très gros, Décrocher / Raccrocher larges et séparés
2) **Le message rapide** : « Je suis en réunion, je vous rappelle. »
   → appel refusé, **bandeau chez l'appelant** + onglet Messages
3) **La messagerie vocale** : message déposé sur Asterisk

Notifier, c'est aussi **prévenir l'appelant**.
Même si le message n'arrive pas, l'appel est quand même refusé.


---

<!-- footer: 2 · Démo 4 · Mattis -->

<div class="question">Faut-il bloquer l'appelant ?</div>

---

# Démo 4 : bloquer

| Appel | Ce que fait l'appli |
|---|---|
| `9400` : démarcheur (0162…) | préfixe ARCEP → messagerie, **ne sonne pas** |
| `8400` : numéro masqué | annonce « appels masqués non acceptés » |
| 4 appels sans réponse | messagerie + **bloqué 2 h** |
| contact dans le groupe Bloqué | messagerie |

Pas une simple liste noire : des **familles** d'appels indésirables.

<span class="petit">Seuil anti-harcèlement : 3 appels sans réponse en 30 min (choix d'équipe)</span>

---

<!-- footer: 3 · Du schéma au code · Matthieu -->

# Comment ça marche

![bg right:42% contain](schema-archi.png)

On suit **un seul appel** : celui du rendez-vous (démo 2).

Asterisk → **SipService** → **GestionnaireAppels** → **MoteurDeRegles** → Decision → exécution

<span class="cle">Le SipService parle SIP sans rien décider.
Le moteur décide sans parler SIP.
Le Gestionnaire fait le lien.</span>

---

# Le parcours de l'appel

```
500         Asterisk              SipServiceUa            Gestionnaire       Moteur
 |-INVITE 400 ->|                       |                       |               |
 |              |-INVITE (WebSocket) -->|                       |               |
 |              |                       |-AppelEntrant -------->|               |
 |              |                       |                       |-decider() --->|
 |              |                       |                       |<--- Decision -|
 |              |                       |<--- message + renvoi -|               |
 |              |<------ MESSAGE + 302 -|                       |               |
 |<------- SMS -|                       |                       |               |
```

---

# ① L'appel arrive dans un Stream

```dart
_appelsEntrants.add(AppelEntrant(idAppel: id,
    numero: normaliserNumero(call.remote_identity ?? ''),
    recuLe: DateTime.now()));
```

Un **Stream** = un tuyau : on pousse (`add`), on s'abonne (`listen`).
Le SipService **ne sait pas qui écoute**.

<p class="petit">En C : une liste de callbacks appelés à chaque événement</p>

---

# ② Le Gestionnaire demande la décision

```dart
final ctx = ContexteDecision(contacts: contacts.tous,
    evenements: calendrier.tous, maintenant: maintenant, ...);
final decision = moteur.decider(appel, ctx);
await _executer(appel, decision, maintenant);
```

Le moteur reçoit **tout en paramètre** et ne va rien chercher lui-même
→ testable sans serveur ni écran.

---

# ③ L'écran se met à jour tout seul

```dart
_gestionnaire.appelsASonner.listen((appel) {
  appelQuiSonne = appel;
  notifyListeners();
});
```

Décision « sonner » (le favori de la démo 1) : on ne dessine pas l'écran, on change l'**état**, Flutter rappelle `build()`.
→ **inversion de contrôle**

**Web et mobile** : la même base de code dans Chrome et sur Android.

---

<!-- footer: 4 · Expérience télécom · Mattis -->

# SIP en une minute

SIP ressemble à HTTP : requêtes + réponses à 3 chiffres.

| Requête | Rôle |
|---|---|
| `REGISTER` | « je suis joignable ici » |
| `INVITE` | appeler |
| `MESSAGE` | envoyer un texte |

SIP **négocie** l'appel. La voix passe à côté, en **RTP**.

---

# Les codes qu'on a utilisés

| Code | Sens | Dans la démo |
|---|---|---|
| **200** OK | on décroche | démo 1 |
| **302** Moved Temporarily | « appelle plutôt ce numéro » | messagerie `vm400`, collègue |
| **486** Busy Here | occupé | message rapide |
| **603** Decline | refus net | rejet |

<span class="cle">L'appli répond au serveur avec un code. Asterisk applique la suite.</span>

---

# WebSocket, WebRTC, Asterisk

- Un navigateur ne fait pas d'**UDP** (port 5060) → SIP **dans une WebSocket** (port 8088)
- La voix : **WebRTC** (RTP en dessous)
- **Asterisk** = notre opérateur : enregistre, route (dialplan), messagerie vocale

```
exten => _[45]XX,1,NoOp(Appel vers ${EXTEN})
 same => n,Dial(PJSIP/${EXTEN},60)
```

<span class="petit">60 s = filet de sécurité : c'est l'appli qui décide au bout de 20 s</span>

---

# Ce qui a coincé

- **Micro partagé** entre deux onglets → écho : casque + test d'écho au `100`
- **`ws://` en clair** refusé par défaut sur Android → autorisé dans le manifeste
- **Numéro masqué** : arrive comme « anonymous », pas comme un numéro vide
- **Lire une trace SIP** (`pjsip set logger on`) pour comprendre un appel qui échoue

---

<!-- footer: 5 · Compétences acquises · Noussayba -->

# Ce qu'on a appris · 1. Programmation

- Partis de **zéro** en Dart et Flutter
- Penser en **widgets et en état** : on change l'état, l'écran se redessine tout seul
- L'**asynchrone** (`async` / `await`) : partout dès qu'on parle à un serveur
- Les **tests unitaires** du moteur : ajouter une règle sans en casser une autre

<span class="cle">Preuve : plus de 40 tests automatiques, dont « en réunion → messagerie avec heure de fin », celui de la démo 2.</span>

---

# Ce qu'on a appris · 2. Travail en groupe

- **Git** : une branche par fonctionnalité, puis une pull request pour la fusionner
- Un **contrat commun** : `modeles.dart` définit les objets que toutes les briques s'échangent

```dart
class Contact { ... }     class Appel { ... }
class Regle { ... }       class ContexteDecision { ... }
```

- Tant que le contrat ne bouge pas, chacun avance sur **sa brique** sans bloquer les autres

---

# Ce qu'on a appris · 3. Télécom et outils

- **SIP et Asterisk** : comprendre un protocole et configurer un vrai serveur téléphonique (Mattis l'a montré)
- **Docker** : le serveur se lance en une commande, `./lancer.sh`, identique chez tous
- **Les assistants IA** : utiles pour écrire du code, mais on a appris à **relire et tester** ce qu'ils produisent

<span class="cle">Preuve : l'oral de Langages à scripts, où l'on a montré les bugs trouvés en relisant notre code.</span>

---

<!-- footer: 6 · Améliorations et ouvertures · Dimitri -->

# Ce qu'on ajouterait

1) **Le vrai téléphone** : arrière-plan Android, réveil par notification push
2) **La persistance** : contacts, règles et journal sont en mémoire
3) **Deux règles prévues** : « appel répété = urgence », « déjà en ligne → occupé »
4) **Une liste partagée de démarcheurs** : une **Cloud Function** `signalerNumero`

<span class="petit">Où placer cette logique : c'est notre oral d'architecture</span>

---

# Ça existe sur les vrais téléphones

- **Android 10+ : `CallScreeningService`** : une appli examine l'appel **avant qu'il sonne** (laisser passer, rejeter, silencieux)
  → notre moteur se brancherait derrière
- **iOS 26 : filtrage des appels** : l'iPhone demande à l'inconnu son nom et la raison de l'appel
  → notre message rapide, dans l'autre sens
- **En entreprise** : Asterisk est un vrai standard (PBX) ; routage par règles = centres d'appels, Teams Phone

---

<!-- footer: "" -->

# Mardi, 14h

✓ Votre réunion n'a pas été interrompue
✓ Votre mère a pu vous joindre
✓ Le démarcheur n'a jamais fait sonner votre téléphone
✓ Celui qui rappelait en boucle est bloqué 2 h

<span class="cle">Votre téléphone n'a pas seulement sonné ou pas : il a décidé.</span>

**Merci ! Vos questions ?**
