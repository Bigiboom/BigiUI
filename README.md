# BigiUI

Une interface complète pour **World of Warcraft: Forever**, pensée pour donner l'impression de jouer à un autre jeu. En jeu, l'addon s'appelle **BIGILUA**.

![Démonstration](docs/demo.gif)

[Voir la vidéo complète (2 min)](docs/demo.mp4)

> Ces images viennent du simulateur du projet, pas du jeu : décor flouté, personnages provisoires, icônes tirées au hasard. En jeu, ce sont tes vrais personnages et tes vrais objets.

## Ce que ça change

| Écran | Ce que tu vois |
|---|---|
| Au repos | Presque rien. Tout s'efface, et revient avec un combat, une blessure ou la souris. |
| Combat | Deux ailes en miroir, toi et ta cible, au-dessus de tes sorts en lames. Vie et mana chiffrées. |
| Personnage | Ton héros en 3D dans le lieu de sa spécialité. Chaque emplacement est écrit. Un fil relie chaque objet à l'endroit du corps où il se porte. |
| Talents | Un paysage par spécialité : le volcan du Feu, les cristaux des Arcanes, la glace du Givre. Survoler un talent éclaire le chemin qui y mène. |
| Messages privés | De vraies fenêtres de discussion : onglets, historique, recherche, liens à copier. Elles ne prennent jamais la main pendant que tu joues. |
| Grimoire | Un livre ouvert, dont les pages se tournent. |
| Quêtes | Un avis épinglé sur la carte. |
| Marchand, maître | Le personnage se tient devant toi, l'objet acheté vole vers ton sac. |
| Sacs, banque | Rangés par usage. Un clic droit passe un objet de l'un à l'autre, et le même objet s'éclaire des deux côtés. |
| Courrier | La lettre se déplie dans la lumière. « Tout ramasser », en haut, dit ce qui t'attend et vide la boîte, sans jamais payer un contre remboursement. |
| Métiers | Chaque métier a son atelier : la couture devant sa fenêtre ronde, l'alchimie et son chaudron, la forge. Les composants tournent autour de l'objet et l'alimentent quand tu le fabriques. |
| Groupes | Tu allumes ton rôle, tu choisis tes donjons, et chaque groupe dit le rôle qui lui manque. |
| Amis, guilde, raid | Une étoile par joueur connecté. |
| Collections | Ta monture ou ta mascotte en grand, au centre. |
| Petits rappels | Totems, poisons et huiles d'arme avec leur temps restant, humeur du familier, bouton pour descendre d'un vol ou d'un véhicule. |
| Pause (Échap) | Ton personnage, l'heure, et quelques mots. |
| Butin | Plus l'objet est rare, plus la lumière est haute. |
| Moments | Lieu découvert, quête finie, niveau gagné : un grand titre, puis plus rien. |

Chaque écran a son propre lieu : forge, bibliothèque, salle du coffre, camp de nuit… Il y vit quelque chose : braises, lettres au vent, oiseaux, éclairs. La souris remue l'air.

Il y a aussi une roue d'actions, une barre de quête, les barres de vie des ennemis et les cadres de groupe et de raid. Tout se déplace à la souris. Aucune commande à taper.

La minicarte n'est jamais touchée. DBM, TSM et OpenMap gardent leur place.

## Installer

1. Télécharge le projet (**Code → Download ZIP**).
2. Copie le dossier `addon/BIGILUA` dans `World of Warcraft/_forever_/Interface/AddOns/`.
3. Lance le jeu, ou tape `/reload` s'il est déjà ouvert.

Les réglages s'ouvrent depuis le menu en bas à droite. L'option « Animations » coupe les effets.

## État

Version 0.9.2, en développement. Les tests passent dans le simulateur ; la 0.9 n'a pas encore été jouée en vrai.

Si l'addon **WIM** est actif, la messagerie de BIGILUA lui laisse la place : désactive WIM pour l'essayer.

Ce qui garde la fenêtre du jeu, habillée aux couleurs de l'addon :

- **Hôtel des ventes** : TSM et Auctionator s'installent dans cette fenêtre, la remplacer les casserait.
- **Échange entre joueurs** : le jeu interdit aux addons d'y saisir de l'or et de valider.
- **Garde-robe et héritage** : accessibles par « Version du jeu » dans Collections.
- **Menu du jeu en combat** : le jeu interdit alors de fermer ses fenêtres.

## Développer

```
python outils/images.py                      # redessine les images de l'addon
python outils/decors.py                      # repeint les paysages
python tests/film.py tout <dossier>          # filme l'addon dans le faux client
python tests/test_addon.py <pylua> <doc API> # joue une partie complète
```

Il faut Python, `lupa`, `numpy`, `Pillow` et `ffmpeg`. Deux choses ne sont pas distribuées parce qu'elles appartiennent à Blizzard : la documentation de l'API (`BIGILUA_DOC`) et les icônes du jeu, à placer dans `maquettes/icones` pour les rendus.

## Licence

GPL-3.0-or-later. Police [Jost](https://github.com/indestructible-type/Jost) (OFL 1.1), icônes [Lucide](https://lucide.dev) (ISC).

BigiUI n'est ni affilié à Blizzard Entertainment ni approuvé par lui. World of Warcraft est une marque de Blizzard Entertainment.
