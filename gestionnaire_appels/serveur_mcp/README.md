# Serveur MCP du gestionnaire d'appels

Permet à une IA (**Claude Desktop**) d'interroger l'appli : journal d'appels,
contacts, messages reçus, et décisions du moteur de règles.

```
 Appli Flutter (Chrome)               serveur_mcp (ce dossier)              Claude Desktop
┌──────────────────────┐ POST /etat  ┌───────────────────────────┐  stdio  ┌──────────────┐
│ ExportateurMcp       ├────────────▶│ garde l'état par compte   │◀───────▶│ « Résume mes │
│ (journal, contacts,  │ port 8090   │ 5 outils MCP (dart_mcp)   │   MCP   │   appels… »  │
│  messages)           │             └───────────────────────────┘         └──────────────┘
└──────────────────────┘
```

- **L'appli** envoie tout son état au serveur à chaque changement
  (`lib/services/exportateur_mcp.dart`, conversion JSON dans `lib/models/modeles_json.dart`).
- **Le serveur** le garde en mémoire, **par compte** (400, 500…), et l'expose à l'IA.
- **Claude Desktop** lance le serveur lui-même et appelle ses outils.
- Le serveur **réutilise `lib/models/modeles.dart`** : mêmes objets que l'appli.

## Les outils

| Outil | Rôle | Exemple de question |
|---|---|---|
| `journal_appels` | Appels avec issue et règle du moteur (filtres : manqués, filtrés, répondus, émis) | « Qu'est-ce que j'ai raté aujourd'hui ? » |
| `statistiques` | Volumes, temps en communication, top appelants, règles les plus déclenchées | « Fais-moi le bilan de la journée » |
| `appels_filtres` | Ce que le moteur a intercepté, regroupé par règle | « Qu'est-ce qui a été bloqué automatiquement ? » |
| `historique_numero` | Fiche contact, appels, messages, demande de blocage d'un numéro | « Qui est le 0162123456 ? » |
| `bloquer_numero` | **Enregistre une demande** de blocage (pas encore appliquée par l'appli) | « Bloque ce démarcheur » |

Tous les outils acceptent un paramètre `compte` (« 400 », « 500 ») et la plupart une
`periode` (« aujourdhui », « hier », « 7jours », « tout »).

> `bloquer_numero` n'a pas encore de **canal retour** : la demande est gardée par le
> serveur et visible sur `GET http://127.0.0.1:8090/demandes-blocage`. L'appli pourra
> venir la lire plus tard pour l'appliquer.

## Installation (une fois)

### 1. Côté appli

```bash
cd gestionnaire_appels
flutter pub add http
```

Puis brancher l'exportateur dans `lib/services/services.dart` (voir la section
« Branchement dans l'appli » plus bas).

### 2. Compiler le serveur

Avec le `dart` livré avec Flutter :

```bash
cd gestionnaire_appels/serveur_mcp
dart pub get
dart compile exe bin/serveur_mcp.dart -o serveur_mcp.exe
```

On compile en `.exe` plutôt que de lancer `dart run` : `dart run` peut écrire des
messages (« Resolving dependencies… ») sur la sortie standard, qui est réservée au
protocole MCP, et Claude Desktop n'aurait plus rien compris.

**Après chaque modification du serveur, recompiler** (et redémarrer Claude Desktop).

### 3. Déclarer le serveur dans Claude Desktop

Claude Desktop → **Paramètres** → **Développeur** → **Modifier la configuration**.
Cela ouvre `claude_desktop_config.json` (sous Windows :
`%APPDATA%\Claude\claude_desktop_config.json`). Y ajouter :

```json
{
  "mcpServers": {
    "gestionnaire-appels": {
      "command": "C:\\Users\\matti\\Desktop\\S9\\DevWebMobile\\gestionnaire_appels\\serveur_mcp\\serveur_mcp.exe"
    }
  }
}
```

(adapter le chemin ; doubler les `\` sous Windows). **Quitter complètement Claude
Desktop** (icône près de l'horloge → Quitter) et le relancer. Dans une nouvelle
conversation, le menu des outils doit afficher « gestionnaire-appels » et ses 5 outils.

## Lancer la démo

1. **Claude Desktop** ouvert : il démarre le serveur MCP (qui écoute sur le port 8090).
2. **Asterisk** puis **l'appli** comme d'habitude (onglet 400, onglet 500).
3. Vérifier que l'appli envoie bien ses données : ouvrir
   <http://127.0.0.1:8090/> dans Chrome → le compte 400 doit apparaître.
4. Passer quelques appels (favori, bloqué, `9400`, `8400`, anti-harcèlement…).
5. Dans Claude Desktop, demander par exemple :
   - « Résume mes appels d'aujourd'hui sur le compte 400. »
   - « Quels appels ont été filtrés automatiquement, et pourquoi ? »
   - « Y a-t-il un numéro qui m'appelle avec insistance ? »
   - « Le 0162123456, c'est quoi ? Bloque-le si c'est du démarchage. »
   - « Propose-moi des règles adaptées à mes appels. »

Claude affiche chaque appel d'outil (et demande l'autorisation la première fois) :
c'est ce qu'il faut montrer au jury.

## Dépannage

| Problème | Piste |
|---|---|
| Les outils n'apparaissent pas dans Claude Desktop | Chemin du `.exe` dans la config, Claude Desktop vraiment quitté puis relancé, journaux dans `%APPDATA%\Claude\logs\mcp-server-gestionnaire-appels.log` |
| « Aucune donnée reçue de l'application » | L'appli tourne-t-elle ? <http://127.0.0.1:8090/> répond-il ? Console de l'appli : message `[MCP] Serveur MCP injoignable` |
| Port 8090 déjà pris | Un ancien serveur tourne encore (Gestionnaire des tâches → `serveur_mcp.exe`) ; ou choisir un autre port avec la variable `MCP_PORT_HTTP` dans la config Claude (`"env": {"MCP_PORT_HTTP": "8091"}`) et dans `ExportateurMcp(port: …)` |
| Données perdues | Normal : tout est en mémoire. Le serveur oublie tout quand Claude Desktop le relance ; l'appli renvoie son état complet toutes les 30 s |

## Limites (à dire en soutenance)

- **Vie privée** : les numéros et l'historique d'appels sont envoyés à l'IA.
  Pistes : anonymiser les numéros, n'exposer que des statistiques.
- **Lecture seule** côté appli : `bloquer_numero` ne fait qu'enregistrer une demande.
- **Local uniquement** : le serveur n'écoute que sur `127.0.0.1` (ni réseau, ni
  internet). L'émulateur Android y accède via `10.0.2.2` ; un vrai téléphone
  demanderait d'ouvrir le port au réseau local.
- **Mémoire** : pas de persistance, comme le reste de l'appli.

## Branchement dans l'appli

Dans `lib/services/services.dart` :

```dart
import 'exportateur_mcp.dart';

  // … dans la classe Services :

  /// Envoie journal, contacts et messages au serveur MCP (s'il tourne).
  static final ExportateurMcp exportateurMcp = ExportateurMcp(
    journal: journal,
    contacts: contacts,
    messages: messages,
    compte: () => sipUa.compte?.utilisateur ?? compteParDefaut.utilisateur,
    hote: () => sipUa.compte?.serveur ?? compteParDefaut.serveur,
  );

  static void initialiser() {
    gestionnaire.demarrer();
    etat = EtatAppels(gestionnaire, sip);
    sip.connecter(compteParDefaut);
    exportateurMcp.demarrer();   // ← ajouter cette ligne
  }
```
