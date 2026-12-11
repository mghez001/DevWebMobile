# Oral Architecture logicielle : mardi 15/12, 9h30

45 min à 4, sur le sujet validé par le prof : **« Où placer la décision d'un appel : téléphone, serveur SIP ou cloud ? »**, lu avec les styles du cours (Sense-Compute-Control, composants et connecteurs). Il faut aussi rendre un **article de 2 pages** avec un schéma d'architecture. La Cloud Function n'est pas codée : on la présente comme une **évolution prévue**. Pas de démo.

## Qui fait quoi

| Qui | Partie | Minutes |
|---|---|---|
| Dimitri | Intro « deux cerveaux » | 0-5 |
| Mathieu | Les styles du cours appliqués au projet (SCC, composants, déploiement) | 5-15 |
| Mattis | Les 4 options comparées sur 5 critères + diagramme d'état | 15-27 |
| Dimitri | Solution hybride et Cloud Functions | 27-37 |
| Noussayba | Limites | 37-40 |
| Dimitri | Ouvertures | 40-43 |
| Noussayba | Conclusion | 43-45 |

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
