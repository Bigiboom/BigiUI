local _, B = ...
-- Thèmes. Un thème règle quatre choses : la police, la forme des éléments, les couleurs et la force des lumières.
-- Il est posé avant la construction de l'interface : en changer demande un rechargement.
-- neutre : teinte des textes et des gris clairs. nuit : teinte des fonds sombres. bord : couleur des filets.
B.THEMES = {
  { cle = "givre", nom = "Givre", texte = "Lames inclinées et lumière froide. Le style d'origine.", police = "Jost", forme = "lame",
    accent = { .557, .863, .91 }, second = { .914, .741, .467 }, fond = { .05, .072, .095 }, lueur = 1 },
  { cle = "encre", nom = "Encre", texte = "Noir mat, angles droits, aucun effet de lumière. Le plus sobre.", police = "BarlowCondensed", forme = "droit", corps = 1.08,
    accent = { .945, .905, .82 }, second = { .9, .42, .3 }, fond = { .042, .044, .048 }, neutre = { 1, .982, .94 }, nuit = { 1, 1, 1.02 }, lueur = .28, decors = "uni" },
  { cle = "braise", nom = "Braise", texte = "Coins biseautés, cuir sombre et orange de forge.", police = "AlegreyaSans", forme = "biseau", corps = 1.06,
    accent = { .961, .592, .322 }, second = { .97, .83, .5 }, fond = { .105, .064, .05 }, neutre = { 1, .945, .87 }, nuit = { 1.5, .9, .7 }, lueur = 1 },
  { cle = "brume", nom = "Brume", texte = "Formes rondes et gris bleuté. Le plus doux.", police = "Figtree", forme = "gelule", corps = .96,
    accent = { .68, .755, 1 }, second = { 1, .8, .56 }, fond = { .092, .098, .135 }, neutre = { .985, .985, 1 }, nuit = { 1.05, 1.02, 1.3 }, lueur = .6 },
  { cle = "legende", nom = "Légende", texte = "Filets d'or et lettres à empattements. L'esprit des vieux grimoires.", police = "Alegreya", forme = "droit", corps = 1.05,
    accent = { .957, .776, .4 }, second = { .98, .9, .7 }, fond = { .078, .058, .044 }, neutre = { 1, .945, .82 }, nuit = { 1.35, .95, .72 }, bord = { .84, .64, .3, 3.2 }, lueur = .75 },
}
B.POLICES = { { "Jost", "Jost" }, { "BarlowCondensed", "Barlow Condensed" }, { "AlegreyaSans", "Alegreya Sans" }, { "Figtree", "Figtree" }, { "Alegreya", "Alegreya" } }
function B.TrouveTheme(cle) for _, t in ipairs(B.THEMES) do if t.cle == cle then return t end end return B.THEMES[1] end

local LAMES = { lame = { "lame", "lamei" }, gelule = { "gelule", "gelule" }, biseau = { "biseau", "biseaui" } }
local COINS = { lame = "", biseau = "", gelule = "r", droit = "d" }
B.FORMES = { { "theme", "Celle du thème" }, { "lame", "Inclinée" }, { "droit", "Droite" }, { "gelule", "Arrondie" }, { "biseau", "Biseautée" } }
B.PENTE = math.tan(math.rad(12))
B.CORPS, B.LUEUR = 1, 1
local forme, neutre, nuit, bord = "lame", nil, nil, nil

-- Image d'une lamelle selon sa proportion, et des pièces de panneau (coin, bord, masque, page).
function B.ImageLame(miroir, n) local l = LAMES[forme] return l and B.IMG .. l[miroir and 2 or 1] .. n or B.BLANC end
function B.ImagePiece(nom) return B.IMG .. COINS[forme] .. nom end
function B.CouleurBord(r, g, b, a) if bord and r == g and g == b then return bord[1], bord[2], bord[3], math.min(1, (a or 1) * bord[4]) end return r, g, b, a end

-- Les écrans sont écrits avec la palette de Givre. Pour un autre thème, l'accent et les gris froids sont convertis au moment du dessin.
-- Les couleurs qui portent un sens (classe, rareté, danger) ne sont jamais touchées.
local function proche(r, g, b, c) return math.abs(r - c[1]) < .012 and math.abs(g - c[2]) < .012 and math.abs(b - c[3]) < .012 end
local ORIGINE = { .557, .863, .91 }
function B.Ton(r, g, b, blanc)
  local a = B.GLACE
  if proche(r, g, b, ORIGINE) or proche(r, g, b, a) then return a[1], a[2], a[3] end
  if not neutre or b <= 0 or b - r > .34 or r > g + .01 or g > b + .01 or not blanc and r == b then return r, g, b end
  local l = (r + g + b) / 3
  local n = l < .22 and nuit or neutre
  return math.min(1, l * n[1]), math.min(1, l * n[2]), math.min(1, l * n[3])
end
local change = false
local function suit(o, methode, blanc, force)
  local pose = o[methode]
  o[methode] = function(s, r, g, b, a)
    if type(r) == "number" and B.Connu(r) and B.Connu(g) and B.Connu(b) then
      r, g, b = B.Ton(r, g, b, blanc)
      if force then r, g, b = r * B.LUEUR, g * B.LUEUR, b * B.LUEUR end
    end
    if a == nil then pose(s, r, g, b) else pose(s, r, g, b, a) end
  end
  return o
end
-- Sans thème modifié, aucune méthode n'est remplacée : le chemin d'origine reste le plus court.
function B.SuitImage(t, lumiere) if change then suit(t, "SetVertexColor", false, lumiere) end return t end
function B.SuitTexte(t) if change then suit(t, "SetTextColor", true) t:SetTextColor(1, 1, 1) end return t end

local function copie(vers, de) vers[1], vers[2], vers[3] = de[1], de[2], de[3] end
function B.PoseTheme()
  local t, d = B.TrouveTheme(B.db.theme), B.db
  B.theme = t
  copie(B.GLACE, t.accent) copie(B.OR, t.second) copie(B.FOND, t.fond)
  if d.accent == "classe" then
    local c = RAID_CLASS_COLORS[select(2, UnitClass("player")) or ""]
    if c then copie(B.GLACE, { .25 + c.r * .75, .25 + c.g * .75, .25 + c.b * .75 }) end
  elseif d.accent == "perso" and d.accentCouleur then copie(B.GLACE, d.accentCouleur) end
  forme = d.forme ~= "theme" and COINS[d.forme] and d.forme or t.forme
  B.forme = forme
  B.PENTE = forme == "lame" and math.tan(math.rad(12)) or 0
  local p = t.police
  for _, x in ipairs(B.POLICES) do if x[1] == d.police then p = x[1] end end
  B.POLICE = [[Interface\AddOns\BIGILUA\Fonts\]] .. p .. "-Medium.ttf"
  B.CORPS = (p == t.police and t.corps or 1) * (d.tailleTextes or 1)
  B.CONTOUR = d.contraste == "fort" and "OUTLINE" or ""
  -- Par-dessus le décor du jeu, les lettres sont cernées par défaut. Dans une fenêtre, le fond suffit.
  B.CONTOURJEU = d.contraste ~= "doux" and "OUTLINE" or ""
  B.LUEUR = t.lueur * (d.lueurs or 1)
  neutre, nuit, bord = t.neutre, t.nuit, t.bord
  change = t.cle ~= "givre" or d.accent ~= "theme" or B.LUEUR ~= 1
  UNIT_NAME_FONT, DAMAGE_TEXT_FONT, STANDARD_TEXT_FONT, NAMEPLATE_FONT = B.POLICE, B.POLICE, B.POLICE, B.POLICE
end
