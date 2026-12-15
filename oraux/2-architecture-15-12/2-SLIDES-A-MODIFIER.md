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
---

<!-- _paginate: false -->

# Où placer la décision d'un appel ?

## Téléphone, serveur SIP ou cloud : l'architecture du Call Manager

Architecture logicielle · 15 décembre 2026
Dimitri · Mathieu · Mattis · Noussayba

---

<!-- footer: 1 · Accroche et problème · Dimitri -->

# Le Call Manager en une minute

<style scoped>table { font-size: 1.05em; }</style>

L'appli filtre les appels entrants avec des **règles** écrites par l'utilisateur.

| Qui | Quand | → Alors |
|---|---|---|
| un inconnu | le week-end | messagerie |
| un collègue | pendant une réunion | rejet + SMS « je rappelle à 15h » |

Actions : sonner · messagerie · rejeter · rediriger (ou « sonner 20 s, puis… »)

<span class="cle">Le moteur</span> teste les règles par priorité : la première qui correspond gagne. Aucune ? Le téléphone sonne.

---

# Notre premier gros bug

Notre règle : « si personne ne décroche, **sonner 20 s**, puis messagerie ».

En test : messagerie au bout de **10 s**.

Le code de l'appli était juste. La cause était dans le serveur :

```
; extensions.conf (avant)
exten => _[45]XX,1,Dial(PJSIP/${EXTEN},10)
 same => n,VoiceMail(${EXTEN}@default,u)
```

---

# Deux cerveaux

<style scoped>table { font-size: 1.05em; }</style>

| L'appli | Asterisk |
|---|---|
| décide avec ses règles : 20 s | décide avec son minuteur : 10 s |
| ne sait pas qu'Asterisk décide | ne sait pas que l'appli décide |

Changer 10 en 30 aurait seulement **déplacé** le bug.

<span class="cle">La vraie question : qui décide ?</span>

En entreprise : une **source unique de vérité** (*single source of truth*) par décision.

---

# La question de cet oral

<span class="cle">Où placer la décision d'un appel entrant ?</span>
Sur le **téléphone** (Flutter) · dans le **serveur SIP** (Asterisk) · dans le **cloud** (Cloud Functions)

| | Partie | Par |
|---|---|---|
| **1** | Notre archi lue avec le cours | Mathieu |
| **2** | Les 4 options comparées | Mattis |
| **3** | Notre choix : l'hybride et les Cloud Functions | Dimitri |
| **4** | Limites, ouvertures et conclusion | Noussayba · Dimitri |

---

<!-- footer: 2 · Notre archi lue avec le cours · Mathieu -->

# Le style Sense-Compute-Control

Pour les applis qui **orchestrent des entités en réseau** :

| Sources | → | Contextes | → | Contrôleurs | → | Actions |
|---|---|---|---|---|---|---|
| captent | | calculent une info utile | | décident | | agissent sur les entités |

Analogie : un thermostat. Le capteur mesure, on calcule « trop froid », le thermostat décide, le radiateur chauffe.

---

# Le Call Manager en Sense-Compute-Control

| Rôle | Dans le Call Manager |
|---|---|
| **Sources** | INVITE reçu d'Asterisk, agenda, contacts, historique, horloge |
| **Contexte** | `ContexteDecision` + moteur de règles → une `Decision` |
| **Contrôleur** | le Gestionnaire applique la décision |
| **Actions** | 302 vers la messagerie, rejet 486/603, sonnerie, SMS SIP |

Chaque brique a **un seul rôle** : le moteur calcule sans rien toucher, le Gestionnaire agit sans rien calculer.

---

# Notre appli en DiaSpec

Le langage de conception du cours, appliqué au Call Manager :

```
context Decision as Decision {
  when provided invite from ServeurSip;
  get evenements from Agenda;
  get contacts from Carnet;
  always publish;
}
controller Gestionnaire {
  when provided Decision;
  do Rediriger, Rejeter on ServeurSip;
  do Sonner on Ecran;
}
```

<!-- Idée : même grammaire que l'exemple Cooker Alert du cours. Le contexte = le moteur, le contrôleur = le Gestionnaire. -->

---

# À l'intérieur aussi, un seul décideur

![bg right:48% contain](schema-archi.png)

- **① ②** l'appel arrive : *sources*
- **③ ④** le Gestionnaire rassemble les données
- **⑤** le **moteur** décide : *contexte*
- **⑥** le **Gestionnaire** applique : *contrôleur*

<span class="cle">Le moteur décide sans rien toucher, le Gestionnaire agit sans rien décider.</span>

<!-- Idée : c'est le même principe que pour tout l'oral (une décision, un seul décideur), mais au niveau des briques de l'appli. Vert = avant la décision, orange = après. -->

---

# Un appel, pas à pas

![h:500](schema-timeline.png)

<!-- Idée : l'ordre des dépendances. Le Gestionnaire est le seul qui parle à tout le monde ; le moteur ne connaît ni SIP ni les repositories, il reçoit tout dans le ContexteDecision. -->

---

# Pourquoi ce découpage

