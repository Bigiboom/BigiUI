# Essais dans le vrai jeu

Relevé du 24 décembre 2026, client World of Warcraft: Forever 1.60.1.71619 (Windows, français, 1920 × 1080). Les tests automatiques utilisent un simulateur. Cette page dit ce qui a été vu dans le vrai client, et ce qui ne l'a pas été.

## Vu et vérifié

| Écran ou situation | Personnages |
|---|---|
| Combat contre des monstres, butin, points de combo, compteur de dégâts | Voleur 18 |
| Rechargement de l'interface en plein combat : tout est affiché, le sort part, le combat se termine normalement | Voleur 18 |
| Totems, enchantement d'arme | Chaman 16 |
| Incantation, création d'objet, roue d'actions, grimoire, talents, carte | Mage 57 |
| Dialogue, banque, courrier (réception et rédaction), marchand | Chasseur 38 |
| Hôtel des ventes : achat, recherche, fiche d'objet, vente, enchères | Chasseur 38 |
| Menu Pause, options, macros, liste des add-ons, aide, écran d'absence | Chasseur 38 |
| Première connexion d'un personnage de bas niveau | Druide 2 |
| Personnage neuf : fiche, talents, métiers, quêtes, groupes, collections, sacs, liste des add-ons | Paladin 1 |
| Portraits du joueur et d'un monstre, suivis en rafale pendant un combat | Voleur 18, Mage 57 |
| Plan de donjon ouvert depuis la carte, étages, retour à la carte | Mage 57 |
| Collections, recherche dans le grimoire, message privé reçu | Mage 57 |
| Recherche de groupes par donjon et par raid | Chasseur 38 |
| Zones de « Déplacer les éléments », talents, métiers | Chaman 16 |
| Confirmation de déconnexion | Paladin 1 |
| Réglages propres à chaque personnage | Voleur, Mage, Chasseur |

L'addon note dans son fichier de réglages ses erreurs Lua et les actions bloquées par le jeu. Aucune à la fin des essais.

Ordre mesuré au rechargement en combat : `ADDON_LOADED`, `PLAYER_LOGIN`, `PLAYER_ENTERING_WORLD`, puis `PLAYER_REGEN_DISABLED`. `InCombatLockdown()` est faux jusqu'au dernier, donc les boutons protégés se construisent. Si un client posait le verrou plus tôt, l'addon attendrait la fin du combat.

## Trouvé en jeu, invisible dans le simulateur

- Texture disparue quand son masque appartient à un autre cadre.
- Vie du joueur parfois masquée par le jeu hors combat aussi.
- Totem absent annoncé avec une durée nulle.
- Prénom commun à tous les personnages d'un compte : le nom de famille les distingue.
- Icônes des macros effacées par l'habillage des boutons.
- Tête de certaines créatures hors du portrait, même au repos.
- Flèche du personnage dessinée sur le plan d'un donjon où il n'est pas.
- Souris qui traverse une page plein écran : clic et infobulle sur un sort caché derrière.
- Lien de talents déclaré dans les deux sens par le jeu, tracé par-dessus les rangs.
- Statistique que le jeu laisse vide : son texte se relit `nil`, pas une chaîne vide.
- Confirmations du jeu : bordure et boutons propres à Forever, restés rouges et dorés.
- Message privé affiché par-dessus le menu Pause. La correction n'a été contrôlée que dans le simulateur.
- Page plein écran qui glissait avec la souris : le jeu perdait l'élément survolé une image sur quelques-unes, et le clic tombait à côté. Les pages sont maintenant immobiles une fois ouvertes.
- Police pas encore chargée juste après le lancement du jeu : sa lecture ne rend rien, et le grimoire s'ouvrait vide.
- Menus de sorts du jeu (portails, auras, postures, pistage) : leur code n'accepte que les boutons d'origine. BigiUI ouvre le sien, essayé en jeu hors combat à la touche, à la souris, dans la roue et dans le grimoire. L'ouverture en combat n'a été contrôlée que dans le simulateur.
- Bouton sécurisé accroché à une page : le jeu protège aussi la page, qui ne s'ouvre plus en combat. Mesuré dans le client avec `IsProtected`. `tests/test_protege.py` reproduit cette règle sur toutes les pages.
- Début du combat : `InCombatLockdown()` est encore faux pendant `PLAYER_REGEN_DISABLED`, mesuré au premier coup reçu. Le grimoire s'ouvre et se ferme ensuite en plein combat.

