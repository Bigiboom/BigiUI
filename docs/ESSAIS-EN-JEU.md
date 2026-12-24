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

## Pas encore essayé en jeu

- Donjon, raid, champ de bataille et cadres de groupe avec d'autres joueurs. Le calcul de distance de ces cadres a été contrôlé seul, en combat.
- Boss, avec ou sans DBM.
- Véhicule et contrôle mental.
- Manette en main. Seule la reprise des touches quand le jeu repose les siennes a été contrôlée dans le client.
- Achat, vente, envoi de courrier et échange : les fenêtres ont été ouvertes, aucune transaction n'a été faite.
- Mac.

Pour ces cas, seuls les tests du simulateur existent.