| Décision | Dans le code | Ce que ça apporte |
|---|---|---|
| Moteur **pur** | `decider(appel, contexte)` → `Decision`, l'heure est passée en paramètre | **19 tests** sans serveur ni écran |
| Dépendances par **interfaces** | le Gestionnaire ne connaît que `SipService` | un faux SIP pour tester, le vrai en prod |
| Un **contrat commun** | `modeles.dart` : les objets échangés | 4 personnes en parallèle |
| Un seul point d'**assemblage** | `services.dart` crée et relie les briques | remplacer une brique = une ligne |

---

# Remplacer une brique : une ligne

```dart
// services.dart (simplifié) : injection de dépendances « à la main »
static final SipService sip = SipServiceUa();   // en test : un faux
static final CalendrierRepository calendrier = kIsWeb
    ? CalendrierRepositoryMemoire()     // Chrome : agenda en mémoire
    : CalendrierRepositoryTelephone();  // Android : vrai agenda
```

C'est ce qui permettra en partie 4 de **déplacer** la décision sans tout réécrire.

<!-- Idée : le Gestionnaire ne sait pas s'il parle au vrai agenda ou à une liste en mémoire. Lien avec le cours : composants à interface explicite et dépendances explicites. -->

---

# Composants et connecteurs

| Connecteur (vocabulaire du cours) | Chez nous |
|---|---|
| Appel de procédure | Gestionnaire → moteur de règles |
| Événements (publish-subscribe) | les `Stream`s entre SipServiceUa, Gestionnaire, écran |
| Distribution | SIP sur WebSocket, appli ↔ Asterisk |
| Flux | la voix en RTP |
| Adaptateur | SipServiceUa enveloppe la bibliothèque `sip_ua` |

---

# Le déploiement

```
 Téléphone / navigateur                    Serveur (Docker)
┌────────────────────────┐   SIP sur    ┌──────────────────────┐
│  Appli Flutter         │  WebSocket   │  Asterisk            │
│  ─ moteur de règles    │◀────────────▶│  ─ route les appels  │
│  ─ Gestionnaire        │              │  ─ messagerie vocale │
│  ─ écrans              │◀════════════▶│  ─ relaie la voix    │
└────────────────────────┘  voix (RTP)  └──────────────────────┘
        L'appli décide.            Asterisk route et relaie.
```

---

# Asterisk, un broker d'entités

Le cours sur les entités en réseau : un **broker** où les entités s'enregistrent et se découvrent.

- Un téléphone s'annonce par `REGISTER`
- Il apparaît, disparaît : Asterisk sait toujours où le joindre
- Entités **hétérogènes** : navigateur, Android, softphone

Deux autres notions du cours :
- **MVC** : `EtatAppels` (modèle) ↔ écrans (vue) ↔ Gestionnaire (contrôle)
- **Mini-DSL** : nos règles disent *quoi* (« inconnu + week-end → messagerie »), le moteur sait *comment*

<!-- Transition : « Notre décision vit sur le téléphone. Mais était-ce le bon endroit ? » -->

---

<!-- footer: 3 · Les options · Mattis -->

# 5 critères pour juger

1. **Latence** : un appel se traite en moins d'une seconde
2. **Appli éteinte** : que se passe-t-il si le téléphone est éteint ?
3. **Vie privée** : agenda et contacts sont personnels
4. **Testabilité** : vérifier les règles sans tout lancer
5. **Partage** : une liste commune de démarcheurs, par exemple

---

# Option 1 · Tout sur le téléphone (notre version)

| Pour | Contre |
|---|---|
| rapide | appli éteinte = plus de décision |
| agenda et contacts restent locaux | rien de partagé entre utilisateurs |
| moteur testable seul | |

---

# Option 2 · Tout dans Asterisk

```
exten => _[45]XX,1,GotoIf($[${STRFTIME(,,%H)} >= 22]?messagerie)
 same => n,Dial(PJSIP/${EXTEN},20)
 ...
```

| Pour | Contre |
|---|---|
| marche même téléphone éteint | pas d'accès à l'agenda ni aux contacts du téléphone |
| | dialplan peu lisible, peu testable |

---

# Option 3 · Tout dans le cloud

Une Cloud Function appelée **à chaque appel**.

| Pour | Contre |
|---|---|
| règles partagées entre appareils | **cold start** sur le chemin critique |
| | dépendance au fournisseur |
| | données personnelles envoyées dehors |

**Cold start** : une fonction inutilisée depuis un moment met du temps à démarrer, parfois plusieurs secondes. Pour un appel qui sonne, c'est rédhibitoire.

---

# Option 4 · Hybride

Chaque endroit fait **ce qu'il fait le mieux**.

| Pour | Contre |
|---|---|
| le meilleur de chaque endroit | plus de briques à maintenir |
| chaque brique a un rôle clair | |

→ c'est notre choix (partie 4)

---

# Le cycle de vie d'un appel