Chaque cas a son test dans `tests/test_situations.py` ou `tests/test_parcours.py`, vérifié sur l'ancien code puis sur le nouveau.

## Traînée, aura et ajout à la roue (24 décembre 2026)

- Traînée au sol : posée sur la route, elle contourne un bâtiment et garde sa place quand la vue tourne. Quête visée depuis la liste, carte ouverte, arrêt du jeu : le repère est rendu.
- Le jeu donne la place d'un repère à l'écran (`C_Navigation.GetFrame`), et cette mesure n'est pas secrète hors combat. L'inclinaison enregistrée (`cameraSavedPitch`) n'est écrite qu'au rechargement, et `GetCursorDelta` ne bouge pas pendant la visée au clic droit.
- But dans le dos : le repère de mesure se repose devant la caméra, et la traînée reste visible dans les quatre directions essayées.
- Caméra plaquée contre un mur : la distance de vue rendue par le jeu reste celle demandée, la traînée se décale tant que l'obstacle est là.
- Aura d'un objet : place et taille contrôlées sur une boîte aux lettres, forcée pour l'essai. Une boîte aux lettres reste éteinte en temps normal.
- Sort ajouté à la roue puis retiré, par la touche, depuis le grimoire.

## Guides (24 décembre 2026)

- Chaman de niveau 16 dans les Tarides : 262 guides proposés, suggestions à son niveau, ses métiers reconnus.
- Guide suivi, étape, distance et boussole affichées ; traînée au sol et itinéraire de la carte vers la même étape. « Fait », menu du clic droit, reprise après rechargement de l'interface.
- Guide de cuisine : achats, prix du marchand seulement, passage d'un guide à l'autre, arrêt.
- Aucune étape n'a été jouée jusqu'au bout : l'avancement automatique est contrôlé dans le simulateur.

## Pas encore essayé en jeu

- Dégâts à venir et crâne sur une vraie cible, repère de quête sur les monstres, durée des vols, passage à un nouveau rang.

- Donjon, raid, champ de bataille et cadres de groupe avec d'autres joueurs. Le calcul de distance de ces cadres a été contrôlé seul, en combat.
- Boss, avec ou sans DBM.
- Véhicule et contrôle mental.
- Manette en main. Seule la reprise des touches quand le jeu repose les siennes a été contrôlée dans le client.
- Achat, vente, envoi de courrier et échange : les fenêtres ont été ouvertes, aucune transaction n'a été faite.
- Mac.

Pour ces cas, seuls les tests du simulateur existent.

## Ligne au sol (25 décembre 2026)

Elle remplace la brume. Banc `tests/banc_trainee.py` : courses de deux minutes sur les vraies cartes des Tarides, caméra basse, normale et verticale, jeu rapide et lent. Aucune coupure ; la ligne suit la route sur trois cents mètres. L'ancienne version coupait 14 à 21 fois par course.

À voir en jeu : tenue en course et à monture, distance minimale du repère (7 m), lisibilité au loin et sur la neige, coût en images par seconde.

Premier essai en jeu, Mont Hyjal : la ligne traversait le sol en dents de scie. Les cartes de marche arrondissent la hauteur à deux mètres et comptent parfois une cime comme sol. Les addons `BIGILUA_Relief_*` (outils/relief.mjs) donnent le terrain au quart de mètre ; le banc court aussi à Hyjal, Reflet-de-Lune et Mille pointes.

Troisième essai, confirmé en jeu : la ligne tient la route. Elle est ensuite devenue facultative et éteinte ; un feu follet parcourt la même route, avec la couleur du thème. L'échelle générale de l'interface date du même jour.

À voir en jeu : le feu follet seul, et l'échelle à 80 et 120 %.

L'installateur de BigiTools copie les trois dossiers de relief en plus de `BIGILUA` depuis la 1.0.12.

Deuxième essai à Hyjal : ligne écrasée vers un horizon trop bas. Relevé en jeu (`tests/releve_camera.txt`) : le repère du joueur est affiché à la hauteur du personnage et non du sol, l'angle vertical vaut 0,6 fois cameraFov, le repère bouge sans retard, pivot de 2,85 pour un mort-vivant sur monture. Avec ces règles, le calcul retrouve l'écran à 0,2 pixel. Reste à relever : le pivot à pied et pour les autres races.

## 1.0.13

Vus en jeu : encyclopédie, sorts et recettes à apprendre, adresses cliquables, copie de la discussion, pause de la mana, ensembles d'équipement (création et suppression), ouverture des sorts au clic.

