# Contrat entre BigiUI et BigiTools

Version 1, BigiUI 1.0.21 et BigiTools 1.0.21. L'addon de BigiUI s'appelle `BIGILUA` dans le dossier `AddOns`.

But : les deux addons fonctionnent seuls, ensemble, et aucune fonction de BigiTools ne disparaît quand BigiUI est installé.

## 1. Règles

1. Chaque projet garde son dépôt. BigiUI ne modifie pas les fichiers de BigiTools, et inversement.
2. Chaque addon vérifie la présence de l'autre avant de l'appeler. Aucun des deux n'exige l'autre.
3. BigiUI ne touche ni à la minicarte ni à ce que BigiTools y pose (longue-vue, tracé, points de chasse). Sa taille, sa forme et sa place ne changent pas en cours de jeu : l'app lit son image pour situer le joueur en donjon.
4. BigiUI n'écrit pas dans `BigiToolsDB`. Il appelle les fonctions et les commandes publiques de BigiTools.
5. Un changement incompatible augmente `BigiUI.api`. Un ajout ne l'augmente pas.

## 2. Fonctions fournies par BigiUI

La table globale `BigiUI` existe dès le chargement de l'addon. BigiTools se charge avant (`OptionalDeps`) : la tester à `PLAYER_LOGIN` ou au moment de l'appel, jamais au chargement du fichier.

| Appel | Effet |
|---|---|
| `BigiUI.api` | Numéro du contrat : `1`. |
| `BigiUI.CarteVisible()` | `"petite"`, `"grande"`, ou `nil` si la carte de BigiUI est fermée. |
| `BigiUI.Trace(cle, trace)` | Dessine un itinéraire sur la carte de BigiUI. `BigiUI.Trace(cle)` l'enlève. Renvoie `false` si les données sont mal formées. |
| `BigiUI.VeutTrace()` | `true` si la traînée au sol est active : l'itinéraire est alors envoyé même carte fermée. Si le chemin est coupé sur la carte, `cache = true` dans la trace le réserve au sol. |
| `BigiUI.QueteVisee()` | Quête visée par le joueur, ou `nil`. La traînée occupe le repère du jeu, donc `C_SuperTrack` ne la donne plus. |
| `BigiUI.MenuBigiTools(liste)` | Remplace la liste ouverte par le bouton « BigiTools » de la minicarte. |

`BigiUI.GuideActif()` : `true` quand un guide de BigiUI est suivi. BigiTools range alors sa flèche et ses tracés. À chaque changement, BigiUI appelle `BigiToolsGuide.Refresh()`. Un guide de BigiUI ne se suit pas tant que `BigiToolsSteps.Plan()` renvoie un guide, sauf s'il est terminé (`BigiToolsGuideFini()`) ou éteint (`BigiToolsDB.noGuide`).

Le dossier `addon/BIGILUA/Guides` est écrit par BigiTools (`engine/tools/guides-addon.mjs`). Son moteur est tiré de `addon/BigiTools/Steps.lua` : après un changement là-bas, relancer l'outil avec `--annexes`.

### Itinéraire

```lua
BigiUI.Trace("bigitools", {
  c = 1,                                   -- continent, comme UnitPosition
  pts = { { nord, ouest }, ... },          -- sortie de BigiToolsSteps.Trail, telle quelle ; troisième valeur facultative : la hauteur
  points = { nord, ouest, nord, ouest },   -- facultatif : lieux d'apparition (state.mz[].p mis bout à bout)
  but = { nord, ouest, "Nom de l'étape" }, -- facultatif : épingle d'arrivée
  couleur = { 1, .82, .2 },                -- facultatif
})
```

- Unités : yards du monde, comme `UnitPosition`. BigiUI convertit et suit seul le zoom et le déplacement.
- L'appel est accepté carte fermée. BigiTools envoie à l'ouverture de la carte, puis quand quelque chose change, au plus toutes les 0,4 seconde. L'effacement part même carte fermée.
- Envoyer une nouvelle table à chaque appel : BigiUI garde ses conversions par table.
- Appeler `BigiUI.Trace("bigitools")` quand le guide est coupé, terminé, ou que `guideNoMapPath` est posé.
- Limites de dessin : 500 segments et 300 points visibles. Rien n'est dessiné sur les plans de donjon.