```
            INVITE reçu / construire le contexte, appeler le moteur
  Arrivé ──────────────────────────────────────────────▶ Décision
                                                            │
     [rejeter] / 486 ou 603 ◀───────────────────────────────┤
     [messagerie] / 302 vers vm400 ◀────────────────────────┤
                                                            ▼ [sonner] / écran + minuteur
                                                          Sonne
     décroché / 200 OK ─────────────────────────────▶ EnCours
     [minuteur ≥ 20 s] / 302 vers vm400      ◀ décision de l'appli
     [Dial ≥ 60 s] / VoiceMail               ◀ filet d'Asterisk
```

Avant : ces deux dernières transitions **se faisaient concurrence** (20 s contre 10 s).

<!-- Transition : « Alors, où avons-nous mis la décision ? Un peu partout, mais chacun à sa place. » -->

---

<!-- footer: 4 · Le choix hybride et les Cloud Functions · Dimitri -->

# Notre choix : chacun à sa place

<style scoped>table { font-size: 1.05em; }</style>

| Où | Rôle | Pourquoi là |
|---|---|---|
| **Téléphone** | **décide** à chaque appel | rapide, a l'agenda et les contacts |
| **Asterisk** | **route**, relaie la voix, **filet** à 60 s | toujours allumé, mais ne décide plus |
| **Cloud** | **partage** une liste de numéros indésirables | seul endroit commun à tous |

```
; extensions.conf (aujourd'hui)
; 60 s = simple filet de securite : c est l appli qui decide
 same => n,Dial(PJSIP/${EXTEN},60)
```

---

# Le serverless en une slide

Une **Cloud Function** : du code déposé dans le cloud, exécuté seulement quand on l'appelle.

- **FaaS** (Function as a Service) : les fonctions (Google Cloud Functions, AWS Lambda)
- **BaaS** (Backend as a Service) : les services autour (Firestore, Firebase Auth)

Analogie : **un taxi plutôt qu'une voiture**. Pas d'entretien, on paie la course… mais il met un peu de temps à arriver.

---

# Ce que dit le cours, ce que ça implique

<style scoped>table { font-size: 1.05em; }</style>

| Propriété | Conséquence pour nous |
|---|---|
| **Sans état** | les données vont dans une base (Firestore) |
| **Cold start** | **jamais sur le chemin critique** d'un appel |
| **Opérations sensibles côté serveur** | ce qu'un client pourrait truquer se fait dans la fonction |

---

# La Cloud Function prévue : signalerNumero

1. L'utilisateur signale un numéro
2. L'appli appelle `signalerNumero`
3. La fonction vérifie l'authentification, compte les signalements de personnes **différentes**, écrit dans Firestore
4. Chaque appli garde une **copie locale**, mise à jour en arrière-plan
5. Pendant un appel, le moteur lit la copie locale : **zéro appel réseau**

Pourquoi une fonction serveur ? Un client modifié pourrait signaler n'importe quel numéro en masse.

<p class="petit">Statut : évolution prévue, pas encore codée. L'archi est prête à la recevoir.</p>

---

# Avant / après en Sense-Compute-Control

<style scoped>table { font-size: 1.05em; }</style>

| | Sources | Contexte | Contrôleur | Actions |
|---|---|---|---|---|
| **Avant** | INVITE, agenda, contacts, historique, horloge | moteur | Gestionnaire | 302, rejet, sonnerie |
| **Après** | … <span class="cle">+ liste partagée</span> (copie locale) | moteur | Gestionnaire | 302, rejet, sonnerie |

Une **source de plus**, rien d'autre ne change : le découpage tient.

---

<!-- footer: 5 · Limites · Noussayba -->

# Les limites de notre choix

- **Appli fermée = plus de décision** → filet d'Asterisk à 60 s. Parade : notification push pour réveiller l'appli
- **Données en mémoire** → perdues au redémarrage, mais derrière une interface, prêtes pour une base
- **Un seul appareil** → règles non synchronisées (autre usage de Firestore)
- **Un monolithe** → ce que le cours recommande pour démarrer : un **monolithe modulaire**, d'où l'on extrait des services ensuite

---

<!-- footer: 5 · Ouvertures · Dimitri -->

# Les grands acteurs font le même choix

- **Google** (Pixel) : les appels suspects analysés **sur le téléphone**, rien ne sort de l'appareil
- **Truecaller** (500 M d'utilisateurs) : une liste de numéros indésirables **partagée dans le cloud**
- **Le nom du cours** : *Orchestrating Networked Entities*. Décider, c'est choisir **qui orchestre**
- **En entreprise** : « client, serveur ou cloud ? ». Notre grille de 5 critères se réutilise

<p class="petit">Sources : security.googleblog.com (nov. 2024) · communiqué Truecaller</p>

---

<!-- footer: Conclusion · Noussayba -->

# Retour aux deux cerveaux

Le bug des 10 s : deux décideurs qui s'ignoraient.

La réponse n'a pas été un chiffre, mais un principe :

<span class="cle">Une décision, un seul décideur.</span>

Le téléphone décide, Asterisk route et rattrape, le cloud partage.

---

<!-- footer: "" -->
<!-- _paginate: false -->

# Merci

Questions ?