Simulateur seulement : pêche, entrées de donjon, barres remises, soins d'urgence, butin rapide, coquillages, créatures rares, échange d'un ensemble, bijou de monture, note depuis le menu d'un joueur.

## 1.0.14

Vus en jeu : changement de layer avec LayerSwap, roue ouverte tant que la touche est tenue, ouverture des sacs et des talents.

Simulateur seulement : effet du clic sur la roue, marques sur les objets, barre de changement de spécialisation.

## 1.0.15

Défauts relevés en jeu dans la 1.0.14 : objets des sacs refusés au clic, alertes de sorts décalées après un changement de taille, vue du ciel décalée sur la carte, feu follet à travers les murs, images figées pendant le calcul d'un long trajet, repères de la carte de BigiTools qui clignotent.

Corrections contrôlées dans le simulateur et sur les vraies données de terrain. Elles n'ont pas encore été revues en jeu.

## 1.0.21

Guide choisi dans BigiTools et guides intégrés à BigiUI.

Contrôlé dans le simulateur : guide choisi dans BigiTools, BigiTools sans guide choisi, BigiUI sans BigiTools, guide éteint dans les options de BigiTools, guide terminé, /reload dans chaque cas. Quêtes passées dans l'application : même étape en jeu et dans l'application, sur trois guides. Pas encore vu en jeu.

## 1.0.20

Dégâts à venir sur la barre de vie ennemie, effet sur la durée raté.

Relevé dans le vrai jeu le 27/12/2026 : le jeu annonce un sort d'ombre raté avec l'école physique, au moment du lancer. La correction de la 1.0.18 l'ignorait, la vie restait grisée. Un effet qui prend est annoncé sur l'ennemi en 0,1 s au plus.

Contrôlé dans le simulateur avec les messages relevés en jeu. La barre corrigée n'a pas encore été revue en jeu sur un effet raté, ni en groupe.

## 1.0.19

Version de corrections. Essais du 27/12/2026 dans le vrai jeu, sur plusieurs personnages.

Vu en jeu :
- feu follet suivi dans Orgrimmar, à l'auberge, à la porte sud et en Durotar : visible 100 % du temps sur 441 s, sans coupure ;
- désenchantement d'un objet vert, du choix de l'objet au butin ;
- page Personnage ouverte en combat, bouclier du prêtre, effet sur la durée, consommable utilisé depuis les sacs, rappel cliqué sous le personnage.

Contrôlé dans le simulateur seulement : aura d'un autre paladin, fiche d'un joueur parti du raid, argent chez le marchand, titres mis en attente en combat, corrections de la manette.

Jamais vu en jeu : donjon, raid, groupe, manette, effet sur la durée raté, enchantement d'un objet.

Limite connue : le feu follet peut rester visible devant un obstacle mince, comme un poteau.

## 1.0.18

Défaut relevé en jeu dans la 1.0.17 : un effet sur la durée raté ou résisté restait compté dans les dégâts à venir.

Simulateur seulement : correction pour un effet raté, résisté ou relancé, et pour les sorts à projectile.

Limite connue : en groupe et en raid, un saignement raté reste compté.

## 1.0.17

Vus en jeu à Orgrimmar, à pied : montée complète de la tour du maître de vol, avec la distance qui baisse jusqu'en haut ; entrée dans l'auberge en quittant le trajet ; rechargement contre un mur ; glissade du haut de la tour jusqu'à la rue.

Simulateur seulement : chute à la verticale depuis un pont ou un rebord, « Sur place » un étage sous la cible, cadre du familier déplacé à la main, profil d'une version passée importé, guide caché derrière une demande du jeu.

Pas encore essayés : donjons, raids, groupe, manette, formes du druide.

## 1.0.16

Vus en jeu, sur des personnages de niveau 3 à 57 : options dans les cinq thèmes, tailles de l'interface de 0,75 à 1,25 et du suivi de 0,6 à 1,5, sacs, consommables, banque, courrier, marchand, hôtel des ventes, carte des vols, encyclopédie, combats de chasseur, de chaman et de voleur, rechargement en plein combat, mort et retour au corps, pierre de foyer. Dans l'hôtel des ventes d'Orgrimmar, le nombre d'images par seconde est le même avec et sans BigiUI.

Simulateur seulement : chemin après une chute ou juste après un rechargement, cadre du familier déplacé à la main, profil d'une version passée importé, guide caché derrière une demande du jeu, distance au pied d'une tour.

Pas encore essayés : donjons, raids, groupe, manette, formes du druide.