### Menu

`liste` est un tableau de lignes `{ text = "…", func = fonction, coche = fonction ou nil }`. `coche` renvoie l'état de la ligne ; elle sert aux réglages qui s'allument et s'éteignent.

Sans appel, BigiUI construit sa propre liste à partir des fonctions publiques de BigiTools 0.20.0. L'appel n'est utile que pour ajouter une fonction.

## 3. Fonctions de BigiTools utilisées par BigiUI

À garder, ou à remplacer par un appel à `BigiUI.MenuBigiTools` :

`BigiTools_Screen()`, `BigiTools_ScreenDirect()`, `BigiToolsGuide.Toggle`, `.ArrowOnly`, `.ResetPosition`, `BigiToolsTips.Toggle`, `BigiToolsOptions.Toggle`, `SlashCmdList.BIGITOOLS` avec `carte`, `minicarte`, `vol`, `radar on`, `radar off`, `bouton`, `etat`, `SlashCmdList.BIGITOOLSGO` avec `stop`.

Cadres dont BigiUI reprend seulement l'apparence : `BigiToolsOptionsFrame`, `BigiToolsAskFrame`, `BigiToolsRadarAlert`, `BigiToolsReminderFrame`, `BigiToolsMarkButton`. Le cadre lu pour décaler les grands titres : `BigiToolsGuideFrame`.

### Apparence de la flèche

`BigiToolsGuide.Style(s)` confie le dessin à BigiUI. La direction, les textes et les actions restent dans BigiTools.

| Champ de `s` | Rôle |
|---|---|
| `scale`, `size`, `gap` | Échelle du cadre, taille de la boussole, interligne |
| `col` | Couleurs des textes, en hexadécimal : `titre`, `gris`, `fait`, `alerte`, `compte` |
| `trail` | Couleur du tracé sur la minicarte |
| `paint(angle, distance, arrive)` | Appelé à chaque image. Angle en radians, sens inverse des aiguilles, 0 droit devant. Sans argument : boussole cachée |
| `layout(dernierTexte, boussole)` | Appelé quand les textes changent |
| `back`, `done` | Boutons « Retour » et « Fait » |

Sans BigiUI, BigiTools garde son propre dessin.

`BigiToolsNav.ground(continent, nord, ouest)` : hauteur du sol en yards, ou `nil`. La traînée s'en sert pour suivre le relief. `BigiToolsNav.job` et `.ensure` donnent le chemin à pied vers une quête.

## 4. Place à l'écran

| Zone | Occupant |
|---|---|
| Autour de la minicarte | `BigiToolsLiveRing`, l'anneau de points lu par l'app. Il recouvre le cadre décoratif de la minicarte, pas son image. Rayon extérieur : `BigiToolsRing.Radius()`, en pixels de l'écran, 0 s'il est absent. Rien de BigiUI ne se pose dessus. |
| Sous l'anneau | Coordonnées du jeu, repoussées par BigiTools. Bouton de BigiUI en bas à gauche, à l'extérieur. Liste des objectifs à partir de 304 pixels du haut. |
| Bloc de pixels | `BigiToolsLiveStrip`, seulement si l'anneau est coupé dans le menu de BigiTools ou si la minicarte n'est pas ronde. |
| Haut centre, de 0 à 110 | Navigation et barre de quêtes de BigiUI. |
| Haut centre, sous 110 | BigiTools : bouton « Cibler » à 112, flèche et consignes à 150, question et rappel. Le radar passe à gauche (x = -360) quand la place est prise. |
| Sous la flèche | Grands titres de BigiUI, décalés quand la flèche est à sa place d'origine. |
| Bas gauche | `BigiToolsScreenStrip` pendant une capture, au-dessus de tout. |
| Minicarte | Jeu et BigiTools. BigiUI pose un seul bouton, à côté. |

