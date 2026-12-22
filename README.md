# BigiUI

Une interface complète pour **World of Warcraft: Forever**, pensée pour donner l'impression de jouer à un autre jeu. En jeu, l'addon s'appelle **BIGILUA**.

![Démonstration](docs/demo.gif)

[Voir la vidéo complète (1 min 47)](docs/demo.mp4)

> Ces images viennent du simulateur du projet, pas du jeu : décor flouté, personnages provisoires, icônes tirées au hasard. En jeu, ce sont tes vrais personnages et tes vrais objets.

## Ce que ça change

| Écran | Ce que tu vois |
|---|---|
| Au repos | Presque rien. Tout s'efface, et revient avec un combat, une blessure ou la souris. |
| Combat | Deux ailes en miroir, toi et ta cible, au-dessus de tes sorts en lames. Vie et mana chiffrées. |
| Personnage | Ton héros en 3D dans la lumière. Un fil relie chaque objet à l'endroit du corps où il se porte. |
| Talents | Trois courants horizontaux. Chaque point fait avancer la lumière. |
| Grimoire, quêtes | Un seul grand écran, on glisse de l'un à l'autre. |
| Marchand, maître | Le personnage se tient devant toi, l'objet acheté vole vers ton sac. |
| Sacs, banque | Rangés par usage. Un clic droit passe un objet de l'un à l'autre. |
| Courrier | La lettre se déplie dans la lumière. « Tout ramasser » vide la boîte, sans jamais payer un contre remboursement. |
| Métiers | Les composants tournent autour de l'objet et le rejoignent quand tu le fabriques. |
| Groupes | Tu allumes ton rôle, tu choisis tes donjons, chaque place prise est une lame de couleur. |
| Amis, guilde, raid | Une étoile par joueur connecté. |
| Collections | Ta monture ou ta mascotte en grand, au centre. |
| Pause (Échap) | Ton personnage, l'heure, et quelques mots. |
| Butin | Plus l'objet est rare, plus la lumière est haute. |
| Moments | Lieu découvert, quête finie, niveau gagné : un grand titre, puis plus rien. |

Il y a aussi une roue d'actions, une barre de quête, les barres de vie des ennemis et les cadres de groupe et de raid. Tout se déplace à la souris. Aucune commande à taper.

La minicarte n'est jamais touchée. DBM, TSM et OpenMap gardent leur place.

## Installer

1. Télécharge le projet (**Code → Download ZIP**).
2. Copie le dossier `addon/BIGILUA` dans `World of Warcraft/_forever_/Interface/AddOns/`.
3. Lance le jeu, ou tape `/reload` s'il est déjà ouvert.

Les réglages s'ouvrent depuis le menu en bas à droite. L'option « Animations » coupe les effets.

## État

Version 0.7.0, en développement. Les tests passent dans le simulateur ; la 0.7 n'a pas encore été jouée en vrai.

Ce qui garde la fenêtre du jeu, habillée aux couleurs de l'addon :

- **Hôtel des ventes** : TSM et Auctionator s'installent dans cette fenêtre, la remplacer les casserait.
- **Échange entre joueurs** : le jeu interdit aux addons d'y saisir de l'or et de valider.
- **Garde-robe et héritage** : accessibles par « Version du jeu » dans Collections.
- **Menu du jeu en combat** : le jeu interdit alors de fermer ses fenêtres.

## Développer

```
python outils/images.py                      # redessine les images de l'addon
python tests/film.py tout <dossier>          # filme l'addon dans le faux client
python tests/test_addon.py <pylua> <doc API> # joue une partie complète
```

Il faut Python, `lupa`, `numpy`, `Pillow` et `ffmpeg`. Deux choses ne sont pas distribuées parce qu'elles appartiennent à Blizzard : la documentation de l'API (`BIGILUA_DOC`) et les icônes du jeu, à placer dans `maquettes/icones` pour les rendus.

## Licence

GPL-3.0-or-later. Police [Jost](https://github.com/indestructible-type/Jost) (OFL 1.1), icônes [Lucide](https://lucide.dev) (ISC).

BigiUI n'est ni affilié à Blizzard Entertainment ni approuvé par lui. World of Warcraft est une marque de Blizzard Entertainment.
