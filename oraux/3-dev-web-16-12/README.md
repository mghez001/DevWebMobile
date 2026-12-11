# Oral Dev web et mobile : mercredi 16/12

45 min à 4. Le prof attend les réponses de l'appli à 4 questions (contacts ? réunion ? comment notifier ? bloquer ?), notre expérience en programmation et en télécom, et **une démo**. Fil rouge : « Mardi 14h, en réunion, 4 appels ».

## La démo : le cœur de l'oral

17 minutes sur 45. **Chacun mène une des 4 questions**, en direct sur l'appli (`./lancer.sh`, onglet 1 = 400 qui reçoit, onglet 2 = 500 qui appelle) :

| Qui | Question | Ce qu'on montre |
|---|---|---|
| Mathieu | L'appelant est-il dans les contacts ? | Inconnu, favori en Ne pas déranger, onglet Règles |
| Noussayba | L'appel tombe-t-il pendant une réunion ? | Mode démo → rendez-vous → messagerie + SMS « disponible à 15:30 » |
| Dimitri | Comment notifier ? | Écran d'appel, message rapide, messagerie vocale |
| Mattis | Faut-il bloquer ? | `9400` démarchage, `8400` masqué, anti-harcèlement, téléphone Android si possible |

Casque obligatoire (les onglets partagent le micro). On enregistre une **vidéo de secours** de toute la démo. Checklist complète à la fin du script.

## Le reste de l'oral

| Qui | Partie | Minutes |
|---|---|---|
| Dimitri | Accroche | 0-3 |
| (les 4) | Démo | 3-20 |
| Mathieu | Comment ça marche : du schéma au code Dart | 20-28 |
| Mattis | Expérience télécom (SIP, codes, WebSocket, Asterisk) | 28-36 |
| Noussayba | Compétences acquises | 36-41 |
| Dimitri | Améliorations, ouvertures, conclusion | 41-45 |

## Les 3 fichiers

| Fichier | Ce que c'est | On le modifie ? |
|---|---|---|
| `1-SCRIPT.pdf` | Le script de tout l'oral : qui dit quoi, avec les explications | Non. Chacun le lit et développe **sa** partie avec son IA |
| `2-SLIDES-A-MODIFIER.md` | **Les slides** (format Marp) | **Oui, c'est le seul fichier qu'on modifie et qu'on commit** |
| `3-slides-apercu.pdf` | Un aperçu des slides en PDF | Seulement pour le remplacer par un nouvel export |

GitHub affiche le `.md` comme du texte, pas comme des slides : c'est normal. Pour voir les slides, ouvrir le PDF ou le `.md` dans VS Code avec l'extension Marp.

## Modifier les slides

1. `git pull`
2. Ouvrir `2-SLIDES-A-MODIFIER.md` dans VS Code avec l'extension **Marp for VS Code** (aperçu : bouton en haut à droite).
3. Modifier **uniquement ses propres slides** : le nom de la personne est dans le pied de page de chaque slide (`<!-- footer: ... · Prénom -->`).
4. `git pull`, puis `git add`, `git commit` et `git push` **tout de suite** (moins on attend, moins il y a de conflits).
5. Option : dans VS Code, Marp → *Export slide deck* → PDF, et remplacer `3-slides-apercu.pdf`.

## Consignes pour une IA qui modifie ce dossier

Si tu es une IA à qui l'on demande de travailler sur ces slides, respecte ces règles :

- Ne modifie que `2-SLIDES-A-MODIFIER.md`, et dans ce fichier **uniquement les slides de la personne qui te le demande** (repère son prénom dans les commentaires `<!-- footer: ... -->`). Une slide hérite du dernier `footer` déclaré au-dessus d'elle.
- **Ne reformate pas le reste du fichier** : pas de réindentation, pas de changement de style, pas de réécriture des slides des autres. Sinon les modifications des 4 membres entrent en conflit dans Git.
- Garde intact l'en-tête entre les deux premiers `---` (le *front matter* : `marp: true`, `style:` …).
- Les slides sont séparées par une ligne `---` seule. Une slide doit tenir à l'écran : environ 6 lignes de texte ou un bloc de code de 8 lignes au maximum. Au-delà, coupe en deux slides.
- Ce qu'on dit à l'oral sans l'afficher va dans un commentaire HTML `<!-- ... -->` sous la slide (notes de l'orateur).
- Le contenu doit rester cohérent avec `1-SCRIPT.pdf` (minutage, répartition, fil rouge). Si une demande le contredit, signale-le.
- Le projet est dans `../../gestionnaire_appels/` (appli Flutter dans `lib/`, tests dans `test/`, serveur dans `serveur_asterisk/`). Avant de citer du code sur une slide, relis-le dans le vrai fichier : ne l'invente pas.
- N'écris pas de mot de passe ni de secret sur une slide.
