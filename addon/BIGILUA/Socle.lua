local _, B = ...
B.POLICE = [[Interface\AddOns\BIGILUA\Fonts\Jost-Medium.ttf]]
B.BLANC = [[Interface\Buttons\WHITE8X8]]
B.IMG = [[Interface\AddOns\BIGILUA\Images\]]
B.GLACE, B.VIE, B.ROUGE = { .557, .863, .91 }, { .91, .96, .93 }, { 1, .45, .4 }

-- Journal relu hors du jeu après un /reload : BIGILUA_DB.journal
local vus = {}
function B.Note(cle, texte)
  if vus[cle] then return end
  vus[cle] = true
  B.attente = B.attente or {}
  local j = B.db and B.db.journal or B.attente
  j[#j + 1] = date("%H:%M:%S") .. " " .. cle .. " : " .. tostring(texte)
end
-- Une erreur dans un module est notée une fois et n'arrête pas les autres.
function B.Garde(nom, f)
  return function(...)
    local ok, err = pcall(f, ...)
    if not ok then
      if not vus["ERREUR " .. nom] then print("|cff8edce8BigiUI|r erreur dans " .. nom .. " : " .. tostring(err)) end
      B.Note("ERREUR " .. nom, err)
    end
  end
end

-- Racine à l'échelle de la maquette : 1 unité = 1 pixel d'un écran de 1080 lignes.
-- « place » : l'élément se déplace à la souris (Réglages), son décalage est gardé dans BIGILUA_DB.places.
-- Éléments dessinés directement par-dessus le jeu, sans fenêtre derrière.
local surDecor = setmetatable({}, { __mode = "k" })
local JEU = {} for n in ("Annexes Avis Postures FamilierBarre Combo Totems Cadres CadreCible Incantation GroupeRacine RaidRacine Focus Familier Vue Manette Moments Procs RacineRoue Menu Lanceur Experience Jauges Controle Rythme Usure"):gmatch("%a+") do JEU["BIGILUA" .. n] = true end
function B.SurDecor(p) surDecor[p] = true end
local function auDessus(p) while p and p ~= UIParent do if surDecor[p] then return true end p = p:GetParent() end return false end
-- Échelle générale : elle multiplie toutes les autres. La fenêtre des réglages, la grande carte et les fonds plein écran n'en dépendent pas.
function B.Generale() return B.db.tailleInterface or 1 end
-- Poison, appât, arme de chaman ou huile posée sur une arme : présent, secondes restantes. Rien si le jeu le cache.
function B.Enduit(main)
  if C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo then
    local ok, x = pcall(C_PaperDollInfo.GetTemporaryEnchantmentInfo, main)
    if not ok or issecretvalue(x) then return nil end
    if not x then return false, 0 end
    if issecretvalue(x.remainingTimeMs) or issecretvalue(x.hasExpirationTime) then return nil end
    if x.hasExpirationTime == false then return true, math.huge end
    return true, (x.remainingTimeMs or 0) / 1000
  end
  if not GetWeaponEnchantInfo then return nil end
  local v, reste, _, _, v2, reste2 = GetWeaponEnchantInfo()
  if main == 17 then v, reste = v2, reste2 end
  if issecretvalue(v) or issecretvalue(reste) then return nil end
  return v and true or false, v and (reste or 0) / 1000 or 0
end
-- Le menu partage le bas de l'écran avec les sorts : agrandi, il passerait dessus. Il rétrécit seulement.
function B.Facteur(reglage, place) return (reglage and B.db[reglage] or 1) * (place and B.db.echelles[place] or 1) * (place == "procs" and 1 or place == "menu" and math.min(1, B.Generale()) or B.Generale()) end
-- Éléments comptés depuis le bord de l'écran où ils sont posés ; les autres le sont depuis le bas, au milieu.
B.BORDS = {} for n in ("guide menu groupe raid quetes suivi jauges moments avis controle usure messages carte rappels barres strates"):gmatch("%a+") do B.BORDS[n] = true end
-- Décalage d'un élément, en pixels d'un écran de 1080 lignes. Avec une échelle générale, ce qui sortirait de l'écran y est ramené.
-- Les alertes de proc entourent le personnage : réduites ou agrandies, elles restent centrées sur lui, et l'échelle générale ne les touche pas.
-- La fenêtre des messages est posée au-dessus de la discussion : réduite, elle ne descend pas dessus.
-- Le suivi et la petite carte sont sous la minicarte, qui garde sa taille : réduits ou agrandis, ils restent juste dessous.
local CENTRES = { procs = 570, messages = 330, carte = -350 }
local SUIVI = { -338, -304 } -- place dans son dessin, et à l'écran
function B.Decalage(place, k)
  local d, g = B.db.places[place], B.Generale()
  local x, y = d and d[1] or 0, d and d[2] or 0
  local centre = CENTRES[place]
  local ecart = centre and centre * (1 - k) or place == "suivi" and SUIVI[2] - SUIVI[1] * k or 0
  y = y + ecart
  if g == 1 then return x, y end
  for _, p in ipairs(B.poignees) do if p.place == place and not p.sur then
    local W, H, a = UIParent:GetWidth() * 1080 / math.max(1, UIParent:GetHeight()), 1080, p.point
    local ancre, l, h = B.BORDS[place] and a or "BOTTOM", p.l * k, p.h * k
    local px = (ancre:find("LEFT") and 0 or ancre:find("RIGHT") and W or W / 2) + p.x * k + x - (a:find("LEFT") and 0 or a:find("RIGHT") and l or l / 2)
    local py = (ancre:find("TOP") and H or ancre:find("BOTTOM") and 0 or H / 2) + p.y * k + y - (a:find("TOP") and h or a:find("BOTTOM") and 0 or h / 2)
    if l < W then x = x + math.max(0, -px) - math.max(0, px + l - W) end
    if h < H then y = y + math.max(0, -py) - math.max(0, py + h - H) end
    break
  end end
  return x, y, ecart
end
-- Fin d'un déplacement : la place gardée est celle qui se voit, pas celle que la souris visait hors de l'écran.
function B.GardePlace(p)
  if B.Generale() == 1 or not B.db.places[p.place] then return end
  local x, y, sous = B.Decalage(p.place, p.racine:GetScale() * 1080 / math.max(1, UIParent:GetHeight()))
  B.db.places[p.place] = { math.floor(x + .5), math.floor(y - sous + .5) }
end
-- « lie » : dessin dont les zones de clic, protégées, sont dans une autre racine. Les deux changent de taille ensemble, donc hors combat.
function B.Racine(nom, reglage, place, lie)
  local r = CreateFrame("Frame", nom, UIParent)
  if JEU[nom] then surDecor[r] = true end
  r:SetAllPoints(UIParent)
  local function echelle()
    if InCombatLockdown() and (lie or r:IsProtected()) then return end
    local k = (reglage or place or nom == "BIGILUAExperience") and B.Facteur(reglage, place) or 1
    local s = UIParent:GetHeight() / 1080 * k
    r:SetScale(s)
    r:ClearAllPoints()
    local x, y = 0, 0
    if place then x, y = B.Decalage(place, k) end
    r:SetPoint("BOTTOM", UIParent, "BOTTOM", x / k, y / k) -- le jeu compte ce décalage à l'échelle de l'élément
    r:SetSize(UIParent:GetWidth() / s, UIParent:GetHeight() / s)
  end
  echelle()
  B.echelles = B.echelles or {}
  B.echelles[#B.echelles + 1] = echelle
  return r
end
-- Zone à saisir en mode déplacement : coin d'accroche, décalage et taille dans le repère de la racine.
B.poignees = {}
function B.Poignee(place, titre, racine, point, x, y, l, h) B.poignees[#B.poignees + 1] = { place = place, titre = titre, racine = racine, point = point, x = x, y = y, l = l, h = h } end
-- Le client français écrit une espace insécable avant les deux-points : sans ce passage, un découpage la coupe en deux et laisse un caractère illisible.
function B.Espaces(t) return (t:gsub("\194\160", " "):gsub("\226\128\175", " ")) end
function B.Connu(v) return not issecretvalue(v) and v ~= nil end
function B.Aplat(p, r, g, b, a, couche, sous)
  local t = p:CreateTexture(nil, couche or "BACKGROUND", nil, sous)
  t:SetAllPoints()
  r, g, b = B.Ton(r, g, b)
  t:SetColorTexture(r, g, b, a)
  return t
end
-- Textes écrits par d'autres joueurs : les polices fournies n'ont ni chinois ni coréen, et pas toujours le cyrillique.
-- Une famille de polices garde celle de l'interface pour nos lettres et prend celles du jeu pour les autres écritures.
local ECRITURES = { korean = "Fonts\\2002.TTF", simplifiedchinese = "Fonts\\ARKai_T.ttf", traditionalchinese = "Fonts\\blei00d.TTF", russian = "Fonts\\FRIZQT___CYR.TTF" }
for a in pairs(ECRITURES) do
  local ok, f = pcall(function() return (ChatFontNormal:GetFontObjectForAlphabet(a):GetFont()) end)
  if ok and type(f) == "string" and f ~= "" then ECRITURES[a] = f end
end
local familles, rang = {}, 0
function B.Lettres(o, taille, style)
  style = style or ""
  o:SetFont(B.POLICE, taille, style)
  if not CreateFontFamily then return o end
  local cle = B.POLICE .. "|" .. taille .. "|" .. style
  local f = familles[cle]
  if f == nil then
    local m = { { alphabet = "roman", file = B.POLICE, height = taille, flags = style } }
    for a, police in pairs(ECRITURES) do m[#m + 1] = { alphabet = a, file = a == "russian" and B.POLICE:find("Alegreya") and B.POLICE or police, height = taille, flags = style } end
    rang = rang + 1
    local ok, r = pcall(CreateFontFamily, "BigiUILettres" .. rang, m)
    f = ok and r or false
    if f then f:SetTextColor(1, 1, 1) end
    familles[cle] = f
  end
  if f then
    local r, g, b, a = o:GetTextColor()
    local j = o.GetJustifyH and o:GetJustifyH()
    o:SetFontObject(f)
    if B.Connu(r) and r then o:SetTextColor(r, g, b, a) end
    if B.Connu(j) and j then o:SetJustifyH(j) end
  end
  return o
end
-- Graisses : Light pour les grands titres, SemiBold pour les chiffres, Medium sinon.
function B.Texte(parent, taille, align, graisse)
  local t = parent:CreateFontString(nil, "OVERLAY")
  t:SetFont(graisse and B.POLICE:gsub("Medium", graisse) or B.POLICE, taille * B.CORPS, auDessus(parent) and B.CONTOURJEU or B.CONTOUR)
  t:SetShadowColor(0, 0, 0, 1)
  t:SetShadowOffset(1, -1)
  if align then t:SetJustifyH(align) end
  return B.SuitTexte(t)
end
function B.Barre(parent, c)
  local b = CreateFrame("StatusBar", nil, parent)
  b:SetStatusBarTexture(B.BLANC)
  b:SetStatusBarColor(B.Ton(c[1], c[2], c[3]))
  b:SetMinMaxValues(0, 1)
  b:SetValue(1)
  return b
end
function B.Image(parent, nom, taille, couche)
  local t = parent:CreateTexture(nil, couche or "ARTWORK")
  t:SetTexture(B.IMG .. nom)
  if taille then t:SetSize(taille, taille) end
  return B.SuitImage(t)
end
-- Découpe. Le jeu n'applique bien un masque que dans le cadre où il est créé : posé sur l'image d'un autre cadre, il est
-- oublié, ou efface l'image. Dans ce cas un jumeau est créé à côté de l'image ; il suit la place, la taille et le dessin du premier.
function B.ImageMasque(m, ...)
  m.dessin = { ... }
  m:SetTexture(...)
  for _, j in pairs(m.jumeaux or {}) do B.ImageMasque(j, ...) end
end
function B.Decoupe(t, m)
  local p = t:GetParent()
  if m:GetParent() ~= p then
    m.jumeaux = m.jumeaux or {}
    local j = m.jumeaux[p]
    if not j then
      j = p:CreateMaskTexture() j:SetAllPoints(m)
      if m.dessin then B.ImageMasque(j, unpack(m.dessin)) end
      m.jumeaux[p] = j
    end
    m = j
  end
  t:AddMaskTexture(m)
end
-- Icône ronde : le masque suit la taille de l'icône.
function B.Rond(t)
  local m = t:GetParent():CreateMaskTexture()
  B.ImageMasque(m, B.IMG .. "rond", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  m:SetAllPoints(t)
  B.Decoupe(t, m)
end
function B.Echelles() for _, f in ipairs(B.echelles or {}) do f() end end
-- Position de la souris dans le repère d'un cadre (origine en bas à gauche).
function B.Souris(cadre)
  local x, y = GetCursorPosition()
  local e = cadre:GetEffectiveScale()
  return x / e - (cadre:GetLeft() or 0), y / e - (cadre:GetBottom() or 0)
end
function B.Vers(a, b, dt, v) return a + (b - a) * (1 - math.exp(-dt * v)) end

-- Identité d'une action. Le jeu donne à une macro le numéro du sort qu'elle montre, commun à d'autres macros : son nom la distingue.
function B.CleAction(s)
  local t, id = GetActionInfo(s)
  if t == "macro" then local n = C_ActionBar.GetActionText(s) if B.Connu(n) and n and n ~= "" then id = n end end
  return t and t .. ":" .. tostring(id), t, id
end

-- Image d'une action. Juste après un chargement, le jeu ne connaît pas encore celle d'un objet : elle se lit alors sur l'objet.
function B.IconeAction(s)
  local t = C_ActionBar.GetActionTexture(s)
  if t == nil then
    local genre, id = GetActionInfo(s)
    if genre == "item" and B.Connu(id) and id then t = C_Item.GetItemIconByID(id) end
  end
  return t
end

-- Nom d'une action de barre, ou rien si le jeu ne le connaît pas encore.
function B.NomAction(s)
  local genre, id = GetActionInfo(s)
  if not B.Connu(id) or not id then return C_ActionBar.GetActionText(s) end
  return genre == "spell" and C_Spell.GetSpellName(id) or genre == "item" and C_Item.GetItemNameByID(id) or genre == "flyout" and GetFlyoutInfo and (GetFlyoutInfo(id))
    or genre == "summonmount" and C_MountJournal and C_MountJournal.GetMountInfoByID and (C_MountJournal.GetMountInfoByID(id)) or C_ActionBar.GetActionText(s)
end

local cache = CreateFrame("Frame")
cache:Hide()
function B.Cacher(f, garderEvenements)
  if not f then return end
  if not garderEvenements then f:UnregisterAllEvents() end
  if f.HideBase then f:HideBase() else f:Hide() end
  f:SetParent(cache)
  -- Le jeu range lui-même certains cadres (barres d'attaque, usure, butin) et les rattache à l'écran : ils repartent aussitôt.
  if f.bigiCache then return end
  f.bigiCache = true
  local function renvoie()
    if f:GetParent() == cache then return end
    if InCombatLockdown() and f:IsProtected() then C_Timer.After(1, renvoie) else f:SetParent(cache) end
  end
  hooksecurefunc(f, "SetParent", renvoie)
end
-- Masqué mais actif : ses boutons reçoivent encore les clics relayés par le menu.
local fantome = CreateFrame("Frame", nil, UIParent)
fantome:SetAlpha(0)
function B.Effacer(f)
  if not f then return end
  f:SetParent(fantome)
  if f.EnableMouse then f:EnableMouse(false) end
  for _, e in ipairs({ f:GetChildren() }) do if e.EnableMouse then e:EnableMouse(false) end end
end

-- Présence d'un élément : « auto » suit la règle de l'élément, les autres modes la remplacent. L'opacité se règle à part.
function B.Vise(cle, auto, survol)
  -- Aperçu depuis les réglages : tout se montre le temps du clic.
  if B.apercu then return 1 end
  local m = B.db.modes[cle] or B.MODES[cle]
  if survol then auto = 1 end
  if m == "toujours" then auto = 1 elseif m == "combat" then auto = (InCombatLockdown() or survol) and 1 or 0 elseif m == "survol" then auto = survol and 1 or 0 end
  return auto
end
B.MODES = { groupe = "toujours" }
-- L'écran d'absence occupe le bas de l'écran : ce qui s'y trouve lui laisse la place, même avec une cible.
local EN_BAS = { joueur = true, cible = true, combo = true, lames = true, familier = true }
function B.Opacite(cle) return B.absent and EN_BAS[cle] and 0 or B.db.opacites[cle] or 1 end
-- Un module éteint n'est pas chargé : l'élément du jeu reste à sa place.
function B.Eteint(nom) return B.db.eteints[nom] or false end
-- Nombre écrit en entier ou abrégé. Les deux passent aussi avec une valeur secrète.
function B.Nombre(v) if B.db.cadreNombres == "courts" then return AbbreviateNumbers(v) end return v end
-- Couleur réglable : celle du profil, sinon celle donnée.
function B.Teinte(cle, c) return B.db.couleurs[cle] or c end

-- Seuils de vie : le jeu fait le calcul lui-même, l'addon n'a pas le droit de lire la vie en combat.
local courbe
function courbe(...)
  local c, p = C_CurveUtil.CreateCurve(), { ... }
  for i = 1, #p, 2 do c:AddPoint(p[i], p[i + 1]) end
  return c
end
-- Opacité tant que la vie n'est pas pleine. « reste » (0 à 1) : ce qui demeure à vie pleine, le temps du fondu.
local blesse = {}
function B.CourbeBlesse(opacite, reste)
  reste = math.floor(reste * 12 + .5) / 12
  local k = opacite .. ":" .. reste
  blesse[k] = blesse[k] or courbe(0, opacite, .985, opacite, .99, opacite * reste, 1, opacite * reste)
  return blesse[k]
end
B.CRITIQUE = courbe(0, 1, .35, 1, .36, 0, 1, 0) -- 1 sous 35 % de vie
B.ENTAME = courbe(0, 1, .95, 1, .96, 0, 1, 0) -- 1 sous 95 % : au-dessus, le chiffre est masqué

-- Une quête sur la carte : celle de BigiUI, ou celle du jeu quand le module est désactivé.
function B.QueteCarte(id)
  if B.CarteQuete and not B.Eteint("carte") then B.CarteQuete(id)
  elseif InCombatLockdown() then UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT or "Impossible en combat.", 1, .4, .35)
  elseif QuestMapFrame_OpenToQuestDetails then QuestMapFrame_OpenToQuestDetails(id)
  else ToggleWorldMap() end
end

-- Réglages ------------------------------------------------------------------
-- Valeurs de départ. Un profil ne garde que ce qui s'en écarte : il reste court à partager, et une valeur de départ corrigée profite à tous.
B.DEFAUTS = {
  roue = "T", anims = true, habillage = true, fenetres = true, discussion = true, messagerie = true, messagesCombat = true, camera = true, tailleMessages = 1,
  -- Lames
  lameCible = true, lameAttente = 4, lameLarge = 28, lamePleine = 62, lameHaut = 52, lameEcart = 4, lameTouches = true, lameDecompte = true, lameVie = true, lameFond = .5, lamePortee = true, lameEclat = true, tailleCombo = 1,
  -- Joueur et cible
  cadreLarge = 270, cadreVieHaut = 30, cadreManaHaut = 9, cadreValeurs = "tout", cadreNombres = "entiers", cadrePct = true, cadreNiveau = true, cadreClasse = true, cadrePortraits = "anime", cadrePortraitTaille = .84, cadreBouclier = true,
  cadreBuffs = true, cadreDebuffs = true, cadreAutres = "survol", effetsDiscrets = true, cadreTailleBuffs = 30, cadreTailleDebuffs = 38, cadreDurees = true, cadreVise = true, cadreChevron = true, cadreDanger = true, cadreIncante = true, cadreSortCible = true,
  -- Groupe et raid
  groupeLarge = 200, groupeHaut = 40, groupeEcart = 18, groupeSens = "colonne", groupePct = "toujours", groupeClasse = true, groupePortraits = false, groupeDissipe = true, groupeDebuffs = 4, groupeBuffs = 5, groupeTailleDebuffs = 28, groupeTailleBuffs = 18, groupeLoin = .45,
  raidLarge = 104, raidHaut = 38, raidEcart = 4, raidSens = "colonnes", raidPortraits = false, raidDebuffs = 2, raidFiltre = "dissipables",
  -- Barres de nom des ennemis
  plaqueLarge = 168, plaqueHaut = 14, plaqueNom = true, plaqueNiveau = true, plaquePct = true, plaqueDebuffs = 5, plaqueBuffs = 2, plaqueTaille = 26, plaqueAutres = .7, plaqueGrossit = true, plaqueDistance = 41, plaqueMenace = true, plaqueDegats = true, trainee = true, traineeQuete = true, traineeForce = 1, traineeLong = 300, traineeLigne = false, traineeLarge = 1,
  folletCouleur = "accent", folletTaille = 1, folletVitesse = 1, folletHaut = 1.1, folletSillage = 1, folletSol = 1, folletFlotte = 1, folletNombre = 1, folletPause = 0, folletCoeur = true, folletEclat = true, plaqueQuete = true,
  -- Objets du décor
  objetsQuete = true, objetsRecolte = true, objetsCoffres = true, objetsTaille = 1, objetsHaut = 0,
  -- Compteur, discussion, suivi, annonces
  degatsCombat = true, compteurLarge = 300, compteurLignes = 7, compteurApres = 8, discussionTaille = 14, discussionBoutons = true, suiviCombat = .6, suiviLarge = 300, suiviMax = 8, suiviTri = "ordre", suiviMasque = false, suiviDistance = true, suiviNiveau = true, tailleSuivi = .9, erreurs = "unique",
  momentLieu = true, momentNiveau = true, momentQuete = true, usureSeuil = 25, veilleCamera = true, repareAuto = false, venteAuto = false, decors = "theme", decorForce = 1, experience = true,
  tailleInterface = 1, tailleLames = .9, tailleRoue = 1, tailleCadres = .8, tailleGroupe = .9, tailleQuetes = 1, tailleFenetres = 1, tailleProcs = 1, tailleGuide = 1, guideCombat = .45, tailleMenu = 1, tailleCompteur = .9,
  -- Pêche, rappels, donjons
  pecheTouche = "F", pecheSon = true, pecheForce = 2.5, pecheAppat = true, pecheArmes = true, rappelAvant = 1, donjonsLimite = 5, donjonsAvis = true, encycloBulle = true,
  rappelRepas = .6, soinsTouche = "", butinRapide = true, sacsSeuil = 2, bijouMonture = false, raresSon = true, stratesPastille = true, marquesObjets = true,
  -- Manette
  manetteMode = "demande", manetteRetour = 4, manetteSymboles = "auto", manetteCouleurs = true, manetteTaille = .82, manetteRepos = "discrete", manettePetits = true, manetteVie = true, manetteRoue = "auto", manetteRoueVue = "etages", manetteRoueNoms = true,
  manetteVibre = .35, manetteVitesse = 9, manetteLegende = true, manetteBulle = true,
  contraste = "normal", theme = "givre", accent = "theme", forme = "theme", police = "theme", tailleTextes = 1, lueurs = 1,
}
-- Réglages sans valeur de départ, et tables par élément : places, tailles, opacités, présence, couleurs.
local LIBRES = { accentCouleur = true, folletTeinte = true, carteTaille = true, carteFormat = true, compteurMode = true, carteZoomPetit = true, carteZoomGrand = true, carteChemin = true, carteInconnu = true, carteNoms = true, carteRelief = true, carteGrottes = true, carteVols = true, carteDonjons = true, carteQuetes = true, disposition = true, sacsVue = true, talentsVue = true, queteTexte = true }
local TABLES = { sacsPlies = true, places = true, placesMain = true, echellesMain = true, echelles = true, opacites = true, modes = true, couleurs = true, eteints = true }
B.LIBRES, B.TABLES = LIBRES, TABLES
-- Forme attendue de chaque valeur, pour écarter ce qu'un fichier abîmé aurait changé.
local FORMES = { accentCouleur = "table", folletTeinte = "table", carteTaille = "table", carteFormat = "string", compteurMode = "string", carteZoomPetit = "number", carteZoomGrand = "number", disposition = "string", sacsVue = "string", talentsVue = "string",
  sacsPlies = "boolean", places = "table", placesMain = "table", echellesMain = "number", echelles = "number", opacites = "number", modes = "string", couleurs = "table", eteints = "boolean" }
local TRIPLES = { couleurs = true, accentCouleur = true, folletTeinte = true }
local function nombres(k, v) return type(v[1]) == "number" and type(v[2]) == "number" and (not TRIPLES[k] or type(v[3]) == "number") end
local function saine(k, v)
  if TABLES[k] then
    if type(v) ~= "table" then return false end
    for x, y in pairs(v) do if type(x) ~= "string" or type(y) ~= FORMES[k] or FORMES[k] == "table" and not nombres(k, y) then v[x] = nil end end
    return true
  end
  local f = B.DEFAUTS[k]
  if f ~= nil then return type(v) == type(f) end
  return not LIBRES[k] or type(v) == (FORMES[k] or "boolean") and (type(v) ~= "table" or nombres(k, v))
end
local function reglage(k) return B.DEFAUTS[k] ~= nil or LIBRES[k] or TABLES[k] end
-- WoW Forever : prénom et nom de famille. Plusieurs personnages d'un même compte peuvent partager le prénom.
function B.NomComplet(u)
  local a, b = UnitName(u or "player")
  if not (B.Connu(a) and B.Connu(b) and a and b and b ~= "") then return a end
  return a .. " " .. b
end
local function ancienneCle() return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "") end
function B.CleProfil()
  local a, b = UnitFullName("player")
  return b and b ~= "" and (a or "?") .. "-" .. b or ancienneCle()
end
-- Avant la 1.0.5, la clé ne contenait que le prénom : chaque personnage reprend les réglages rangés sous l'ancienne.
local function reprendCle(d)
  local cle, avant = B.CleProfil(), ancienneCle()
  if cle == avant then return end
  for _, k in ipairs({ "attribue", "plaquesPosees", "manetteDispositions", "manetteParNous" }) do
    local t = d[k]
    if type(t) == "table" and t[cle] == nil then t[cle] = t[avant] end
  end
end
-- B.db : un seul accès pour tout. Les réglages vont dans le profil actif, le reste (messages, journal) reste commun.
function B.Prepare()
  if B.db then return end
  if type(BIGILUA_DB) ~= "table" then BIGILUA_DB = {} end
  local d = BIGILUA_DB
  d.journal = B.attente or {}
  -- Avant la 0.4, le cadre et le menu restaient affichés hors combat.
  -- La question reste en attente tant qu'elle n'a pas reçu de réponse, même après un rechargement.
  if d.version == nil and not d.accueilVu then d.accueil = "attente" end
  if type(d.version) ~= "number" then d.version = 0 end
  if d.version < 4 then d.cadreFixe, d.menu, d.tailleCarte, d.version = nil, nil, nil, 4 end
  -- Le groupe et le raid restent affichés : c'est le réglage de départ, y compris pour qui avait déjà l'addon.
  if d.version < 5 then d.groupeFixe, d.version = nil, 5 end
  -- Un fichier abîmé ne doit pas empêcher l'interface de se charger : ce qui n'a plus la bonne forme repart à zéro.
  local function table_(v) return type(v) == "table" and v or {} end
  d.profils, d.attribue = table_(d.profils), table_(d.attribue)
  for k, p in pairs(d.profils) do
    if type(p) ~= "table" then d.profils[k] = nil
    else for c, v in pairs(p) do if not saine(c, v) then p[c] = nil end end end
  end
  reprendCle(d)
  local cle = B.CleProfil()
  local nom = d.attribue[cle]
  if not nom or not d.profils[nom] then nom = "Général" end
  d.profils[nom] = d.profils[nom] or {}
  local p = d.profils[nom]
  -- Avant la 0.12, un seul jeu de réglages, à la racine : il devient le profil « Général ».
  for k, v in pairs(d) do if reglage(k) then if p[k] == nil and v ~= B.DEFAUTS[k] and saine(k, v) then p[k] = v end d[k] = nil end end
  -- Avant la 0.12, la présence se réglait par des cases séparées.
  local m = p.modes or {}
  for ancien, x in pairs({ lamesFixes = "lames", cadreFixe = "joueur", menu = "menu", compteurFixe = "degats" }) do
    local v = p[ancien] if v == nil then v = d[ancien] end
    if v == true then m[x] = "toujours" end
    p[ancien], d[ancien] = nil, nil
  end
  if d.groupeFixe == false then m.groupe = "auto" end
  if d.visages == false then p.cadrePortraits = "image" end
  for ancien, x in pairs({ quetes = "quêtes", procs = "procs", plaques = "plaques de nom", moments = "moments" }) do if d[ancien] == false then p.eteints = p.eteints or {} p.eteints[x] = true end d[ancien] = nil end
  d.groupeFixe, d.visages, p.modes = nil, nil, m
  -- Avant la 0.12.1, groupe et raid partageaient une place : le raid garde celle choisie à la main.
  if d.version < 6 then
    for _, x in pairs(d.profils) do
      if type(x) == "table" and x.disposition ~= "soigneur" and x.disposition ~= "resserre" then
        for _, t in ipairs({ "places", "echelles" }) do
          local l = x[t]
          if type(l) == "table" and l.raid == nil then local g = l.groupe l.raid = type(g) == "table" and { g[1], g[2] } or g end
        end
      end
    end
    d.version = 6
  end
  -- Avant la 0.18, une place choisie à la main était multipliée par la taille de l'élément.
  if d.version < 7 then
    local de = { joueur = "tailleCadres", cible = "tailleCadres", incantation = "tailleCadres", annexes = "tailleCadres", focus = "tailleCadres", familier = "tailleCadres", groupe = "tailleGroupe", raid = "tailleGroupe", lames = "tailleLames", postures = "tailleLames", barreFamilier = "tailleLames", descendre = "tailleLames", degats = "tailleCompteur", suivi = "tailleSuivi", menu = "tailleMenu", procs = "tailleProcs", quetes = "tailleQuetes", messages = "tailleMessages", manette = "manetteTaille" }
    local function convertit(x, places, echelles, dispo)
      if type(places) ~= "table" then return end
      for n, v in pairs(places) do
        local a, b = x[de[n] or n:find("^fen_") and "tailleFenetres" or ""], type(echelles) == "table" and echelles[n]
        local k = (type(a) == "number" and a or 1) * (type(b) == "number" and b or 1)
        if type(v) == "table" and type(v[1]) == "number" and type(v[2]) == "number" and not (dispo and B.PlaceDeDisposition and B.PlaceDeDisposition(dispo, n, v)) then places[n] = { v[1] * k, v[2] * k } end
      end
    end
    for _, x in pairs(d.profils) do
      if type(x) == "table" then
        -- Les places d'une disposition restent celles de la disposition.
        convertit(x, x.places, x.echelles, x.disposition)
        convertit(x, x.placesMain, x.echellesMain)
      end
    end
    d.version = 7
  end
  -- Les dispositions ont été ajustées en 0.27, en 0.28 et en 0.29 : les profils restés dessus suivent.
  if d.version < 11 then
    for _, x in pairs(d.profils) do if type(x) == "table" and B.MetAJourDisposition then B.MetAJourDisposition(x) end end
    d.version = 11
  end
  -- Avant la 1.0.15, réduire les alertes de proc les faisait descendre : une place choisie pour compenser n'a plus lieu d'être.
  if d.version < 12 then
    for _, x in pairs(d.profils) do
      if type(x) == "table" and type(x.places) == "table" and ((x.tailleProcs or 1) ~= 1 or (x.tailleInterface or 1) ~= 1 or type(x.echelles) == "table" and (x.echelles.procs or 1) ~= 1) then x.places.procs = nil end
      if type(x) == "table" and type(x.placesMain) == "table" and ((x.tailleProcs or 1) ~= 1 or (x.tailleInterface or 1) ~= 1 or type(x.echellesMain) == "table" and (x.echellesMain.procs or 1) ~= 1) then x.placesMain.procs = nil end
    end
    d.version = 12
  end
  -- Une place choisie pour les messages reste où elle se voit, bien que la réduction ne les fasse plus descendre.
  if d.version < 13 then
    for _, x in pairs(d.profils) do if type(x) == "table" then B.Convertit13(x) end end
    d.version = 13
  end
  if d.version < 14 then
    for _, x in pairs(d.profils) do if type(x) == "table" then B.Convertit14(x) end end
    d.version = 14
  end
  B.profil, B.nomProfil = p, nom
  -- État au chargement : la fenêtre des réglages sait ainsi ce qui attend un rechargement.
  local charge = {} for k, v in pairs(p) do if type(v) == "table" then local t = {} for a, b in pairs(v) do t[a] = b end charge[k] = t else charge[k] = v end end
  B.charge = charge
  B.db = setmetatable({}, {
    __index = function(_, k)
      if not reglage(k) then return BIGILUA_DB[k] end
      local v = p[k]
      if v == nil then if TABLES[k] then v = {} p[k] = v return v end return B.DEFAUTS[k] end
      return v
    end,
    __newindex = function(_, k, v)
      if not reglage(k) then BIGILUA_DB[k] = v return end
      if v == B.DEFAUTS[k] then v = nil end
      p[k] = v
    end,
  })
  if B.PoseTheme then B.PoseTheme() end
end

-- Messages d'un profil antérieur à la version 13 : la réduction ne les fait plus descendre.
function B.Convertit13(x)
  for places, ech in pairs({ places = "echelles", placesMain = "echellesMain" }) do
    local p = type(x[places]) == "table" and x[places].messages
    local k = (x.tailleMessages or B.DEFAUTS.tailleMessages or 1) * (x.tailleInterface or 1) * (type(x[ech]) == "table" and x[ech].messages or 1)
    if type(p) == "table" and tonumber(p[2]) and k ~= 1 then p[2] = math.floor(p[2] - 330 * (1 - k) + .5) end
  end
end
-- Places d'un profil antérieur à la version 14 : le suivi et la petite carte, que leur propre taille faisait descendre, restent où ils se voyaient.
function B.Convertit14(x)
  for places, ech in pairs({ places = "echelles", placesMain = "echellesMain" }) do
    for n, bord in pairs({ suivi = SUIVI, carte = { -350, -350 } }) do
      local p = type(x[places]) == "table" and x[places][n]
      local t = (n == "suivi" and (x.tailleSuivi or B.DEFAUTS.tailleSuivi) or 1) * (type(x[ech]) == "table" and x[ech][n] or 1) * math.max(1, x.tailleInterface or 1)
      if type(p) == "table" and tonumber(p[2]) and math.abs(bord[1] * t - bord[2]) > 1 then p[2] = math.floor(p[2] + bord[1] * t - bord[2] + .5) end
    end
    -- Le cadre du familier part de 160 pixels plus à droite : une place choisie à la main ne bouge pas à l'écran.
    local p = type(x[places]) == "table" and x[places].familier
    if type(p) == "table" and tonumber(p[1]) and not (places == "places" and x.disposition and B.PlaceDeDisposition and B.PlaceDeDisposition(x.disposition, "familier", p)) then
      p[1] = math.floor(p[1] - 160 * (x.tailleCadres or B.DEFAUTS.tailleCadres) * (x.tailleInterface or 1) * (type(x[ech]) == "table" and x[ech].familier or 1) + .5)
    end
  end
end

B.modules = {}
B.relit = {} -- redessins demandés quand un réglage immédiat change
local function lance()
  for _, m in ipairs(B.modules) do if B.db.eteints[m[1]] then B.Note("module éteint", m[1]) else B.Garde(m[1], m[2])() end end
  if B.Generale() ~= 1 then B.Echelles() end -- les zones de déplacement sont connues maintenant : rien ne sort de l'écran
end
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_ACTION_BLOCKED")
ev:RegisterEvent("ADDON_ACTION_FORBIDDEN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("UI_SCALE_CHANGED")
ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
ev:SetScript("OnEvent", function(_, e, a, b)
  if e == "ADDON_LOADED" then if a == "BIGILUA" then B.Prepare() end
  elseif e == "PLAYER_LOGIN" then
    B.Prepare()
    B.Note("version", C_AddOns.GetAddOnMetadata("BIGILUA", "Version") .. ", client " .. tostring((GetBuildInfo())))
    -- Rechargement en plein combat : le client 1.60.1 pose le verrou après PLAYER_LOGIN, tout se construit donc ici.
    -- Si un client le posait avant, la construction attendrait la fin du combat.
    if InCombatLockdown() then ev.attend = true B.Note("chargement", "reporté à la fin du combat") else lance() end
  elseif e == "ADDON_ACTION_BLOCKED" or e == "ADDON_ACTION_FORBIDDEN" then
    if a == "BIGILUA" then B.Note("BLOQUÉ " .. tostring(b), e .. (InCombatLockdown() and " en combat" or "")) end
  else
    if ev.attend and not InCombatLockdown() then ev.attend = nil lance() end
    B.Echelles()
  end
end)