La barre de dialogue des quêtes descend plus bas que 110 le temps d'une conversation.

## 5. Inventaire : aucune fonction perdue

| Fonction de BigiTools | Avec BigiUI | Travail restant |
|---|---|---|
| Flèche, distance, consignes, boutons « Fait » et « Retour » | Inchangé | Aucun |
| Tracé et chasse sur la minicarte | Inchangé | Aucun |
| Tracé et chasse sur la grande carte | La touche M ouvre la carte de BigiUI : l'ancien tracé n'y est pas visible | **BigiTools : appeler `BigiUI.Trace`** |
| Tracé sur la carte du jeu et sur OpenMap | Inchangé quand cette carte est ouverte | Aucun |
| Destination sur la carte des vols | La fenêtre de vol reste celle du jeu | À vérifier en jeu |
| Bouton « Cibler », sa touche, son illumination | Inchangé : les vraies barres de nom du jeu restent actives, leurs évènements aussi | À vérifier en jeu |
| Repère posé par `/bt va` | TomTom s'il est présent, sinon le repère du jeu, affiché aussi sur la carte de BigiUI | Aucun |
| Question avec ou sans capture | Longue-vue inchangée, entrées dans le menu BigiTools | Aucun |
| Liaison en direct (anneau de la minicarte, ou bloc de pixels) : perso connecté, guide chargé, questions `/bt` | Inchangée | À vérifier en jeu |
| Position en donjon, lue sur l'image de la minicarte | Inchangée tant que rien ne couvre la minicarte | À vérifier en jeu |
| Avancement partagé avec le groupe (messages d'addon, préfixe `BigiTools`) | Inchangé | À vérifier en jeu |
| Vitesse de monture mesurée, journal de la flèche | Inchangés | Aucun |
| Radar de groupes, bouton « Chuchoter » | Ouvre la messagerie de BigiUI | À vérifier en jeu |
| Prix et conseils dans les infobulles | Infobulles du jeu conservées dans toutes les fenêtres | À vérifier en jeu |
| Relevés : sacs, banque, courrier, métiers, quêtes, talents, réputations, maîtres | Le jeu envoie toujours ses évènements : les fenêtres de BigiUI passent par lui | À vérifier en jeu |
| Journaux de combat et de chat | Inchangés | Aucun |
| Rappel des mises à jour, réglages | Même contenu, apparence de BigiUI | Aucun |
| Messages privés lus dans `WIM.lua` par l'app | WIM est remplacé par la messagerie de BigiUI | **App : lire `BIGILUA.lua`** |

## 6. Messages privés

Fichier `WTF\Account\<compte>\SavedVariables\BIGILUA.lua`, variable `BIGILUA_DB`.

```lua
BIGILUA_DB.royaume = "…"                    -- GetRealmName()
BIGILUA_DB.messages[cle] = {
  nom = "Prénom Nom",                       -- correspondant
  bnet = true,                              -- facultatif : contact Battle.net, cle = "bn:Nom#1234"
  l = { { t = 1766450000, m = 1, s = "texte", p = "Perso", k = "Perso-Royaume" }, ... },
}
```

- `t` : heure Unix. `m = 1` : message envoyé, absent : message reçu. `s` : texte. `p` : nom du personnage. `k` : sa clé complète, la même que `BigiToolsKey`.
- Une ligne avec `i = 1` est une information de l'interface : l'ignorer.
- `k` manque sur les messages rangés avant la 0.11.1 et sur ceux repris de WIM, qui ne connaît que le nom court. L'app retrouve alors le personnage d'après les sessions de jeu.
- L'app n'importe pas deux fois un message : même contact, même sens, même texte, à 3 secondes près.
- Durée de garde : 730 jours et 3 000 messages par conversation.
- Côté app : ajouter `BIGILUA.lua` à `HANDLERS` dans `engine/src/ingest.js` et à `WATCHED` dans `engine/src/service.js`.

## 7. Installateur unique

L'installateur est celui de BigiTools, auquel s'ajoute le dossier `BIGILUA`.

1. Refuser de continuer tant que le jeu est ouvert.
2. Montrer ce qui va être mis de côté, puis demander l'accord.
3. Copier `WTF` avant tout changement.
4. Renommer `Interface\AddOns` en `Interface\AddOns.old-AAAA-MM-JJ`. Ne rien supprimer.
5. Créer un dossier `AddOns` neuf avec BigiTools, ses cartes `BigiTools_Nav_*` et BigiUI. Reprendre depuis l'ancien dossier les fichiers que l'app écrit dans l'addon BigiTools : `Needs.lua`, `Reminder.lua`, `ItemTips.lua`, `Plan.lua`. Ne jamais les remplacer par les fichiers vides du paquet.
6. Ne remettre aucun autre addon. Seule exception : `TradeSkillMaster` et `TradeSkillMaster_AppHelper`, nécessaires à l'application TSM pour écrire les prix. L'addon est désactivé : rien ne s'affiche en jeu.
7. Ensuite, à la demande, remettre un addon depuis l'ancien dossier, avec ceux dont il dépend (page Addons de l'app, « Anciens addons »).
8. Proposer « Revenir à l'ancienne interface », qui remet l'ancien dossier `AddOns` en place. La copie de `WTF` ne revient que sur demande : elle effacerait les réglages faits depuis.

