local _, B = ...
-- Catalogue des réglages. Une ligne par réglage : la fenêtre (Fenetre.lua) les dessine, la recherche les parcourt.
-- Un réglage sans « direct » s'applique au prochain rechargement : la fenêtre le compte et propose de recharger.
local function lire(o)
  local d = B.db
  if o.table then local v = d[o.table][o.cle] if v == nil then return o.depart end return v end
  local v = d[o.cle]
  if v == nil then return o.depart end
  return v
end
-- Derniers changements, pour les annuler un par un. Un curseur que l'on tire ne compte que pour un.
local pile = {}
local function ecrire(o, v, retour)
  if not retour then
    local avant, p = nil, pile[#pile]
    if o.table then avant = B.db[o.table][o.cle] else avant = rawget(B.profil, o.cle) end
    if not (p and p.o == o and GetTime() - p.t < 1.5) then pile[#pile + 1] = { o = o, v = avant, lie = o.lie and { rawget(B.profil, o.lie) } or nil, t = GetTime() } if #pile > 40 then table.remove(pile, 1) end else p.t = GetTime() end
  end
  if v == o.depart then v = nil end
  if o.table then B.db[o.table][o.cle] = v else B.db[o.cle] = v end
  if o.suite then o.suite(v) end
  if o.direct then for _, relit in ipairs(B.relit) do B.Garde("réglage appliqué", relit)() end end
end
B.LitOption, B.EcritOption = lire, ecrire
-- Changement de plusieurs réglages à la fois : « rend » remet l'état d'avant.
function B.Retient(nom, rend) pile[#pile + 1] = { nom = nom, rend = rend, t = 0 } if #pile > 40 then table.remove(pile, 1) end end
function B.RetientReglages(nom, cles)
  local avant = {} for _, k in ipairs(cles) do avant[k] = rawget(B.profil, k) end
  B.Retient(nom, function() for _, k in ipairs(cles) do B.db[k] = avant[k] end end)
end
function B.AnnuleOption() local p = pile[#pile] if p and p.rend then if p.rend() ~= false then pile[#pile] = nil end return p end p = table.remove(pile) if p then ecrire(p.o, p.v, true) if p.lie then B.db[p.o.lie] = p.lie[1] end return p.o end end
function B.PeutAnnuler() return #pile > 0 and (pile[#pile].nom or pile[#pile].o.nom) end
function B.DepartOption(o) if o.table or o.depart ~= nil then return o.depart end return B.DEFAUTS[o.cle] end

local function case(cle, nom, aide, direct, suite) return { t = "case", cle = cle, nom = nom, aide = aide, direct = direct, suite = suite } end
local function module(cle, nom, aide) return { t = "case", table = "eteints", cle = cle, inverse = true, nom = nom, aide = aide } end
local function curseur(cle, nom, aide, mini, maxi, pas, unite, direct, suite) return { t = "curseur", cle = cle, nom = nom, aide = aide, mini = mini, maxi = maxi, pas = pas, unite = unite, direct = direct, suite = suite } end
local function taille(cle, nom, aide) return curseur(cle, nom, aide or "Agrandit ou réduit l'ensemble.", .6, 1.6, .05, "%", true, function() B.Echelles() end) end
local function choix(cle, nom, aide, valeurs, direct, suite) return { t = "choix", cle = cle, nom = nom, aide = aide, valeurs = valeurs, direct = direct, suite = suite } end
local PRESENCES = { { "auto", "Automatique" }, { "toujours", "Toujours" }, { "combat", "En combat" }, { "survol", "Au survol" } }
local function presence(cle, nom, aide) return { t = "choix", table = "modes", cle = cle, depart = B.MODES[cle] or "auto", nom = nom or "Présence à l'écran", aide = aide, valeurs = PRESENCES, direct = true } end
local function opacite(cle, direct) return { t = "curseur", table = "opacites", cle = cle, depart = 1, nom = "Opacité", aide = "Transparence de l'élément quand il est affiché.", mini = .2, maxi = 1, pas = .05, unite = "%", direct = direct ~= false } end
local function couleur(cle, nom, aide, origine) return { t = "couleur", table = "couleurs", cle = cle, nom = nom, aide = aide, origine = origine } end
local function titre(s) return { t = "titre", nom = s } end
local function action(nom, aide, texte, f) return { t = "action", nom = nom, aide = aide, texte = texte, action = f } end
local function manette() if B.ManetteMaj then B.ManetteMaj() end end
local deplacer = action("Déplacer les éléments", "Chaque élément se glisse à la souris. Clic droit : position d'origine.", "Déplacer", function() B.Deplacer() end)

function B.Catalogue()
  if B.catalogue then return B.catalogue end
  local C = {}
  local function page(groupe, cle, nom, icone, resume, l) l.groupe, l.cle, l.nom, l.icone, l.resume = groupe, cle, nom, icone, resume C[#C + 1] = l end

  page("Départ", "decouvrir", "Découvrir", "sparkles", "Le fonctionnement de l'interface en une page.", { speciale = "decouvrir" })
  page("Départ", "themes", "Thèmes", "palette", "L'apparence générale, appliquée au rechargement.", { speciale = "themes",
    titre("Personnaliser le thème"),
    choix("accent", "Couleur d'accent", "Traits, sélections et boutons principaux.", { { "theme", "Du thème" }, { "classe", "De la classe" }, { "perso", "Personnalisée" } }),
    { t = "couleur", cle = "accentCouleur", nom = "Accent personnalisé", aide = "Utilisé avec le choix « Personnalisée ».", origine = B.GLACE, lie = "accent", suite = function(v) if v then B.db.accent = "perso" end end },
    choix("forme", "Forme des éléments", "Barres, lames, boutons et panneaux.", B.FORMES),
    choix("police", "Police", "Toutes les polices fournies sont libres.", (function() local l = { { "theme", "Celle du thème" } } for _, p in ipairs(B.POLICES) do l[#l + 1] = p end return l end)()),
    curseur("tailleTextes", "Taille des textes", "Agrandit les textes sans changer les cadres.", .85, 1.3, .05, "%"),
    choix("contraste", "Lisibilité des textes", "Normale : lettres cernées de noir par-dessus le décor. Renforcée : dans les fenêtres aussi. Le compteur et les objectifs ont leur propre fond.", { { "doux", "Douce" }, { "normal", "Normale" }, { "fort", "Renforcée" } }),
    curseur("lueurs", "Lumières", "Force des halos et des reflets. À zéro, l'interface devient mate.", 0, 1.5, .1, "%"),
    choix("decors", "Fond des grands écrans", "Personnage, grimoire, talents, carte…", { { "theme", "Du thème" }, { "lieux", "Paysages" }, { "uni", "Uni" } }),
    curseur("decorForce", "Luminosité des paysages", "Les textes restent lisibles quand le fond est plus sombre.", .3, 1.2, .1, "%"),
    case("anims", "Animations", "Mouvements, icônes qui volent, profondeur. À couper sur une machine modeste.", true) })
  page("Départ", "disposition", "Disposition", "layout-dashboard", "La place de chaque élément à l'écran.", { speciale = "dispositions",
    titre("Placer à la main"), deplacer })
  page("Départ", "echelle", "Échelle", "ouvre", "Tout d'un coup, ou élément par élément.", {
    curseur("tailleInterface", "Échelle de l'interface", "Tous les éléments ensemble. Sauf la minicarte et cette fenêtre.", .6, 1.5, .05, "%", true, function() B.Echelles() end),
    titre("Élément par élément"),
    taille("tailleLames", "Lames"), taille("tailleCadres", "Joueur et cible"), taille("tailleGroupe", "Groupe et raid"), taille("tailleCompteur", "Compteur"), taille("tailleQuetes", "Quêtes et dialogues"), taille("tailleSuivi", "Liste des objectifs"), taille("tailleGuide", "Étape du guide"),
    taille("tailleFenetres", "Fenêtres"), taille("tailleMessages", "Messages privés"), taille("tailleMenu", "Menu et sacs"), taille("tailleRoue", "Roue"), taille("tailleProcs", "Alertes de proc"), taille("manetteTaille", "Croix de la manette") })
  page("Départ", "couleurs", "Couleurs", "blend", "Les couleurs utiles en jeu, hors classes et raretés.", {
    titre("Vie et ressources"),
    couleur("vie", "Vie du joueur", "Sans choix : la couleur de la classe.", B.VIE), couleur("mana", "Mana", nil, { .15, .34, .64 }), couleur("manque", "Vie manquante du groupe", "Fond des cadres de groupe et de raid.", B.MANQUE),
    titre("Cibles"),
    couleur("hostile", "Ennemi", "Cadre de cible et barre de nom.", { .86, .27, .24 }), couleur("neutre", "Neutre", nil, { .9, .75, .25 }), couleur("ami", "Allié", nil, { .3, .72, .4 }), couleur("menace", "Ennemi qui vise le joueur", "En groupe, sur la barre de nom.", { 1, .58, .15 }),
    titre("Incantations"),
    couleur("sortMoi", "Incantation du joueur", nil, { .36, .74, .86 }), couleur("sortEnnemi", "Incantation ennemie", "Une incantation impossible à interrompre reste grise.", { .86, .56, .1 }) })

  page("Combat", "lames", "Lames", "barres", "Les barres d'action, en bas de l'écran.", {
    module("lames", "Utiliser les lames", "Désactivé : les barres d'action du jeu restent en place."),
    presence("lames", nil, "Automatique : combat, souris proche, Maj, Ctrl ou Alt."), opacite("lames"), taille("tailleLames", "Taille"),
    case("lameCible", "Visibles avec une cible attaquable", "Pour préparer une attaque avant le combat.", true), curseur("lameAttente", "Délai avant de s'effacer", "Après le combat ou la dernière touche.", 0, 30, 1, "s", true),
    titre("Forme"),
    curseur("lameLarge", "Largeur au repos", "À 28, des lames fines. À 52, des icônes presque entières.", 18, 60, 1, "px"), curseur("lamePleine", "Largeur sous la souris", "La lame survolée s'élargit pour montrer l'icône entière.", 28, 90, 1, "px"), curseur("lameHaut", "Hauteur", nil, 30, 80, 1, "px"), curseur("lameEcart", "Écart entre les lames", nil, 0, 16, 1, "px"),
    curseur("lameFond", "Fond sous les lames", nil, 0, .5, .05, "x2", true),
    titre("Informations"),
    case("lameTouches", "Raccourcis sous les lames", nil, true), case("lameDecompte", "Temps de recharge en chiffres", "La recharge globale n'est jamais comptée.", true), case("lamePortee", "Raccourci rouge hors de portée", nil, true), case("lameEclat", "Éclairage à l'appui", nil, true), case("lameVie", "Traits de vie et de mana sous les lames", nil, true),
    titre("Autour des lames"),
    module("recharges du jeu", "Masquer les recharges du jeu", "Le gestionnaire de recharges du jeu répète les lames. Désactivé : il reste affiché."),
    module("postures et familier", "Postures et ordres du familier"), presence("postures", "Présence des postures et du familier"),
    titre("Propre à la classe"),
    module("ressources de classe", "Points de combo, mana du druide, barre de totems", "Points de combo du voleur et du druide, mana du druide en forme animale, totems du chaman."), presence("combo", "Présence", "Automatique : combat, ou cible attaquable."), taille("tailleCombo", "Taille") })
  page("Combat", "roue", "Roue", "circle-dot-dashed", "Les actions sans touche, réunies sous la souris.", { speciale = "roue",
    module("roue", "Utiliser la roue"), { t = "touche", cle = "roue", nom = "Touche de la roue", aide = "Maintenue, la roue reste ouverte : un clic par action. Relâchée, elle se ferme." }, taille("tailleRoue", "Taille") })
  page("Combat", "cadres", "Joueur et cible", "heart-pulse", "Vie, ressources, incantations et effets.", {
    module("cadres", "Utiliser ces cadres", "Désactivé : les cadres du joueur et de la cible du jeu restent en place."),
    presence("joueur", "Présence du joueur", "Automatique : combat, cible ou survol."), { t = "curseur", table = "opacites", cle = "joueur", depart = 1, nom = "Opacité du joueur", mini = .2, maxi = 1, pas = .05, unite = "%", direct = true },
    presence("cible", "Présence de la cible"), { t = "curseur", table = "opacites", cle = "cible", depart = 1, nom = "Opacité de la cible", mini = .2, maxi = 1, pas = .05, unite = "%", direct = true }, taille("tailleCadres", "Taille"),
    titre("Forme"),
    curseur("cadreLarge", "Largeur", nil, 220, 460, 10, "px"), curseur("cadreVieHaut", "Hauteur de la vie", nil, 14, 44, 1, "px"), curseur("cadreManaHaut", "Hauteur de la ressource", nil, 4, 20, 1, "px"),
    choix("cadrePortraits", "Portraits", "Animé : le modèle du personnage réagit aux coups et aux sorts.", { { "anime", "Animés" }, { "image", "Image fixe" }, { "aucun", "Aucun" } }), curseur("cadrePortraitTaille", "Taille des portraits", nil, .5, 1.2, .02, "%"),
    titre("Nombres"),
    choix("cadreValeurs", "Vie et ressource", nil, { { "tout", "3400 / 5000" }, { "actuel", "3400" }, { "aucun", "Aucun" } }, true), choix("cadreNombres", "Écriture", "Abrégés : 3,4 k.", { { "entiers", "Entiers" }, { "courts", "Abrégés" } }, true),
    case("cadrePct", "Pourcentage de vie"), case("cadreNiveau", "Niveau"), module("pause de la mana", "Pause de la mana", "Un trait se vide sous la mana du joueur pendant les cinq secondes sans récupération, après un sort."), case("cadreBouclier", "Montant du bouclier", "Affiché à l'intérieur de la barre, à l'opposé de la vie."), case("cadreClasse", "Joueurs en couleur de classe", nil, true),
    titre("Effets"),
    case("effetsDiscrets", "Améliorations discrètes en combat", "Elles pâlissent pour laisser ressortir les effets négatifs. Pleines au survol.", true), case("cadreBuffs", "Améliorations"), curseur("cadreTailleBuffs", "Taille des améliorations", nil, 20, 48, 1, "px"), case("cadreDebuffs", "Effets négatifs"), choix("cadreAutres", "Effets des autres joueurs sur la cible", "Au survol : seuls ceux du joueur restent affichés.", { { "survol", "Au survol" }, { "toujours", "Toujours" }, { "jamais", "Jamais" } }), curseur("cadreTailleDebuffs", "Taille des effets négatifs", nil, 20, 48, 1, "px"), case("cadreDurees", "Durée sur les icônes"),
    titre("Incantations et repères"),
    case("cadreIncante", "Incantation du joueur", "Désactivée : la barre du jeu revient."), case("cadreSortCible", "Incantation de la cible"), case("cadreVise", "Cible de la cible"), case("cadreChevron", "Chevron au-dessus de la cible", nil, true), case("cadreDanger", "Bords rouges quand la vie est critique") })
  page("Combat", "groupe", "Groupe et raid", "users", "Les cadres des alliés, du familier et du focus.", {
    module("groupe et raid", "Utiliser ces cadres", "Désactivé : les cadres de groupe du jeu restent en place."),
    presence("groupe"), opacite("groupe"), taille("tailleGroupe", "Taille"), presence("familier", "Présence du familier"),
    action("Sorts au clic", "Soigner d'un clic sur le cadre d'un allié. Ouvre le réglage du jeu.", "Ouvrir", function() if B.SortsAuClic() and B.fenetre then B.fenetre:Hide() end end),
    titre("Groupe"),
    curseur("groupeLarge", "Largeur", nil, 120, 320, 5, "px"), curseur("groupeHaut", "Hauteur", nil, 26, 64, 1, "px"), curseur("groupeEcart", "Écart", nil, 6, 60, 1, "px"), choix("groupeSens", "Alignement", nil, { { "colonne", "En colonne" }, { "ligne", "En ligne" } }), case("groupePortraits", "Portraits"),
    titre("Raid"),
    curseur("raidLarge", "Largeur d'une case", nil, 60, 180, 2, "px"), curseur("raidHaut", "Hauteur d'une case", nil, 24, 60, 1, "px"), curseur("raidEcart", "Écart", nil, 0, 20, 1, "px"), choix("raidSens", "Groupes de raid", nil, { { "colonnes", "En colonnes" }, { "lignes", "En lignes" } }), case("raidPortraits", "Portraits"), curseur("raidDebuffs", "Effets négatifs par case", nil, 0, 4, 1, ""), choix("raidFiltre", "Effets négatifs montrés", "Importants : ceux que le jeu réserve aux cadres de raid, dont les effets à dissiper.", { { "dissipables", "Importants" }, { "tous", "Tous" } }),
    titre("Informations"),
    choix("groupePct", "Pourcentage de vie", nil, { { "entame", "Si blessé" }, { "toujours", "Toujours" }, { "jamais", "Jamais" } }, true), case("groupeClasse", "Vie en couleur de classe", "Sinon la vie est grise pour tous.", true), curseur("groupeLoin", "Opacité hors de portée", nil, .1, 1, .05, "%", true),
    titre("Effets sur le groupe"),
    case("groupeDissipe", "Effets dissipables en avant", "Ceux que le joueur peut retirer passent devant, en plus grand."), curseur("groupeDebuffs", "Effets négatifs affichés", nil, 0, 8, 1, ""), curseur("groupeTailleDebuffs", "Taille des effets négatifs", nil, 14, 40, 1, "px"), curseur("groupeBuffs", "Améliorations du joueur affichées", "Seulement celles lancées par le joueur.", 0, 8, 1, ""), curseur("groupeTailleBuffs", "Taille des améliorations", nil, 12, 36, 1, "px") })
  page("Combat", "plaques", "Barres de nom", "viseur", "Les barres au-dessus des ennemis.", {
    module("plaques de nom", "Utiliser ces barres", "Désactivé : les barres de nom du jeu restent en place."),
    titre("Forme"),
    curseur("plaqueLarge", "Largeur", nil, 90, 260, 2, "px"), curseur("plaqueHaut", "Hauteur", nil, 8, 30, 1, "px"), case("plaqueGrossit", "La cible grandit", nil, true), curseur("plaqueAutres", "Opacité des autres ennemis", "Quand une cible est choisie.", .2, 1, .05, "%", true), curseur("plaqueDistance", "Distance d'affichage", nil, 20, 60, 1, " m"),
    titre("Informations"),
    case("plaqueNom", "Nom"), case("plaqueNiveau", "Niveau"), case("plaquePct", "Pourcentage de vie"), case("plaqueMenace", "Couleur quand l'ennemi vise le joueur", "En groupe seulement.", true),
    case("plaqueDegats", "Dégâts à droite de la barre", "En solo. En groupe, les chiffres du jeu reviennent : ils ne montrent que les coups du joueur."),
    case("plaqueQuete", "Repère de quête", "Un signe doré et le compte, comme 3/8, à gauche des monstres demandés par une quête."),
    module("dégâts à venir", "Dégâts à venir", "La part de vie que les effets sur la durée du joueur vont encore retirer, au bout de la barre. Un crâne : ils suffisent à tuer."),
    titre("Effets"),
    curseur("plaqueDebuffs", "Effets du joueur affichés", nil, 0, 10, 1, ""), curseur("plaqueBuffs", "Améliorations de l'ennemi affichées", nil, 0, 8, 1, ""), curseur("plaqueTaille", "Taille des icônes", nil, 16, 44, 1, "px") })
  page("Combat", "procs", "Alertes de proc", "sparkles", "Les ailes autour du personnage quand un sort se libère.", {
    module("procs", "Utiliser ces alertes", "Désactivé : les alertes du jeu restent en place."), opacite("procs"), taille("tailleProcs", "Taille"), deplacer })
  page("Combat", "rappels", "Rappels", "bell-ring", "L'amélioration ou le poison qui manque, à relancer d'un clic.", {
    module("rappels", "Utiliser les rappels", "Hors combat, hors des villes et des auberges, à pied."),
    curseur("rappelRepas", "Manger et boire", "Vie ou mana sous ce seuil, hors combat. À zéro : jamais.", 0, .95, .05, "%", true, function() if B.RappelsMaj then B.RappelsMaj() end end),
    { t = "touche", cle = "soinsTouche", nom = "Touche de soins d'urgence", aide = "Pierre de soins, puis meilleure potion. Aucune touche au départ. Clic droit : la retirer.", suite = function() if B.SoinsMaj then B.SoinsMaj() end end },
    curseur("rappelAvant", "Prévenir avant la fin", "À zéro : seulement quand l'effet a disparu.", 0, 10, 1, " min", true, function() if B.RappelsMaj then B.RappelsMaj() end end),
    deplacer })
  page("Combat", "etats", "États", "heart-pulse", "Souffle, contrôle, usure et rythme des coups.", {
    module("contrôle", "Perte de contrôle", "Étourdissement, peur, silence : l'effet et le temps restant au-dessus du personnage."),
    module("rythme", "Rythme des coups", "Un trait par arme sous l'incantation, visible seulement quand le personnage frappe."),
    module("jauges", "Souffle et fatigue", "Sous l'eau, en eaux profondes ou pendant une feinte."),
    titre("Usure de l'équipement"),
    module("usure", "Alerte d'usure", "Une ligne au-dessus du menu. Au survol, les pièces à réparer."),
    curseur("usureSeuil", "Alerte sous", "Durabilité de la pièce la plus abîmée.", 5, 90, 5, " %", true, function() if B.UsureMaj then B.UsureMaj() end end),
    titre("En groupe et en voyage"),
    module("tirages", "Tirages de butin", "Besoin, cupidité ou passer, avec le temps restant."),
    module("vols", "Liste des destinations de vol", "À côté de la carte du maître de vol, avec prix et recherche."),
    deplacer })
  page("Combat", "compteur", "Compteur", "gauge", "Dégâts, soins, menace et détail de chaque combat.", {
    module("compteur", "Utiliser ce compteur", "Désactivé : le compteur du jeu reste en place."),
    presence("degats", nil, "Automatique : pendant et juste après le combat."), opacite("degats"), taille("tailleCompteur", "Taille"),
    case("degatsCombat", "Visible pendant le combat", "Sinon il apparaît seulement à la fin.", true), curseur("compteurApres", "Durée après le combat", nil, 0, 60, 1, " s", true), curseur("compteurLarge", "Largeur", nil, 220, 460, 10, "px"), curseur("compteurLignes", "Nombre de joueurs", nil, 3, 12, 1, "") })
  page("Combat", "manette", "Manette", "gamepad-2", "Jouer à la manette avec la même interface.", { speciale = "manette",
    module("manette", "Utiliser le mode manette", "Désactivé : l'interface manette du jeu reste telle quelle."),
    choix("manetteMode", "Passage d'un mode à l'autre", "Automatique : selon l'appareil utilisé, hors combat.", { { "demande", "Demander" }, { "auto", "Automatique" }, { "manette", "Manette" }, { "clavier", "Clavier" } }, true, manette),
    curseur("manetteRetour", "Délai avant le retour au clavier", "Durée sans toucher la manette.", 1, 15, 1, " s", true, manette),
    titre("La croix"),
    taille("manetteTaille", "Taille"),
    choix("manetteRepos", "Hors combat", "Elle revient au premier bouton, avec une cible ou en combat.", { { "discrete", "Discrète" }, { "pleine", "Visible" }, { "masquee", "Masquée" } }, true, manette),
    case("manettePetits", "Groupes des gâchettes", "Montre en petit ce que donnent les gâchettes, autour du groupe actif.", true, manette), case("manetteVie", "Vie et ressource sous la croix", nil, true, manette),
    titre("Boutons"),
    choix("manetteSymboles", "Symboles", "Automatique : selon la manette branchée.", { { "auto", "Auto" }, { "Letters", "Xbox" }, { "Shapes", "PlayStation" }, { "Reverse", "Nintendo" } }, true, manette), case("manetteCouleurs", "Symboles colorés", nil, true, manette),
    choix("manetteRoue", "Bouton de la roue", "Automatique : le premier bouton que le jeu n'utilise pas.", { { "auto", "Auto" }, { "PADPADDLE1", "P1" }, { "PADPADDLE2", "P2" }, { "PADPADDLE3", "P3" }, { "PADPADDLE4", "P4" }, { "PADLSTICK", "Stick G" }, { "PADRSTICK", "Stick D" }, { "PADSOCIAL", "Partage" }, { "PADBACK", "Vue" }, { "aucun", "Aucun" } }, true, manette),
    choix("manetteRoueVue", "Roue à la manette", "En deux étapes : une famille, puis une action, avec de larges directions.", { { "etages", "En deux étapes" }, { "dense", "Tout à la fois" } }, true, manette), case("manetteRoueNoms", "Noms autour de la roue", "À la deuxième étape, chaque action porte son nom.", true),
    curseur("manetteVibre", "Vibrations", "Sort disponible, bord d'une fenêtre, choix dans la roue. À zéro : aucune.", 0, 1, .05, "%", true),
    titre("Dans les fenêtres"),
    curseur("manetteVitesse", "Vitesse de répétition", "Quand la croix directionnelle reste enfoncée.", 4, 18, 1, " /s", true), case("manetteLegende", "Rappel des boutons", "En bas de l'écran, selon la fenêtre ouverte.", true), case("manetteBulle", "Infobulles", "Description de l'élément visé.", true) })

  page("Monde", "carte", "Carte", "mappe", "La carte du monde en deux formats, avec les grottes et les donjons.", {
    module("carte", "Utiliser cette carte", "Désactivé : la carte du jeu revient."),
    titre("Contenu"),
    { t = "case", cle = "carteInconnu", depart = true, nom = "Zones inexplorées" }, { t = "case", cle = "carteNoms", depart = true, nom = "Noms des lieux" }, { t = "case", cle = "carteRelief", depart = true, nom = "Vue du ciel" }, { t = "case", cle = "carteGrottes", depart = true, nom = "Grottes" },
    { t = "case", cle = "carteVols", depart = true, nom = "Transports" }, { t = "case", cle = "carteDonjons", depart = true, nom = "Donjons" }, { t = "case", cle = "carteQuetes", depart = true, nom = "Quêtes" }, { t = "case", cle = "carteChemin", depart = true, nom = "Itinéraire du guide" },
    action("Taille de la petite carte", "Le coin en bas à droite de la carte se tire à la souris.", "Taille d'origine", function() B.db.carteTaille = nil B.db.places.carte = nil if B.CarteOrigine then B.CarteOrigine() end end) })
  page("Monde", "quetes", "Quêtes", "scroll-text", "La barre de dialogue et la liste des objectifs.", {
    module("quêtes", "Barre de dialogue", "Désactivé : les fenêtres de quête du jeu reviennent."), taille("tailleQuetes", "Taille de la barre"),
    titre("Liste des objectifs"),
    module("suivi de quêtes", "Utiliser cette liste", "Désactivé : la liste du jeu revient."), presence("suivi"), opacite("suivi"), curseur("suiviCombat", "Opacité pendant le combat", "La souris sur la liste la ramène entière.", 0, 1, .05, "%", true), taille("tailleSuivi", "Taille"),
    curseur("suiviLarge", "Largeur", nil, 220, 440, 10, "px"), curseur("suiviMax", "Quêtes affichées", "Les autres défilent à la molette.", 1, 15, 1, nil, true),
    choix("suiviTri", "Ordre", nil, { { "ordre", "Celui du jeu" }, { "proche", "La plus proche" } }, true), case("suiviMasque", "Objectifs remplis masqués", nil, true), case("suiviDistance", "Distance", nil, true), case("suiviNiveau", "Niveau", nil, true) })
  page("Monde", "guides", "Guides", "navigation", "Montée en niveau, métiers et quêtes, suivis étape par étape.", {
    action("Choisir un guide", "Aussi dans la fenêtre des quêtes et sur le bouton de la minicarte.", "Ouvrir", function() if B.fenetre then B.fenetre:Hide() end B.PageGuides() end),
    module("guides", "Utiliser les guides", "Désactivé : ni page, ni flèche, ni étape à l'écran."),
    titre("Étape à l'écran"), presence("guide"), opacite("guide"), curseur("guideCombat", "Opacité pendant le combat", "La souris dessus la ramène entière.", 0, 1, .05, "%", true), taille("tailleGuide", "Taille"),
    titre("Destination"),
    { t = "case", cle = "trainee", nom = "Feu follet sur la route", direct = true }, { t = "case", cle = "carteChemin", depart = true, nom = "Sur la carte" } })
  page("Monde", "trainee", "Feu follet", "navigation", "Il montre la route jusqu'à la prochaine étape.", { speciale = "follet",
    case("trainee", "Feu follet", "Il suit le guide, puis votre repère, puis la quête visée ou la plus proche.", true), case("traineeQuete", "Suivre aussi les quêtes", "Éteint : seulement le guide et votre repère.", true),
    titre("Couleur"),
    choix("folletCouleur", "Couleur", "Celles du thème changent avec lui.", { { "accent", "Thème, accent" }, { "second", "Thème, second ton" }, { "classe", "De la classe" }, { "but", "Selon la destination" }, { "perso", "Personnalisée" } }, true),
    { t = "couleur", cle = "folletTeinte", nom = "Couleur personnalisée", aide = "La choisir l'applique aussitôt.", origine = B.GLACE, lie = "folletCouleur", direct = true, suite = function(v) if v then B.db.folletCouleur = "perso" elseif B.db.folletCouleur == "perso" then B.db.folletCouleur = nil end end },
    curseur("traineeForce", "Luminosité", nil, .3, 1.8, .05, "%", true), case("folletCoeur", "Cœur blanc", "Éteint : le centre prend la couleur du feu follet.", true),
    titre("Forme"),
    curseur("folletTaille", "Taille", nil, .4, 2.5, .05, "%", true), curseur("folletHaut", "Hauteur", "Au-dessus du sol.", .2, 3, .1, "m", true),
    curseur("folletSillage", "Sillage", "Traîne de lumière derrière lui. À zéro, il n'en laisse pas.", 0, 2, .1, "%", true), curseur("folletSol", "Reflet au sol", nil, 0, 1.8, .1, "%", true),
    titre("Mouvement"),
    curseur("folletVitesse", "Vitesse", "Il accélère en s'éloignant.", .3, 2.5, .1, "%", true), curseur("folletFlotte", "Flottement", "Ampleur du balancement.", 0, 4, .25, "%", true),
    curseur("folletNombre", "Nombre", "À plusieurs, ils se répartissent sur la route.", 1, 4, 1, nil, true), curseur("folletPause", "Pause entre deux passages", nil, 0, 10, .5, "s", true),
    case("folletEclat", "Éclat à l'arrivée", "Il grandit en s'éteignant sur le but.", true),
    titre("Route"),
    curseur("traineeLong", "Distance parcourue", "En mètres. Au-delà, il repart de vous sans attendre le but.", 20, 400, 10, nil, true),
    case("traineeLigne", "Tracer aussi la ligne", "Un trait au sol sur toute la route.", true), curseur("traineeLarge", "Largeur de la ligne", nil, .5, 2, .05, "%", true) })
  page("Monde", "objets", "Objets du décor", "sparkles", "Une aura au sol autour de ce qui se ramasse.", {
    module("objets", "Aura des objets", "L'objet utile le plus proche s'entoure de lumière, plus vive à portée de main."),
    titre("Ce qui s'allume"),
    case("objetsQuete", "Objets de quête", nil, true), case("objetsRecolte", "Plantes et filons", "Seulement avec le métier correspondant.", true), case("objetsCoffres", "Coffres", nil, true),
    titre("Apparence"),
    curseur("objetsTaille", "Taille", nil, .5, 1.8, .05, "%", true), curseur("objetsHaut", "Hauteur", "Descend ou remonte l'aura par rapport à l'objet.", -80, 40, 2, "px") })
  page("Monde", "moments", "Annonces", "megaphone", "Les grands titres et les messages du jeu.", {
    module("moments", "Grands titres"), case("momentLieu", "Nouvelle zone"), case("momentNiveau", "Niveau gagné", nil, true), case("momentQuete", "Quête terminée", nil, true),
    titre("Absence"),
    module("veille", "Écran d'absence", "Personnage, heure et durée quand le jeu signale une absence (AFK)."), case("veilleCamera", "Caméra qui tourne lentement", nil, true),
    titre("Messages d'erreur"),
    choix("erreurs", "« Le sort n'est pas encore prêt »…", "Une ligne : le même message ne s'empile plus.", { { "unique", "Une ligne" }, { "jeu", "Ceux du jeu" }, { "aucun", "Masqués" } }),
    titre("Expérience"),
    case("experience", "Expérience et réputation suivie", "Un trait en bas de l'écran, détaillé au survol.", true) })
  page("Monde", "encyclopedie", "Encyclopédie", "book-open", "Objets, créatures et quêtes du jeu, sans quitter la partie.", {
    action("Ouvrir l'encyclopédie", "Aussi sur le bouton de la minicarte. Alt + clic sur un objet ouvre sa fiche.", "Ouvrir", function() if B.PageEncyclopedie then if B.fenetre then B.fenetre:Hide() end B.PageEncyclopedie() end end),
    module("encyclopédie", "Utiliser l'encyclopédie", "Désactivée : ses données ne sont jamais chargées."),
    case("encycloBulle", "Utilité pour les quêtes dans les infobulles", "« Quête : … » sur un objet encore utile à ce personnage.") })
  page("Monde", "peche", "Pêche", "fish", "Une seule touche, canne en main : lancer, ferrer, poser l'appât.", {
    module("pêche", "Pêche à une touche", "Range la canne : la touche reprend son rôle habituel."),
    { t = "touche", cle = "pecheTouche", nom = "Touche de pêche", aide = "Empruntée seulement canne en main.", suite = function() if B.PecheMaj then B.PecheMaj() end end },
    case("pecheSon", "Bruit de l'eau au premier plan", "Musique et ambiance baissées pendant la pêche, rendues ensuite.", true),
    curseur("pecheForce", "Force du bruit", "Par rapport au volume des effets choisi dans le jeu.", 1, 6, .5, " x", true),
    case("pecheAppat", "Poser l'appât", "Le meilleur des sacs, dès que le précédent s'épuise.", true, function() if B.PecheMaj then B.PecheMaj() end end),
    case("pecheArmes", "Reprendre les armes en combat", "La même touche échange la canne contre l'arme d'avant.", true),
    deplacer })
  page("Monde", "donjons", "Donjons", "castle", "Les entrées de l'heure, les verrous et le journal des passages.", {
    action("Journal des donjons", "Durée, expérience, or et morts de chaque passage. Verrous de tous les personnages.", "Ouvrir", function() if B.PageDonjons then if B.fenetre then B.fenetre:Hide() end B.PageDonjons() end end),
    module("donjons", "Suivre les donjons"),
    case("donjonsAvis", "Compte à l'entrée", "« Instance 3 sur 5 dans l'heure », à chaque nouvelle entrée.", true),
    curseur("donjonsLimite", "Limite par heure", "Le nombre d'instances que le jeu accepte.", 3, 30, 1, nil, true),
    action("Vider le journal", "Les verrous restent. Le compte de l'heure repart à zéro.", "Vider", function() if B.Donjons then B.Donjons.Oublie() end end) })
  page("Monde", "confort", "Petites aides", "life-buoy", "Ce que le jeu ne fait pas de lui-même.", {
    action("Mes personnages", "Niveau, or, repos et sacs de chaque personnage joué.", "Ouvrir", function() if B.PagePersos then if B.fenetre then B.fenetre:Hide() end B.PagePersos() end end),
    module("personnages", "Relever les personnages"),
    module("séance", "Expérience par heure", "En bas de l'écran, au survol du trait d'expérience, avec le temps avant le prochain niveau."),
    module("butin rapide", "Butin rapide", "Avec le ramassage automatique : tout est pris d'un coup."),
    module("sacs pleins", "Sacs presque pleins", "Une ligne, avec l'objet qui rapporte le moins."),
    curseur("sacsSeuil", "Prévenir à", nil, 0, 10, 1, " places", true),
    module("rangs", "Nouveaux rangs sur les barres", "Un rang appris remplace le précédent. Un rang plus bas gardé exprès ne bouge pas."),
    module("barres gardées", "Barres gardées", "Une copie par spécialisation. Si des actions disparaissent, un bouton propose de les remettre."),
    action("Ensembles d'équipement", "Garder une tenue et la remettre d'un clic. Aussi dans la page Personnage.", "Ouvrir", function() if B.PageEnsembles then if B.fenetre then B.fenetre:Hide() end B.PageEnsembles() end end),
    module("contenants", "Coquillages et bourses", "Ouverts tout seuls avec le ramassage automatique, jamais un coffre verrouillé."),
    module("créatures rares", "Créatures rares", "Une annonce quand l'une d'elles est en vue."),
    case("raresSon", "Son des créatures rares", nil, true),
    module("notes sur les joueurs", "Notes sur les joueurs", "Clic droit sur un joueur. La note s'affiche dans son infobulle et reste privée."),
    case("bijouMonture", "Bijou de vitesse à cheval", "La carotte sur un bâton est portée à cheval, puis l'ancien bijou revient.", true, function() if B.BijouMaj then B.BijouMaj() end end),
    module("durée des vols", "Durée des vols", "Apprise au premier trajet, affichée aux suivants."),
    module("munitions", "Munitions basses", "Chasseur : une ligne à 200, puis à 50."),
    module("appels", "Appels dans la barre des tâches", "Invocation, résurrection, groupe : l'icône de Windows clignote si le jeu est caché.") })
  page("Monde", "layer", "Layer", "layers", "Changer de layer avec LayerSwap, présenté par BigiUI.", {
    action("Ouvrir la page Layer", "La demande, l'état et le compte de l'heure. Aussi sur le bouton de la minicarte.", "Ouvrir", function() if B.PageStrates then if B.fenetre then B.fenetre:Hide() end B.PageStrates() end end),
    module("changement de layer", "Habiller LayerSwap", "Désactivé : LayerSwap garde sa propre fenêtre."),
    case("stratesPastille", "Pastille à l'écran", "Clic : changer de layer. Clic droit : le détail.", true, function() if B.StratesMaj then B.StratesMaj() end end),
    deplacer })
  page("Monde", "camera", "Caméra", "camera", "Le recul de la vue.", { case("camera", "Caméra éloignée au maximum", "Deux fois plus loin que le curseur du jeu.", true, function() B.Camera() end) })

  page("Échanges", "discussion", "Discussion", "bulle", "La fenêtre de discussion et les bulles.", {
    case("discussion", "Discussion épurée"), curseur("discussionTaille", "Taille du texte", "Remplace la taille choisie dans le jeu.", 10, 22, 1, "px"), case("discussionBoutons", "Boutons masqués au repos", nil, true), module("liens du chat", "Adresses cliquables", "Un clic ouvre l'adresse prête à copier."), module("copie du chat", "Bouton de copie", "Au survol de la discussion : les derniers messages de l'onglet, prêts à copier."), module("bulles", "Bulles de dialogue habillées") })
  page("Échanges", "messages", "Messages privés", "mail", "Une fenêtre par conversation, avec l'historique.", {
    case("messagerie", "Messages privés en fenêtre"), case("messagesCombat", "Fenêtres ouvertes en combat", "Sinon une pastille attend au bord de l'écran.", true), taille("tailleMessages", "Taille") })

  local fen = { case("fenetres", "Fenêtres BigiUI", "Désactivé : toutes les fenêtres du jeu reviennent."), taille("tailleFenetres", "Taille"), case("marquesObjets", "Marques sur les objets", "Croix : classe. Nombre : niveau. Cadenas : compétence ou réputation. Coche : recette connue. « ! » : quête.", true, function() for _, k in ipairs({ "sacs", "banque", "marchand" }) do if B.fenetres[k] then B.fenetres[k].Rafraichit() end end end), titre("Fenêtre par fenêtre") }
  for _, x in ipairs({ { "personnage", "Personnage" }, { "sacs", "Sacs" }, { "grimoire", "Grimoire" }, { "talents", "Talents" }, { "journal", "Journal de quêtes" }, { "métiers", "Métiers" }, { "groupes", "Donjons et groupes" }, { "social", "Amis et guilde" }, { "collections", "Collections" },
    { "marchand", "Marchand" }, { "butin", "Butin" }, { "maître", "Maître de classe" }, { "banque", "Banque" }, { "courrier", "Courrier" }, { "historique", "Historique des messages" }, { "pause", "Menu Échap" } }) do fen[#fen + 1] = module(x[1], x[2]) end
  fen[#fen + 1] = titre("Autres fenêtres du jeu")
  fen[#fen + 1] = case("habillage", "Habillage", "Police, infobulles et fenêtres du jeu aux couleurs du thème.")
  fen[#fen + 1] = module("infobulles", "Infobulles")
  page("Échanges", "fenetres", "Fenêtres", "backpack", "Sacs, personnage, marchands… Chacune peut revenir à celle du jeu.", fen)
  page("Échanges", "marchands", "Chez le marchand", "backpack", "Ce qui se fait tout seul à l'ouverture.", {
    case("repareAuto", "Tout réparer", "Avec l'or du personnage, si le marchand répare. Le prix payé s'affiche.", true),
    case("venteAuto", "Vendre les objets gris", "Sans demander de confirmation. Les douze derniers restent rachetables.", true) })
  page("Échanges", "menu", "Menu et bouton", "menu", "Les icônes en bas à droite et le bouton qui regroupe les addons.", {
    module("menu et sacs", "Menu et sacs"), presence("menu", nil, "Automatique : seuls les sacs restent affichés au repos."), taille("tailleMenu", "Taille"), module("lanceur", "Bouton BigiUI") })

  page("Système", "touches", "Touches", "keyboard", "Ce qui va sur la barre de sorts, et ce qui va dans la roue.", { speciale = "touches" })
  page("Système", "bigitools", "BigiTools", "navigation", "L'application qui guide les quêtes et l'hôtel des ventes.", { speciale = "bigitools",
    module("itinéraires", "Itinéraire sur la carte", "La route calculée par BigiTools se dessine sur la carte."), module("apparence de BigiTools", "Apparence accordée", "Police et cadres de BigiTools aux couleurs du thème.") })
  page("Système", "profils", "Profils", "users", "Tous les réglages réunis. Chaque personnage choisit le sien.", { speciale = "profils" })
  page("Système", "rapport", "Rapport", "life-buoy", "Les événements depuis la connexion, erreurs en rouge.", { speciale = "rapport" })
  B.catalogue = C
  return C
end

-- Dispositions : des places et des tailles prêtes à l'emploi. Elles remplacent les places choisies à la main.
B.DISPOSITIONS = {
  { cle = "centre", nom = "Centre", texte = "Joueur et cible de chaque côté du personnage.", places = {}, echelles = {} },
  { cle = "classique", nom = "Classique", texte = "Joueur et cible en haut à gauche, comme dans le jeu.", places = { joueur = { -510, 775 }, cible = { -720, 775 }, groupe = { 0, -40 }, raid = { 0, -40 } }, echelles = {} },
  { cle = "large", nom = "Dégagé", texte = "Cadres écartés, à hauteur du personnage. Le centre reste vide.", places = { joueur = { -150, 200 }, cible = { 150, 200 }, incantation = { 0, 0 }, focus = { 110, 200 }, annexes = { 60, 200 } }, echelles = {} },
  { cle = "compact", nom = "Compact", texte = "Tout est plus petit et plus bas.", places = { joueur = { 0, -6 }, cible = { 0, -6 }, incantation = { 0, -6 }, manette = { 0, -12 } }, echelles = { manette = .9, lames = .9, joueur = .9, cible = .9, incantation = .9, groupe = .9, raid = .9, degats = .9, postures = .9, combo = .9 } },
  { cle = "resserre", nom = "Resserré", texte = "Joueur, cible, incantation et groupe réunis près du personnage.", places = { joueur = { 64, 46 }, cible = { -64, 46 }, focus = { 0, 46 }, annexes = { 0, 46 }, familier = { 0, 46 }, incantation = { 0, 208 }, groupe = { 380, -14 }, controle = { 0, 46 }, combo = { 0, -4 } }, echelles = {} },
  { cle = "soigneur", nom = "Soigneur", texte = "Le groupe se rapproche du centre et s'agrandit. Le raid reste à gauche.", places = { groupe = { 330, 18 } }, echelles = { groupe = 1.15 } },
}
-- Places des versions précédentes. Un profil dont tous les éléments de la disposition sont restés sur l'une d'elles reçoit les places actuelles ; ce que le joueur a déplacé n'est jamais touché.
local AVANT = {
  classique = { { joueur = { -352, 712 }, cible = { -604, 712 }, groupe = { 0, -40 } }, { joueur = { -352, 712 }, cible = { -604, 712 }, groupe = { 0, -40 }, raid = { 0, -40 } } },
  large = {
    { joueur = { -132, 172 }, cible = { 132, 172 }, incantation = { 0, -24 } }, { joueur = { -48, 172 }, cible = { 48, 172 }, incantation = { 0, -24 } },
    { joueur = { -36, 172 }, cible = { 36, 172 }, incantation = { 0, -24 } }, { joueur = { -36, 172 }, cible = { 36, 172 }, incantation = { 0, -24 }, focus = { 0, 172 }, annexes = { 0, 172 } },
    { joueur = { -36, 172 }, cible = { 36, 172 }, incantation = { 0, -24 }, focus = { 0, 172 }, annexes = { 190, 172 } } },
  compact = { { joueur = { 0, -40 }, cible = { 0, -40 }, incantation = { 0, -40 } }, { joueur = { 0, -12 }, cible = { 0, -12 }, incantation = { 0, -12 } }, { joueur = { 0, -12 }, cible = { 0, -12 }, incantation = { 0, -12 }, manette = { 0, -12 } }, { joueur = { 0, -6 }, cible = { 0, -6 }, incantation = { 0, -6 }, manette = { 0, -12 } } },
  resserre = {
    { joueur = { 100, 0 }, cible = { -100, 0 }, incantation = { 0, 100 }, groupe = { 380, -130 } }, { joueur = { 100, 0 }, cible = { -100, 0 }, incantation = { 0, 138 }, groupe = { 380, -130 } },
    { joueur = { 100, 0 }, cible = { -100, 0 }, incantation = { 0, 150 }, groupe = { 380, -130 } }, { joueur = { 100, 0 }, cible = { -100, 0 }, incantation = { 0, 160 }, groupe = { 380, -108 } },
    { joueur = { 94, 46 }, cible = { -94, 46 }, focus = { 0, 46 }, annexes = { 0, 46 }, familier = { 0, 46 }, incantation = { 0, 252 }, groupe = { 380, -14 } },
    { joueur = { 94, 46 }, cible = { -94, 46 }, focus = { 0, 46 }, annexes = { 0, 46 }, familier = { 0, 46 }, incantation = { 0, 252 }, groupe = { 380, -14 }, controle = { 0, 46 } },
    { joueur = { 64, 46 }, cible = { -64, 46 }, focus = { 0, 46 }, annexes = { 0, 46 }, familier = { 0, 46 }, incantation = { 0, 208 }, groupe = { 380, -14 }, controle = { 0, 46 } } },
  soigneur = { { groupe = { 336, -196 } }, { groupe = { 330, -96 } } },
}
local function memes(a, b)
  for k, v in pairs(b) do local u = a[k] if type(u) ~= "table" or u[1] ~= v[1] or u[2] ~= v[2] then return false end end
  return true
end
-- Vrai si cette place vient d'une version, passée ou actuelle, de la disposition.
function B.PlaceDeDisposition(cle, n, v)
  for _, d in ipairs(B.DISPOSITIONS) do if d.cle == cle then
    for _, l in ipairs({ d.places, unpack(AVANT[cle] or {}) }) do if l[n] and l[n][1] == v[1] and l[n][2] == v[2] then return true end end
  end end
  return false
end
function B.MetAJourDisposition(p)
  if type(p.places) ~= "table" then return end
  local d for _, x in ipairs(B.DISPOSITIONS) do if x.cle == p.disposition then d = x end end
  -- De la plus récente à la plus ancienne : la plus complète est reconnue en premier.
  local anciennes = d and AVANT[d.cle] or {}
  for i = #anciennes, 1, -1 do local l = anciennes[i] if memes(p.places, l) then
    for k, v in pairs(d.places) do if l[k] or p.places[k] == nil then p.places[k] = { v[1], v[2] } end end
    p.echelles = type(p.echelles) == "table" and p.echelles or {}
    for k, v in pairs(d.echelles) do if p.echelles[k] == nil or p.echelles[k] == .85 then p.echelles[k] = v end end -- .85 : taille de cette disposition avant la 0.29
    return true
  end end
end
local function copie(t, seules) local c = {} for k, v in pairs(t or {}) do if not seules or k:find("^fen_") then c[k] = { v[1], v[2] } end end return c end
-- Des places différentes de celles de la disposition active ont été choisies à la main : elles restent dans le profil, tailles comprises.
local function garde(p, force)
  local d for _, x in ipairs(B.DISPOSITIONS) do if x.cle == (p.disposition or "centre") then d = x.places end end
  local a, somme = p.places or {}, 0
  local function ecart(u, v) u, v = u or { 0, 0 }, v or { 0, 0 } return math.abs(u[1] - v[1]) + math.abs(u[2] - v[2]) end
  -- Les fenêtres déplacées ne font pas partie d'une disposition.
  for k, v in pairs(a) do if not k:find("^fen_") then somme = somme + ecart(v, d and d[k]) end end
  for k, v in pairs(d or {}) do if not a[k] then somme = somme + ecart(v) end end
  -- Un placement déjà gardé ne se remplace que par le bouton « Enregistrer ces places ».
  local g = {} for k, v in pairs(copie(a)) do if not k:find("^fen_") then g[k] = v end end
  if force and not next(g) and not next(p.echelles or {}) then return false end -- places d'origine : rien à garder
  if not force and (somme == 0 or B.AMain()) then return end
  p.placesMain, p.echellesMain = g, {}
  for k, v in pairs(p.echelles or {}) do p.echellesMain[k] = v end
  return true
end
function B.GardePlaces() return garde(B.profil, true) end
function B.AMain() local p = B.profil return next(p.placesMain or {}) ~= nil or next(p.echellesMain or {}) ~= nil end
-- Une disposition s'annule comme un réglage. Les fenêtres déplacées entre-temps restent où elles sont.
local function photo(nom)
  local p, a = B.profil, {}
  for _, k in ipairs({ "places", "echelles", "placesMain", "echellesMain" }) do local t = {} for n, v in pairs(p[k] or {}) do t[n] = type(v) == "table" and { v[1], v[2] } or v end a[k] = t end
  local d, avant = p.disposition, B.dispoAvant
  B.Retient(nom, function()
    if InCombatLockdown() then return false end
    local fen = copie(p.places, true)
    for k in pairs(a.places) do if k:find("^fen_") then a.places[k] = nil end end
    for k, v in pairs(fen) do a.places[k] = v end
    p.places, p.echelles, p.placesMain, p.echellesMain, p.disposition, B.dispoAvant = a.places, a.echelles, a.placesMain, a.echellesMain, d, avant
    B.Echelles()
  end)
end
local function pareil(a, b) for k, v in pairs(a) do if not k:find("^fen_") then local w = b[k] if type(v) == "table" then if not w or v[1] ~= w[1] or v[2] ~= w[2] then return false end elseif v ~= w then return false end end end return true end
function B.PlacesMain()
  local p = B.profil
  if InCombatLockdown() or not B.AMain() then return end
  photo("places")
  B.dispoAvant = { places = p.places or {}, echelles = p.echelles or {}, disposition = p.disposition }
  local fen = copie(p.places, true)
  p.places, p.echelles, p.disposition = copie(p.placesMain), {}, nil
  for k in pairs(p.places) do if k:find("^fen_") then p.places[k] = nil end end
  for k, v in pairs(fen) do p.places[k] = v end
  for k, v in pairs(p.echellesMain or {}) do p.echelles[k] = v end
  B.Echelles()
end
-- La disposition remplacée est gardée, places choisies à la main comprises : un clic la rend.
function B.RetourDisposition()
  local a, p = B.dispoAvant, B.profil
  if not a or InCombatLockdown() then return end
  photo("disposition")
  B.dispoAvant = { places = p.places, echelles = p.echelles, disposition = p.disposition }
  local fen = copie(p.places, true)
  p.places, p.echelles, p.disposition = {}, a.echelles, a.disposition
  for k, v in pairs(a.places) do if not k:find("^fen_") then p.places[k] = v end end
  for k, v in pairs(fen) do p.places[k] = v end
  B.Echelles()
end
function B.PoseDisposition(d)
  if InCombatLockdown() then return end
  local p, e = B.profil, {}
  -- Déjà en place : un double clic ne doit pas effacer la disposition précédente.
  local x, y = p.places or {}, p.echelles or {}
  if p.disposition == d.cle and pareil(x, d.places) and pareil(d.places, x) and pareil(y, d.echelles) and pareil(d.echelles, y) then return end
  photo("disposition")
  garde(p)
  B.dispoAvant = { places = p.places or {}, echelles = p.echelles or {}, disposition = p.disposition }
  p.places = copie(p.places, true)
  for k, v in pairs(d.places) do p.places[k] = { v[1], v[2] } end
  for k, v in pairs(d.echelles) do e[k] = v end
  p.echelles = e
  p.disposition = d.cle
  B.Echelles()
end

-- Profils --------------------------------------------------------------------
-- Texte de partage lisible : « BigiUI1;theme=encre;places.lames=12,40 ». Rien n'est exécuté à la lecture : chaque valeur est contrôlée.
local function valeur(v) if type(v) == "table" then local l = {} for i, x in ipairs(v) do l[i] = ("%.4g"):format(x) end return table.concat(l, ",") end return tostring(v) end
-- Ces réglages dépensent de l'or ou vendent des objets : seul le joueur les active.
B.PERSONNELS = { repareAuto = true, venteAuto = true }
function B.ExporteProfil()
  local l = { "version=" .. BIGILUA_DB.version }
  for k, v in pairs(B.profil) do
    if k == "placesMain" or k == "echellesMain" or B.PERSONNELS[k] then -- propres au joueur, jamais partagés
    elseif B.TABLES[k] then for n, x in pairs(v) do l[#l + 1] = k .. "." .. n .. "=" .. valeur(x) end
    elseif k ~= "carteTaille" and k ~= "roue" and k ~= "manetteMode" then l[#l + 1] = k .. "=" .. valeur(v) end
  end
  table.sort(l)
  return "BigiUI1;" .. table.concat(l, ";")
end
local function lit(s, modele)
  if s == "true" then return true elseif s == "false" then return false end
  if s:find("^%-?[%d%.]+,") then local l = {} for n in s:gmatch("[^,]+") do l[#l + 1] = tonumber(n) end return (#l == 2 or #l == 3) and l or nil end
  return tonumber(s) or #s < 60 and not s:find("|") and s or nil
end
-- Un profil vient souvent de quelqu'un d'autre : chaque clé doit être connue, chaque nombre borné, chaque choix dans sa liste.
-- La touche de la roue reste celle du profil en cours : importée, elle prendrait la place d'une touche déjà utilisée.
local function nombre(v, mini, maxi) if type(v) == "number" and v == v and v > -1e6 and v < 1e6 then return math.max(mini, math.min(maxi, v)) end end
local function teinte(v)
  if type(v) ~= "table" or #v ~= 3 then return end
  local r, g, b = nombre(v[1], 0, 1), nombre(v[2], 0, 1), nombre(v[3], 0, 1)
  return r and g and b and { r, g, b } or nil
end
local function parmi(v, l) for _, x in ipairs(l) do if (x.cle or x[1]) == v then return v end end end
local bornes
local function connus()
  if bornes then return bornes end
  bornes = {}
  for _, p in ipairs(B.Catalogue()) do for _, o in ipairs(p) do if o.cle then bornes[(o.table and o.table .. "." or "") .. o.cle] = o end end end
  return bornes
end
local function controle(k, v)
  local t, cle = k:match("^(%a+)%.(.+)$")
  if t == "places" then
    if type(v) ~= "table" or #v ~= 2 or not cle:find("^[%w_]+$") then return end
    local x, y = nombre(v[1], -4000, 4000), nombre(v[2], -4000, 4000)
    return x and y and { x, y } or nil
  end
  if t == "echelles" then return cle:find("^[%w_]+$") and nombre(v, .5, 2) or nil end
  if t == "sacsPlies" then return cle:find("^f%d$") and v == true or nil end
  if k == "queteTexte" then return v == true or nil end
  if k == "theme" then return parmi(v, B.THEMES) end
  if k == "disposition" then return parmi(v, B.DISPOSITIONS) end
  if k == "sacsVue" then return parmi(v, { { "liste" }, { "fixe" } }) end
  if k == "talentsVue" then return parmi(v, { { "trois" } }) end
  if k == "carteFormat" then return parmi(v, { { "petite" }, { "grande" } }) end
  if k == "compteurMode" then return type(v) == "string" and v:find("^%a+$") and v or nil end
  if k == "carteZoomPetit" or k == "carteZoomGrand" then return nombre(v, 1, 200) end
  local o = connus()[k]
  if not o then return end
  if o.t == "case" then if type(v) == "boolean" then return v end
  elseif o.t == "curseur" then return nombre(v, o.mini, o.maxi)
  elseif o.t == "choix" then return parmi(v, o.valeurs)
  elseif o.t == "couleur" then return teinte(v) end
end
function B.ImporteProfil(texte)
  texte = strtrim(texte or "")
  if texte:sub(1, 8) ~= "BigiUI1;" or #texte > 20000 then return nil, "Ce texte n'est pas un profil BigiUI." end
  local p, n, version = {}, 0, 12 -- la 1.0.15 et les précédentes n'écrivaient pas leur version
  for m in texte:sub(9):gmatch("[^;]+") do
    local k, s = m:match("^(.-)=(.*)$")
    if k == "version" then version = tonumber(s) or version end
    local v if k and not B.PERSONNELS[k] then v = controle(k, lit(s)) end
    if v ~= nil then
      local t, cle = k:match("^(%a+)%.(.+)$")
      if t then p[t] = p[t] or {} p[t][cle] = v else p[k] = v end
      n = n + 1
    end
  end
  -- Un profil partagé depuis une version passée reçoit lui aussi les places actuelles.
  B.MetAJourDisposition(p)
  if version < 13 then B.Convertit13(p) end
  if version < 14 then B.Convertit14(p) end
  p.roue, p.manetteMode = B.db.roue, B.db.manetteMode ~= B.DEFAUTS.manetteMode and B.db.manetteMode or nil
  p.soinsTouche, p.pecheTouche = B.db.soinsTouche, B.db.pecheTouche -- comme la roue : les touches du joueur restent
  for k in pairs(B.PERSONNELS) do p[k] = B.db[k] or nil end
  return p, n
end
local function copie(t) if type(t) ~= "table" then return t end local c = {} for k, v in pairs(t) do c[k] = copie(v) end return c end
B.CopieProfil = copie
function B.NomLibre(base) local n, i = base, 2 while BIGILUA_DB.profils[n] do n = base .. " " .. i i = i + 1 end return n end
function B.AjouteProfil(nom, p) nom = B.NomLibre(nom) BIGILUA_DB.profils[nom] = p BIGILUA_DB.attribue[B.CleProfil()] = nom return nom end
function B.ChoisitProfil(nom) BIGILUA_DB.attribue[B.CleProfil()] = nom end
function B.ProfilChoisi() local n = BIGILUA_DB.attribue[B.CleProfil()] return n and BIGILUA_DB.profils[n] and n or "Général" end
function B.SupprimeProfil(nom)
  if nom == "Général" or nom == B.ProfilChoisi() then return end
  BIGILUA_DB.profils[nom] = nil
  for k, v in pairs(BIGILUA_DB.attribue) do if v == nom then BIGILUA_DB.attribue[k] = nil end end
end
