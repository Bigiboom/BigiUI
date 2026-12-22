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
      if not vus["ERREUR " .. nom] then print("|cff8edce8BIGILUA|r erreur dans " .. nom .. " : " .. tostring(err)) end
      B.Note("ERREUR " .. nom, err)
    end
  end
end

-- Racine à l'échelle de la maquette : 1 unité = 1 pixel d'un écran de 1080 lignes.
-- « place » : l'élément se déplace à la souris (Réglages), son décalage est gardé dans BIGILUA_DB.places.
function B.Racine(nom, reglage, place)
  local r = CreateFrame("Frame", nom, UIParent)
  r:SetAllPoints(UIParent)
  local function echelle()
    if InCombatLockdown() then return end
    local s = UIParent:GetHeight() / 1080 * (reglage and B.db[reglage] or 1)
    r:SetScale(s)
    r:ClearAllPoints()
    local d = place and B.db.places[place]
    r:SetPoint("BOTTOM", UIParent, "BOTTOM", d and d[1] or 0, d and d[2] or 0)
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
function B.Connu(v) return v ~= nil and not issecretvalue(v) end
function B.Aplat(p, r, g, b, a, couche, sous)
  local t = p:CreateTexture(nil, couche or "BACKGROUND", nil, sous)
  t:SetAllPoints()
  t:SetColorTexture(r, g, b, a)
  return t
end
-- Graisses : Light pour les grands titres, SemiBold pour les chiffres, Medium sinon.
function B.Texte(parent, taille, align, graisse)
  local t = parent:CreateFontString(nil, "OVERLAY")
  t:SetFont(graisse and B.POLICE:gsub("Medium", graisse) or B.POLICE, taille, "")
  t:SetShadowColor(0, 0, 0, 1)
  t:SetShadowOffset(1, -1)
  if align then t:SetJustifyH(align) end
  return t
end
function B.Barre(parent, c)
  local b = CreateFrame("StatusBar", nil, parent)
  b:SetStatusBarTexture(B.BLANC)
  b:SetStatusBarColor(c[1], c[2], c[3])
  b:SetMinMaxValues(0, 1)
  b:SetValue(1)
  return b
end
function B.Image(parent, nom, taille, couche)
  local t = parent:CreateTexture(nil, couche or "ARTWORK")
  t:SetTexture(B.IMG .. nom)
  if taille then t:SetSize(taille, taille) end
  return t
end
-- Icône ronde : le masque suit la taille de l'icône.
function B.Rond(t)
  local m = t:GetParent():CreateMaskTexture()
  m:SetTexture(B.IMG .. "rond", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  m:SetAllPoints(t)
  t:AddMaskTexture(m)
end
function B.Echelles() for _, f in ipairs(B.echelles or {}) do f() end end
-- Position de la souris dans le repère d'un cadre (origine en bas à gauche).
function B.Souris(cadre)
  local x, y = GetCursorPosition()
  local e = cadre:GetEffectiveScale()
  return x / e - (cadre:GetLeft() or 0), y / e - (cadre:GetBottom() or 0)
end
function B.Vers(a, b, dt, v) return a + (b - a) * (1 - math.exp(-dt * v)) end

local cache = CreateFrame("Frame")
cache:Hide()
function B.Cacher(f, garderEvenements)
  if not f then return end
  if not garderEvenements then f:UnregisterAllEvents() end
  if f.HideBase then f:HideBase() else f:Hide() end
  f:SetParent(cache)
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

-- Seuils de vie : le jeu fait le calcul lui-même, l'addon n'a pas le droit de lire la vie en combat.
local function courbe(...)
  local c, p = C_CurveUtil.CreateCurve(), { ... }
  for i = 1, #p, 2 do c:AddPoint(p[i], p[i + 1]) end
  return c
end
B.CRITIQUE = courbe(0, 1, .35, 1, .36, 0, 1, 0) -- 1 sous 35 % de vie
B.ENTAME = courbe(0, 1, .95, 1, .96, 0, 1, 0) -- 1 sous 95 % : au-dessus, le chiffre est masqué

B.modules = {}
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_ACTION_BLOCKED")
ev:RegisterEvent("ADDON_ACTION_FORBIDDEN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("UI_SCALE_CHANGED")
ev:SetScript("OnEvent", function(_, e, a, b)
  if e == "PLAYER_LOGIN" then
    BIGILUA_DB = BIGILUA_DB or {}
    B.db = BIGILUA_DB
    B.db.journal = B.attente or {}
    -- Avant la 0.4, le cadre et le menu restaient affichés hors combat.
    if (B.db.version or 0) < 4 then B.db.cadreFixe, B.db.menu, B.db.tailleCarte, B.db.version = nil, nil, nil, 4 end
    -- Le groupe et le raid restent affichés : c'est le réglage de départ, y compris pour qui avait déjà l'addon.
    if B.db.version < 5 then B.db.groupeFixe, B.db.version = nil, 5 end
    for k, v in pairs({ roue = "T", menu = false, lamesFixes = false, degatsCombat = true, cadreFixe = false, groupeFixe = true, visages = true, procs = true, quetes = true, fenetres = true, anims = true, moments = true, plaques = true, habillage = true, discussion = true, messagerie = true, messagesCombat = true, camera = true, tailleMessages = 1,
      tailleLames = 1, tailleRoue = 1, tailleCadres = 1, tailleGroupe = 1, tailleQuetes = 1, tailleFenetres = 1, places = {} }) do
      if B.db[k] == nil then B.db[k] = v end
    end
    B.Note("version", C_AddOns.GetAddOnMetadata("BIGILUA", "Version") .. ", client " .. tostring((GetBuildInfo())))
    for _, m in ipairs(B.modules) do B.Garde(m[1], m[2])() end
  elseif e == "ADDON_ACTION_BLOCKED" or e == "ADDON_ACTION_FORBIDDEN" then
    if a == "BIGILUA" then B.Note("BLOQUÉ " .. tostring(b), e .. (InCombatLockdown() and " en combat" or "")) end
  else
    B.Echelles()
  end
end)