Tous les addons sont mis de côté :

| Addon | Ce que l'app y lit | Remarque |
|---|---|---|
| `TradeSkillMaster_AppHelper` | Prix du serveur, mis à jour par l'application TSM | Gardé avec `TradeSkillMaster`, désactivé en jeu (`AddOns.txt` et `DefaultState`), sauf s'il a été remis depuis la page Addons |
| `Auctionator` | Prix relevés à l'hôtel des ventes, s'il est présent | Facultatif |
| `ForeverDungeonJournal`, `Questie`, `QuestieDB` | Plus rien depuis BigiTools 0.19.0 : l'app télécharge leurs données | Inutiles |
| `OpenMap`, `TomTom` | Utilisés seulement s'ils sont présents | Facultatifs |
| `WIM` | Messages privés | L'installateur copie son historique, repris par BigiUI au premier lancement |
| `DBM-*` | Rien | Compatible : la liste d'objectifs de BigiUI s'efface pendant un boss pour laisser la place à ses barres |

L'historique de WIM est copié par l'installateur dans un addon de données, `BIGILUA_WIM`, retiré une fois lu.

Réglages de départ : ceux de BigiUI sont dans l'addon, distance de caméra maximale comprise. Aucun fichier `WTF` n'est à fournir. Touches, macros et barres d'action viennent du compte et ne changent pas.

## 8. Vérification

Essais hors du jeu, avec le vrai code des deux addons : `tests/test_bigitools.py`.

À faire en jeu, avec BigiUI et BigiTools seuls :

- [ ] Ouvrir la carte avec M pendant un guide : tracé, points de chasse et arrivée visibles, petit et grand format.
- [ ] Ouvrir un maître de vol : la destination est entourée.
- [ ] Approcher le PNJ de l'étape : le bouton « Cibler » apparaît et cible.
- [ ] Bouton de la minicarte, « BigiTools » : chaque ligne répond.
- [ ] Longue-vue : la capture part et l'app la reçoit.
- [ ] Bande de pixels : l'app reste reliée, y compris carte et sacs ouverts, et en combat.
- [ ] Survoler un objet dans les sacs, chez un marchand, à la banque et au courrier : prix et conseil présents.
- [ ] Ouvrir banque, courrier, métier et maître, puis « État de la collecte » : relevés à l'instant.
- [ ] Recevoir et envoyer un message privé, recharger l'interface : l'app l'affiche.
- [ ] Radar : « Chuchoter » ouvre la conversation.
