# Gestionnaire d'appels

Application Flutter de téléphonie SIP qui **décide toute seule quoi faire d'un appel entrant** :
le faire sonner, le rejeter, le renvoyer vers un collègue ou la messagerie vocale, envoyer un message
à l'appelant… selon **qui** appelle, **quand**, et ce qu'on a choisi de **répondre**.

**Stack** : Flutter / Dart · [sip_ua](https://github.com/flutter-webrtc/dart-sip-ua) (SIP + WebRTC) · Asterisk 16 (conteneur Docker)
**Présentation** : mercredi 16 décembre 2026

**Sommaire** : [État](#état-du-projet) · [Démarrage rapide](#démarrage-rapide) · [Android](#lancer-sur-android) · [Reste à faire](#reste-à-faire--cibler-la-démo) · [Architecture](#architecture) · [Parcours d'un appel](#parcours-dun-appel-entrant) · [Moteur de règles](#le-moteur-de-règles) · [Structure](#structure-du-dépôt) · [Tests](#tests) · [Équipe](#travailler-en-équipe)

## État du projet

*Au 04/12/2026* · ✅ sur `main` · 🚧 partiel · ⏳ à faire

**Testé de bout en bout** (appli + Asterisk, deux onglets) : appel et décision du moteur, journal,
messagerie vocale, message rapide reçu par l'appelant, annonce pour les numéros masqués.

### Qui appelle

| Fonctionnalité      | Exemple                                                  | État                       | Où                                           |
| ------------------- | -------------------------------------------------------- | -------------------------- | -------------------------------------------- |
| Favoris             | Un favori sonne toujours, même en « Ne pas déranger »    | ✅                          | `reglesSysteme`                              |
| Contacts bloqués    | Groupe « Bloqué » → messagerie                           | ✅                          | `reglesSysteme`                              |
| Numéros masqués     | Annonce « les appels masqués ne sont pas acceptés »      | ✅                          | `reglesSysteme` + extension `annonce-masque` |
| Démarchage          | Préfixes ARCEP (0162, 0163, 0270…) → messagerie          | ✅                          | `regleNumerosIndesirables`                   |
| Anti-harcèlement    | Trop d'appels sans réponse en 30 min → bloqué 2 h        | ✅ seuil à 3                 | `reglesSysteme`                              |
| Règles par appelant | « Les inconnus → messagerie », « groupe pro → collègue » | ✅                          | `appelantCorrespond`                         |
| Déjà en ligne       | 2ᵉ appel pendant une communication → occupé (486)        | ⏳                          | `reglesSysteme`                              |

### Quand

| Fonctionnalité             | Exemple                                                                         | État                                             | Où                                          |
| -------------------------- | ------------------------------------------------------------------------------- | ------------------------------------------------ | ------------------------------------------- |
| En rendez-vous             | Événement en cours → messagerie + SMS « disponible à {fin} »                    | ✅ moteur · lu dans l'agenda du téléphone (pas encore testé sur Android) | `calendrierCorrespond`, `regleEnRendezVous` |
| Participant au rendez-vous | L'appelant est dans la réunion en cours                                         | ✅ moteur                                         | `calendrierCorrespond`                      |
| Jours de la semaine        | « Le week-end → messagerie »                                                    | ✅                                                | `jourCorrespond`                            |
| Plage horaire              | 18h → 9h → messagerie + SMS                                                     | ✅                                                | `plageCorrespond`, `regleHorsHoraires`      |
| Vacances                   | Événement « vacances » / « congé » → messagerie + SMS « de retour le {retour} » | ✅                                                | `vacancesCorrespond`, `regleVacances`       |
| Agenda du téléphone        | Lire le calendrier Android                                                      |  ✅  lecture de l'agenda Android faite · onglet Agenda créé · pas encore testé sur Android                          | CalendrierRepositoryTelephone, AgendaScreen       |

### Réponse

| Fonctionnalité | Exemple | État | Où |
|---|---|---|---|
| Sonner | Écran plein avec Décrocher / Raccrocher | ✅ | `AppelEntrantScreen`, `EtatAppels` |
| Rejeter | Réponse SIP 603 (refus) ou 486 (occupé) | ✅ | `SipService.rejeter` |
| Message rapide | Bouton sur l'écran d'appel : message à l'appelant + rejet 486 | ✅ | `EtatAppels.refuserAvecMessage` |
| SMS automatique | Une règle envoie un message à l'appelant (`envoyerMessageSip`) | ✅ | `GestionnaireAppels`, contexte `[messages]` |
| Messages reçus | Onglet Messages, pastille et bandeau | ✅ | `SipServiceUa.onNewMessage`, `MessagesScreen` |
| Messagerie vocale | 302 vers `vm` + compte connecté → `VoiceMail()` | ✅ | `extensions.conf` (`_vm[45]XX`) |
| Message personnalisé | Variables `{fin}`, `{nom}`, `{retour}` | ✅ | `resoudreTexte` |
| Rediriger vers un collègue | 302 vers un autre numéro (interrupteur *Paramètres* → *Renvoyer vers un collègue*, vers le 500) | ✅ | `SipService.rediriger`, `Services.definirRenvoiCollegue` |
| Sonner puis renvoyer | Sonner 20 s (par défaut), puis messagerie : c'est l'appli qui décide, le `Dial` d'Asterisk (60 s) n'est qu'un filet | ✅ | `GestionnaireAppels.sonnerieParDefaut` |
| Appel répété = urgence | 2ᵉ appel du même numéro en 3 min → sonne | ⏳ | `appelRepeteCorrespond` |

### Interface

Pensée **téléphone d'abord** (rien ne déborde à 360 px) et **lisible au vidéoprojecteur**
(textes ≥ 16 px, contraste AA, zones tactiles ≥ 48 px). Thème clair seulement.

| Écran | Ce qu'il montre | État |
|---|---|---|
| Navigation | 5 onglets : Journal, Messages, Contacts, Agenda, Règles. Moins de 700 px : barre en bas ; au-delà : barre latérale. Clavier = bouton rond, sur tous les onglets. Pastille des messages non lus | ✅ |
| Accueil (Journal) | **Carte de statut** : ce qui arrive maintenant à un appel d'inconnu, en une phrase (« En rendez-vous jusqu'à 15:30 : messagerie + SMS »), calculée par le moteur. Dessous, **Ne pas déranger** et **Renvoi au collègue** en un geste | ✅ |
| Journal | Chaque appel : qui, l'issue (icône + couleur), l'heure, et la règle qui a décidé (« Messagerie : en rendez-vous »). Filtres avec compteurs | ✅ |
| Règles | Onglet à part entière : liste dans l'ordre du moteur, activer, créer, modifier. Éditeur en trois blocs **Qui / Quand / Alors** | ✅ |
| Appel entrant | Nom ou numéro en très gros, Décrocher (vert) et Raccrocher (rouge) larges et séparés, messages rapides visibles | ✅ |
| Paramètres | Engrenage ⚙ de l'en-tête : Ne pas déranger, renvoi, **Mode démo** (section repliable : heure simulée, rendez-vous et vacances de démo), compte SIP | ✅ |
| Messages, Contacts, Agenda | Listes vides avec un bouton d'action ; bandeau de confirmation après chaque action | ✅ |
| Android | | ⏳ **jamais lancé** (tout est testé dans Chrome) |

**Une couleur par action**, partout (journal, règles, agenda, carte de statut), définie une seule fois
dans `theme.dart` (`couleurDe`, `iconeDe`) : 🟩 sonner · 🟧 messagerie · 🟥 rejeter · 🟦 renvoyer.

## Démarrage rapide

### Prérequis

| Outil | Vérifier |
|---|---|
| Flutter (SDK Dart ≥ 3.13) | `flutter --version` |
| Chrome ou Chromium | `flutter doctor` → ligne « Chrome » au vert |
| Docker (ou Podman avec la commande `docker`) | `docker --version` |
| make | `make --version` |

> **Linux avec Chromium** : `export CHROME_EXECUTABLE=/usr/bin/chromium` dans votre `.bashrc` / `.zshrc`.

### Lancer

```bash
cd gestionnaire_appels
./lancer.sh          # Asterisk + sa console dans une 2e fenêtre + appli sur http://localhost:8080
./lancer.sh chrome   # variante : un seul onglet Chrome, avec rechargement à chaud
```

La 1ʳᵉ fois, le script construit l'image Asterisk. **Ctrl+C** arrête l'appli **et** Asterisk.
Sans le script : `make` (puis `make run`) dans `serveur_asterisk/`, et
`flutter run -d web-server --web-port 8080` dans `gestionnaire_appels/`.

**Console Asterisk** : `docker exec -it asterisk asterisk -r`

| Après avoir modifié… | Taper |
|---|---|
| `extensions.conf`, `pjsip.conf` | `core reload` |
| `voicemail.conf` | `voicemail reload` |
| `modules.conf` | redémarrer le conteneur |

Commandes utiles : `voicemail show users` (messages déposés), `pjsip show contacts` (qui est connecté),
`pjsip set logger on` (voir passer le SIP).

### Comptes et numéros de test

| Numéro | Rôle |
|---|---|
| 400 | L'appli (connexion automatique au démarrage, mot de passe `400`) |
| 500 | 2ᵉ onglet de l'appli (mot de passe `500`) |
| 600 | 3ᵉ onglet de l'appli (mot de passe `600`), pour appeler le 400 quand le 500 sert de cible |
| 300 | Linphone ou autre client SIP classique (UDP 5060) |
| 100 | Test d'écho : on entend sa propre voix |
| 8400 | Appelle le 400 en **numéro masqué** |
| 9400 | Appelle le 400 depuis un numéro de **démarchage** (0162…) |
| \*77 | Enregistrer l'annonce des numéros masqués |
| vm400, vm500 | Messageries vocales (cibles des 302 envoyés par l'appli) |

Ports : **8080** appli web · **8088** SIP sur WebSocket (utilisé par l'appli) · 8089 WebSocket sécurisé ·
5060 SIP classique · 30000-30100 audio (RTP).

### Premier appel

1. Ouvrir **deux onglets** sur `http://localhost:8080` : chacun est un téléphone indépendant.
   Les deux démarrent connectés en 400.
2. **Onglet 2** → bouton du compte en haut à droite (ou ⚙ *Paramètres* → *Serveur SIP*) → compte `500`, mot de passe `500`.
3. **Onglet 2** → bouton rond du clavier (en bas à droite) → composer `400` → appeler.
4. **Onglet 1** : l'écran d'appel entrant s'affiche. Après l'appel, le *Journal* indique la règle qui a décidé.

**Problème de son ?** Composer `100` : sans écho, le souci vient du micro ou d'Asterisk, pas des règles.
Les deux onglets partagent le même micro : prévoir un casque.

### Scénarios de test

Toujours : **onglet 1 = 400** (celui qui reçoit), **onglet 2 = 500** (celui qui appelle).

| Pour tester | Faire | Résultat attendu |
|---|---|---|
| Messagerie vocale | Onglet 1 : *Ne pas déranger* (accueil ou *Paramètres*). Onglet 2 appelle 400 | Annonce de messagerie, message déposé (`voicemail show users`) |
| Favori | Onglet 1 : ajouter 500 dans *Contacts*, groupe *Favori*, garder *Ne pas déranger* | Ça sonne quand même |
| Bloqué | Onglet 1 : passer le contact 500 dans le groupe *Bloqué* | Messagerie |
| Message rapide | Onglet 2 appelle 400. Onglet 1 : *Message rapide* → choisir un texte | Appel rejeté ; bandeau et onglet *Messages* dans l'onglet 2 |
| Numéro masqué | Onglet 2 compose `8400` (enregistrer l'annonce avant avec `*77`) | Annonce « appels masqués non acceptés » |
| Démarchage | Onglet 2 compose `9400` | Messagerie |
| Anti-harcèlement | Onglet 2 appelle 400 plusieurs fois sans qu'on décroche | Au 4ᵉ appel (seuil 3 dépassé) : messagerie + numéro bloqué 2 h |

### Lancer sur Android

✅ L'appli se compile et s'installe sur un téléphone réel

**1. Prérequis** : Android Studio avec le SDK, *Command-line Tools* et *Platform-Tools* (*SDK Manager* → *SDK Tools*).
`flutter doctor` doit afficher « Android toolchain » en vert.

**2. Manifeste** : dans `android/app/src/main/AndroidManifest.xml`, ajouter avant `<application>` :

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.RECORD_AUDIO"/>
<uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS"/>
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>
```

et sur la balise `<application>` : `android:usesCleartextTraffic="true"` (l'appli se connecte en `ws://`,
bloqué par défaut sur Android).

**3. Lancer** (depuis `gestionnaire_appels/`) :

```bash
# Émulateur
flutter emulators --launch <id>
flutter run -d emulator-5554

# Téléphone réel : débogage sans fil (Options développeur → Débogage sans fil → code d'association)
adb pair <IP>:<PORT_ASSOCIATION>      # saisir le code à 6 chiffres
adb connect <IP>:<PORT_CONNEXION>     # autre port, affiché sur l'écran principal du débogage sans fil
flutter devices
flutter run -d <id-du-téléphone>
```

`adb` est dans `~/Android/Sdk/platform-tools/`. Le premier build est très long (5 à 20 min : Gradle télécharge SDK, NDK, CMake).
Si Gradle plante (`daemon disappeared`, manque de RAM) : `echo 'org.gradle.jvmargs=-Xmx2G' >> ~/.gradle/gradle.properties`.
Sur le téléphone, la confirmation d'installation n'est affichée que 10 s : valider tout de suite
(sinon `INSTALL_FAILED_USER_RESTRICTED`).

**4. Adresse du serveur** : changer l'IP dans *Paramètres* → *Serveur SIP*, `127.0.0.1` désignant l'appareil lui-même.
Émulateur : `10.0.2.2`. Téléphone : IP du PC sur le même Wi-Fi (`hostname -I`, la `192.168.x.x`).

## Reste à faire : cibler la démo

**Principe** : la démo du 16/12 montre 6 ou 7 appels, chacun illustrant une règle de bout en bout.
Ce qui ne sert pas ce scénario passe après. On **gèle les fonctionnalités à l'avant-dernière séance** ;
la dernière sert à répéter et à enregistrer une **vidéo de secours** de la démo.

### Scénario de démo (proposition)

| # | Appel | Montre | Prêt ? |
|---|---|---|---|
| 1 | Un inconnu appelle, on décroche | L'appel, le journal | ✅ |
| 2 | Même appel pendant un rendez-vous | Messagerie + SMS « disponible à 15:30 » reçu par l'appelant | ✅ ⚙ *Paramètres* → *Mode démo* (déplier) → *Rendez-vous en cours* (ou *Vacances en cours* : SMS « de retour le … »), puis *Effacer les données de démo*. La carte de statut de l'accueil l'annonce avant l'appel |
| 3 | Un favori appelle en « Ne pas déranger » | La priorité des règles système | ✅ |
| 4 | Démarchage (`9400`) puis numéro masqué (`8400`) | Le filtrage | ✅ |
| 5 | On refuse avec un message rapide | Le message lu chez l'appelant | ✅ |
| 6 | Le même numéro insiste (4 appels sans réponse) | L'anti-harcèlement | ✅ |
| 7 | (option) Appel à 19h | La plage horaire (⚙ *Paramètres* → *Mode démo* → *Simuler l'heure*) | ✅ |

### P0 : bloquant pour la démo

| Tâche                                                                         | Pourquoi                                                             | Où                    |
| ----------------------------------------------------------------------------- | -------------------------------------------------------------------- | --------------------- |
| Lancer une fois sur Android (émulateur) | La cible est le téléphone ; tout n'a été testé que dans Chrome | [Lancer sur Android](#lancer-sur-android) |

### P1 : rend la démo plus convaincante

| Tâche | Pourquoi | Où |
|---|---|---|

### P2 : si le temps le permet

`appelRepeteCorrespond` · « déjà en ligne » · nettoyage du code plus utilisé (`sip_test_screen.dart`,
`fausses_donnees.dart`, `models/appel.dart`, `tuile_appel.dart` : vérifier avant de supprimer) et des
dépendances inutilisées (`flutter_contacts`, `device_calendar`) · fusionner `README_MESSAGES.md` ici.

### Hors périmètre (à présenter comme limites)

Vidéo · persistance (contacts, règles et journal sont **en mémoire**, perdus au redémarrage ; les
messages vocaux sont dans le conteneur) · appli en arrière-plan sur Android · agenda du téléphone ·
plusieurs appareils réels (tout tourne en `localhost`).

## Architecture

L'appli est découpée en **briques qui ne connaissent chacune que leur métier** :
le SipService parle SIP sans rien décider, le MoteurDeRegles décide sans parler SIP,
et le GestionnaireAppels fait le lien entre les deux.

```mermaid
flowchart TB
    UI["<b>Écrans Flutter</b><br/><small><i>affichent l'appel</i></small>"]
    EXE["<b>Exécution</b><br/><small><i>applique la Decision</i></small>"]
    GA["<b>GestionnaireAppels</b><br/><small><i>orchestre</i></small>"]
    MR["<b>MoteurDeRegles</b><br/><small><i>décide</i></small>"]
    REPO["<b>Repositories</b><br/><small>contacts · règles · calendrier · journal</small>"]
    SIP["<b>SipService</b><br/><small><i>traduit le SIP</i></small>"]
    AST["<b>Asterisk</b><br/><small>serveur SIP</small>"]

    UI ~~~ EXE ~~~ GA
    GA ~~~ MR
    GA ~~~ REPO
    GA ~~~ SIP ~~~ AST

    AST ==>|"① INVITE"| SIP
    SIP ==>|"② AppelEntrant"| GA
    REPO ==>|"③ données"| GA
    MR ==>|"⑤ Decision"| GA
    GA -.->|"④ ContexteDecision<br/><small>contacts · règles<br/>événements · historique<br/>heure · déjà en ligne · bloqués</small>"| MR
    GA -.->|"⑥ exécute"| EXE
    EXE -.->|"sonner"| UI
    EXE -.->|"rejeter, rediriger, messagerie"| SIP
    EXE -.->|"écrit l'appel"| REPO
    SIP -.->|"603 · 486 · 302"| AST

    classDef neutre fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    classDef orch fill:#EEEDFE,stroke:#534AB7,color:#26215C
    classDef avant fill:#E1F5EE,stroke:#0F6E56,color:#04342C
    classDef apres fill:#FAECE7,stroke:#993C1D,color:#4A1B0C
    class UI,AST neutre
    class GA orch
    class MR,REPO,SIP avant
    class EXE apres

    linkStyle 6,7,8,9 stroke:#1D9E75,stroke-width:3.5px
    linkStyle 10 stroke:#1D9E75,stroke-width:2px
    linkStyle 11,12,13,14,15 stroke:#D85A30,stroke-width:2px
```

**Lecture** : suivre les numéros ① → ⑥.
🟩 vert = avant la décision · 🟧 orange = après la décision
Trait épais = ce que reçoit le Gestionnaire · pointillés = ce qu'il envoie

> Les lignes `~~~` sont des liens invisibles qui fixent la position des briques : ne pas les supprimer.
> Elles comptent dans la numérotation de `linkStyle` (les vraies flèches commencent à 6).

### Qui sait quoi

| Brique             | Son rôle                                                | Fichier                                 |
| ------------------ | ------------------------------------------------------- | --------------------------------------- |
| Écrans             | Affichent les appels, transmettent les clics            | `lib/screens/`                          |
| EtatAppels         | Ce que l'interface affiche : appel qui sonne, en cours, connexion | `lib/services/etat_appels.dart` |
| GestionnaireAppels | Fait circuler l'information, exécute la décision        | `lib/services/gestionnaire_appels.dart` |
| MoteurDeRegles     | Décide quoi faire d'un appel                            | `lib/services/moteur_regles.dart`       |
| Repositories       | Stockent contacts, règles, calendrier, journal, messages | `lib/repositories/repositories.dart`    |
| SipService         | Traduit le SIP en objets du projet, et inversement      | `lib/services/sip/`                     |
| Asterisk           | Route les appels, relaie la voix et les messages, héberge la messagerie vocale | `serveur_asterisk/`                     |

Deux fichiers tiennent l'ensemble :
- **`lib/models/modeles.dart`** : le **contrat commun**, c'est-à-dire tous les objets que les briques s'échangent.
  ⚠️ Ne pas le modifier sans prévenir l'équipe.
- **`lib/services/services.dart`** : l'**assemblage**. Il crée un seul exemplaire de chaque brique et les relie.
  Pour remplacer une brique (par exemple le SipService par une version de test), c'est le seul fichier à toucher.

**Pourquoi ce découpage ?**
- Le moteur se teste avec de simples tests unitaires, sans serveur ni interface.
- On peut remplacer une brique sans toucher aux autres : le Gestionnaire ne connaît que l'interface `SipService`.
- Chacun peut travailler sur sa brique en parallèle, tant que le contrat (`modeles.dart`) ne bouge pas.
### Glossaire (noms du code)

Les numéros renvoient aux flèches du schéma.

| | Notion | Où | Ce que c'est |
|---|---|---|---|
| ① | `INVITE` | Asterisk | Le message SIP brut qui annonce un appel entrant |
| ② | `AppelEntrant` | `modeles.dart` | L'appel tel que le SipService le transmet : `idAppel`, `numero` (normalisé, ex. `"300"`), `nomAffiche`, `recuLe` |
| ③ | données | `repositories.dart` | Chaque repository expose un getter `tous` qui renvoie toute sa liste : `contacts.tous`, `regles.tous`… |
| ④ | `ContexteDecision` | `modeles.dart` | Les infos données au moteur : `contacts`, `regles`, `evenements`, `historique`, `maintenant`, `dejaEnLigne`, `bloquesJusqua` |
| ④ → ⑤ | `decider()` | `moteur_regles.dart` | Le point d'entrée unique du moteur : prend un `AppelEntrant` et un `ContexteDecision`, renvoie une `Decision` |
| ⑤ | `Decision` | `modeles.dart` | `action` (une `ActionRegle` : sonner, rejeter, rediriger, messagerie), `regle` (celle qui a gagné, ou `null`), `explication` (texte du journal) |
| ⑥ | Exécution | `GestionnaireAppels._executer()` | Pas une classe à part : une méthode du Gestionnaire, qui applique l'action et écrit dans le journal |
## Parcours d'un appel entrant

Un appel se déroule en deux temps : une **partie commune** qui aboutit à une `Decision`,
puis **un seul des trois cas** selon l'action décidée. Les numéros sont ceux du schéma d'architecture.

### Partie commune : jusqu'à la décision
```mermaid
%%{init: {"sequence": {"mirrorActors": false}}}%%
sequenceDiagram
    participant AST as Asterisk
    participant SIP as SipService
    participant GA as GestionnaireAppels
    participant REPO as Repositories
    participant MR as MoteurDeRegles
    rect rgba(29, 158, 117, 0.12)
    AST->>SIP: ① INVITE
    SIP->>GA: ② AppelEntrant
    GA->>REPO: lit les listes (.tous)
    REPO-->>GA: ③ données
    Note over GA: construit le ContexteDecision
    GA->>MR: ④ ContexteDecision (decider)
    Note over MR: 1. règles système<br/>2. règles utilisateur par priorité<br/>3. sinon : sonnerie normale
    MR-->>GA: ⑤ Decision
    end
    Note over GA: ⑥ exécute la Decision<br/>un seul des 3 cas ci-dessous
```

La zone verte correspond à « avant la décision », comme dans le schéma d'architecture.

### Exécution : trois cas exclusifs

```mermaid
flowchart TB
    D["<b>⑤ Decision reçue</b><br/><small>⑥ le Gestionnaire l'exécute</small>"]

    subgraph C1["Cas 3 · rejeter"]
        R1["<b>GA → SipService</b><br/><small>rejeter(id, 603 ou 486)</small>"]
        R2["<b>SipService → Asterisk</b><br/><small>603 Decline / 486 Busy Here</small>"]
        R3["<b>GA → Journal</b><br/><small>issue : rejete</small>"]
    end
    subgraph C2["Cas 2 · rediriger / messagerie"]
        D1["<b>GA → SipService</b><br/><small>rediriger(id, cible)</small>"]
        D2["<b>SipService → Asterisk</b><br/><small>302 + Contact : cible</small>"]
        D3["<b>Asterisk</b><br/><small>appelle la cible<br/>(collègue ou vm400/vm500)</small>"]
        D4["<b>GA → Journal</b><br/><small>issue : redirige / messagerie</small>"]
    end
    subgraph C3["Cas 1 · sonner"]
        S1["<b>GA → Écrans</b><br/><small>appelsASonner</small>"]
        S2["<b>Écrans → GA</b><br/><small>decrocher() ou rejeter()</small>"]
        S3["<b>SipService → Asterisk</b><br/><small>200 OK ou 603</small>"]
        S4["<b>SipService → GA</b><br/><small>EtatAppel : termine</small>"]
        S5["<b>GA → Journal</b><br/><small>issue : repondu / manque</small>"]
    end

    D --> S1 & D1 & R1
    R1 --> R2 ----> R3
    D1 --> D2 --> D3 ---> D4
    S1 --> S2 --> S3 --> S4 --> S5

    classDef etape fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    classDef journal fill:#FAECE7,stroke:#993C1D,color:#4A1B0C
    classDef decision fill:#EEEDFE,stroke:#534AB7,color:#26215C
    class R1,R2,D1,D2,D3,S1,S2,S3,S4 etape
    class R3,D4,S5 journal
    class D decision
    style C1 fill:none,stroke:#993C1D
    style C2 fill:none,stroke:#993C1D
    style C3 fill:none,stroke:#993C1D
    linkStyle default stroke:#D85A30,stroke-width:2px
```
**GA** = GestionnaireAppels

- **Cas 1 · sonner** : c'est le seul cas où l'humain intervient. Le journal n'est écrit qu'**à la fin
  de l'appel**, car c'est seulement à ce moment qu'on sait s'il a été répondu ou manqué.
  Variante « sonner 20 s puis messagerie » : un minuteur relance le cas 2 si personne ne décroche.
- **Cas 2 · rediriger / messagerie** : l'appli ne transfère pas l'appel elle-même. Elle répond 302
  à Asterisk, qui appelle la cible à sa place. La messagerie est une redirection vers
  `vm` + le compte connecté (`vm400`, `vm500`), que le dialplan envoie sur `VoiceMail()`.
  ⚠️ Asterisk bascule aussi **lui-même** sur la messagerie si personne ne décroche en 10 s (`Dial(…,10)` dans `_[45]XX`).
- **Cas 3 · rejeter** : 603 pour un refus, 486 pour « occupé ».

Dans tous les cas, **avant** d'exécuter l'action, le Gestionnaire peut aussi :
envoyer un SMS SIP à l'appelant (si `envoyerMessageSip` est vrai) et bloquer
temporairement le numéro (si `bloquerPendant` est renseigné).

> Les journaux sont alignés sur la même ligne exprès : les trois cas ne se suivent pas, ils s'excluent.
> Les liens allongés (`---->`, `--->`) servent à cet alignement, ne pas les raccourcir.

## Le moteur de règles

Le `MoteurDeRegles` (`lib/services/moteur_regles.dart`) est du **Dart pur** : il ne parle pas SIP
et ne lit aucune donnée lui-même. On lui donne un `AppelEntrant` et un `ContexteDecision`,
il renvoie une `Decision`. C'est ce qui le rend testable sans serveur.

### Comment il décide

`decider()` teste dans cet ordre et **s'arrête au premier résultat** :

1. **Règles système** (`reglesSysteme`) : toujours actives, non modifiables par l'utilisateur.
   | Ordre | Si… | Alors |
   |---|---|---|
   | 1 | l'appelant est un **favori** | sonne, quelles que soient les autres règles |
   | 2 | le numéro est **bloqué temporairement** | messagerie |
   | 3 | le contact est dans le groupe **bloqué** | messagerie |
   | 4 | le numéro est **masqué** | annonce vocale `annonce-masque` |
   | 5 | **plus de 10 appels sans réponse** en 30 min (3 pour les tests) | messagerie + blocage 2 h |
   | ⏳ | l'utilisateur est **déjà en ligne** | rejet 486 (à faire) |
2. **Règles de l'utilisateur** : seulement les règles `active`, triées par `priorite` croissante.
   La **première dont la condition est vraie** gagne.
3. **Aucune règle** : `Decision.parDefaut`, le téléphone sonne.

### Anatomie d'une règle

Une `Regle` = un `nom`, une `priorite` (la plus **petite** est testée en premier),
un interrupteur `active`, une **condition** (`ConditionRegle`) et une **action** (`ActionRegle`).

**La condition** : tous les critères renseignés doivent être vrais (**ET logique**).
Un critère laissé à `null` est ignoré.

| Bloc | Critère | Exemple | Fonction |
|---|---|---|---|
| Qui | `appelant` (+ `groupe` ou `numero`) | inconnus, contacts, groupe pro, un numéro précis, masqués | `appelantCorrespond` |
| Qui | `prefixes` | `['0162', '0163']` (démarchage) | `prefixeCorrespond` |
| Qui | `nbAppelsMin` + `nbAppelsFenetre` | 5 appels en 10 min | `seuilAppelsCorrespond` |
| Quand | `jours` | `{6, 7}` = samedi et dimanche | `jourCorrespond` |
| Quand | `plage` | `PlageHoraire(Heure(18, 0), Heure(9, 0))` (passe minuit) | `plageCorrespond` |
| Quand | `siCalendrierOccupe` | pendant un événement « occupé » | `calendrierCorrespond` |
| Quand | `siParticipantEvenement` | l'appelant est dans la réunion en cours | `calendrierCorrespond` |
| Quand | `siVacances` | un événement « vacances » est en cours | `vacancesCorrespond` |
| Quand | `appelRepeteDans` | a déjà appelé il y a moins de 3 min | `appelRepeteCorrespond` ⏳ |

**L'action** : ce qu'on fait si la condition est vraie.

| Champ | Rôle |
|---|---|
| `type` | `sonner`, `rejeter`, `rediriger` ou `messagerie` |
| `cible` | numéro de redirection (ex. `"500"`) ; pour la messagerie, remplace la boîte par défaut (`vm` + compte connecté) |
| `codeSip` | code du rejet : 603 (refus, par défaut), 486 (occupé), 480 (indisponible) |
| `messageTexte` | texte envoyé à l'appelant ; variables `{fin}` (fin du rendez-vous), `{nom}` (nom du contact), `{retour}` (retour de vacances) |
| `envoyerMessageSip` | envoie aussi `messageTexte` par SMS SIP |
| `sonnerPendant` + `ensuite` | « sonner 20 s, puis… » (une autre `ActionRegle`) |
| `bloquerPendant` | bloque aussi le numéro pendant cette durée |

**Exemple** : « les inconnus, le week-end, vont sur la messagerie avec un SMS »

```dart
const regle = Regle(
  id: 'inconnus-weekend',
  nom: 'Inconnus le week-end',
  priorite: 10,
  condition: ConditionRegle(
    appelant: TypeAppelant.inconnus,
    jours: {DateTime.saturday, DateTime.sunday},
  ),
  action: ActionRegle(
    type: TypeAction.messagerie,
    envoyerMessageSip: true,
    messageTexte: 'Je vous rappelle lundi.',
  ),
);
await Services.regles.enregistrer(regle);
```

### Règles prêtes à l'emploi

Toutes sont **chargées par défaut** dans `services.dart` (sauf Ne pas déranger, qui est un interrupteur).

| Règle | Priorité | Effet |
|---|---|---|
| `regleNumerosIndesirables()` | 0 | Préfixes de démarchage ARCEP → messagerie |
| `regleVacances` | 3 | Événement « vacances » en cours → messagerie + SMS « de retour le {retour} » |
| `regleEnRendezVous` | 5 | Événement en cours → messagerie + SMS « disponible à {fin} » |
| `regleHorsHoraires()` | 20 | 18h → 9h → messagerie + SMS |
| Ne pas déranger | 100 | Tout → messagerie (*Paramètres*, `Services.definirNePasDeranger`) |

### Réglages du moteur

Le constructeur de `MoteurDeRegles` permet d'ajuster l'anti-harcèlement :
`seuilHarcelement` (10), `fenetreHarcelement` (30 min), `dureeBlocageHarcelement` (2 h).
Dans `services.dart`, le seuil est fixé à **3** (décision d'équipe) : au 4ᵉ appel sans réponse en 30 min, messagerie + blocage 2 h. On peut ainsi le montrer en démo sans appeler 11 fois.

### Ajouter un nouveau critère

1. Ajouter le champ dans `ConditionRegle` (`modeles.dart`). ⚠️ **Prévenir l'équipe**, c'est le contrat commun.
2. Écrire la fonction `xxxCorrespond` dans `moteur_regles.dart`, en respectant la convention :
   **champ `null` ou non utilisé → `true`** (le critère ne filtre rien), sinon `true` seulement si le critère est rempli.
3. L'ajouter au ET logique de `conditionVerifiee`.
4. Écrire au moins un test dans `test/moteur_regles_test.dart`.

## Structure du dépôt

```
DevWebMobile/
├── README.md                        ← ce fichier
└── gestionnaire_appels/             ← le projet Flutter
    ├── lancer.sh                    ← lance Asterisk + console + appli
    ├── README_MESSAGES.md           ← détail de la config des messages SIP
    ├── pubspec.yaml                 ← dépendances (sip_ua, flutter_webrtc)
    ├── lib/
    │   ├── main.dart                ← point d'entrée : Services.initialiser() puis l'interface
    │   ├── theme.dart               ← couleurs et styles ; couleurDe / iconeDe (une couleur par action)
    │   ├── models/modeles.dart      ← ⚠️ contrat commun : tous les objets échangés
    │   ├── services/
    │   │   ├── services.dart        ← assemblage : crée et relie toutes les briques
    │   │   ├── etat_appels.dart     ← ce que l'interface affiche (appel qui sonne, en cours…)
    │   │   ├── gestionnaire_appels.dart
    │   │   ├── moteur_regles.dart
    │   │   └── sip/
    │   │       ├── sip_service.dart     ← interface (contrat du SipService)
    │   │       └── sip_service_ua.dart  ← implémentation réelle avec sip_ua
    │   ├── repositories/repositories.dart ← contacts, règles, calendrier, journal, messages (en mémoire)
    │   ├── screens/
    │   │   ├── accueil_screen.dart      ← navigation : Journal · Messages · Contacts · Agenda · Règles
    │   │   ├── journal_screen.dart      ← accueil : carte de statut, réglages rapides, journal
    │   │   ├── liste_regles_screen.dart ← onglet Règles (liste, activer, créer, modifier)
    │   │   ├── regle_screen.dart        ← éditeur d'une règle : Qui / Quand / Alors
    │   │   ├── appel_entrant_screen.dart ← écran plein d'appel entrant (+ messages rapides)
    │   │   ├── parametres_screen.dart   ← ouvert par ⚙ : Ne pas déranger, renvoi, Mode démo, compte
    │   │   ├── messages_screen.dart, contacts_screen.dart, contact_detail_screen.dart,
    │   │   ├── agenda_screen.dart, clavier_screen.dart
    │   │   └── sip_test_screen.dart     ← ancien écran de test, plus dans la navigation
    │   └── widgets/
    │       ├── carte_statut.dart        ← « Si un inconnu appelle maintenant » (demande au moteur)
    │       ├── reglages_rapides.dart    ← Ne pas déranger / Renvoi au collègue en un geste
    │       ├── ligne_journal.dart       ← une ligne du journal (qui, issue, heure, règle)
    │       ├── en_tete_page.dart        ← en-tête, ⚙, pastilles, listes vides, dialogue SIP
    │       └── barre_laterale.dart, couche_appels.dart, fiche_contact.dart, formats.dart
    ├── test/
    │   ├── moteur_regles_test.dart  ← tests unitaires du moteur
    │   └── accueil_test.dart        ← l'interface à 360 et 1280 px (statut, onglets, appel entrant)
    └── serveur_asterisk/
        ├── Makefile, Dockerfile
        └── configuration/           ← monté sur /etc/asterisk dans le conteneur
            ├── pjsip.conf           ← comptes 300, 400, 500, transports, message_context
            ├── extensions.conf      ← dialplan : appels, vm400/vm500, tests 8400/9400, [messages]
            ├── voicemail.conf       ← boîtes vocales 400 et 500
            ├── modules.conf         ← modules chargés (messaging, voicemail, record…)
            └── http.conf            ← WebSocket 8088 / 8089
```

## Tests

```bash
cd gestionnaire_appels
flutter analyze && flutter test
```

Les tests du moteur n'ont besoin ni d'Asterisk ni d'interface : on construit un `ContexteDecision`
à la main, on appelle `decider()` et on vérifie la `Decision`. Le test choisit `maintenant`,
ce qui permet de simuler « dimanche à 23h » (le `GestionnaireAppels` accepte de même une `horloge`).

```dart
test('nuit → messagerie à 23h', () {
  final d = moteur.decider(
    appelDe('300'),
    ContexteDecision(maintenant: DateTime(2026, 11, 12, 23, 0), regles: [nuit]),
  );
  expect(d.action.type, TypeAction.messagerie);
});
```

`test/accueil_test.dart` affiche l'appli à 360×800 et 1280×800 sans serveur
(`Services.initialiserPourTests()`) : carte de statut, 5 onglets, éditeur de règle et écran d'appel
entrant, sans aucun débordement.

**Convention `skip`** : un test écrit avant son implémentation porte `skip: 'nomDeLaFonction'` ;
une fois la fonction faite, on enlève le `skip`. Restent en `skip` :
`reglesSysteme : liste noire`, `appelRepeteCorrespond`. Avant chaque PR : tout vert hors `skip`.

## Travailler en équipe

### Équipe

| Membre | Rôle |
|---|---|
| Mattis | Architecture commune, Asterisk, bloc Qui, refonte de l'interface |
| Noussayba | Bloc Quand (jours, plage horaire, vacances, rendez-vous) |
| Dimitri | Bloc Quand, message rapide, messages reçus, messagerie vm400/vm500, `lancer.sh`, documentation |
| Mathieu | Bloc Réponse : messages SIP côté Asterisk, messagerie vocale |

La répartition des tâches P0 / P1 se décide ensemble ; noter le nom à côté de la tâche dans ce README.

### Workflow Git

1. Partir de `main` à jour : `git switch main && git pull`, puis `git switch -c feature/...`.
2. Avant la PR : `git merge main`, puis `flutter analyze && flutter test`.
3. **Pull Request vers `main`** sur GitHub ; un autre membre relit avant le merge.

Astuce : `git worktree add ../DevWebMobile-autre feature/xxx` ouvre une 2ᵉ branche dans un autre
dossier (et une autre fenêtre VS Code) sans changer de branche. Lancer alors l'appli sur `--web-port 8081`
et garder **un seul** Asterisk.

### Règles d'or

- ⚠️ **Ne pas modifier `lib/models/modeles.dart` sans prévenir** : tout le monde en dépend.
- **Les écrans passent par `Services.etat` ou `Services.gestionnaire`**, jamais directement par sip_ua.
- **Pas de dialogue ni de Tooltip dans l'écran d'appel entrant** : il est posé au-dessus du Navigator.
- Dans `extensions.conf`, tout ce qui suit `[messages]` est dans ce contexte : ajouter les extensions
  d'appel **avant**.
- Mettre à jour les états ✅ 🚧 ⏳ de ce README à chaque merge.

Projet de groupe : ENSEIRB-MATMECA, 3ᵉ année.
