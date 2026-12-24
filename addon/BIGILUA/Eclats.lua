local _, B = ...
-- Objets du décor : une aura au sol autour de ce qui sert à une quête, se récolte ou s'ouvre.
-- Le jeu désigne un seul objet à la fois, le plus proche avec lequel interagir ; l'aura suit cette désignation.
local connu = B.Connu
local SOFT = "softinteract"

-- Quêtes -----------------------------------------------------------------------
-- Une unité sert-elle à une quête en cours ? Rend vrai et l'avancement « 3/8 » quand l'infobulle du jeu le donne.
function B.QueteUnite(u)
  local ok, lie = pcall(C_QuestLog.UnitIsRelatedToActiveQuest, u)
  if not ok or not connu(lie) or not lie then return false end
  local bon, d = pcall(C_TooltipInfo.GetUnit, u)
  if not bon or type(d) ~= "table" or not connu(d.lines) then return true end
  local T, moi, a_moi, vu = Enum.TooltipDataLineType, UnitName("player"), true, false
  for _, l in ipairs(d.lines) do
    local s = l.leftText
    if connu(l.type) and connu(s) and type(s) == "string" then
      -- En groupe, l'infobulle liste aussi l'avancement des autres : chaque nom ouvre sa partie.
      if l.type == T.QuestPlayer then a_moi = s:find(moi, 1, true) ~= nil
      elseif l.type == T.QuestTitle then a_moi = true
      elseif l.type == T.QuestObjective and a_moi then
        vu = true
        local a, b = s:match("(%d+)%s*/%s*(%d+)")
        if not a then return true end
        if tonumber(a) < tonumber(b) then return true, a .. "/" .. b end
      end
    end
  end
  return not vu
end
-- Nom exact cité par un objectif pas encore rempli.
local function cite(nom)
  if not connu(nom) or type(nom) ~= "string" or #nom < 4 then return false end
  for i = 1, C_QuestLog.GetNumQuestLogEntries() do
    local q = C_QuestLog.GetInfo(i)
    if q and not q.isHeader and q.questID then
      for _, o in ipairs(C_QuestLog.GetQuestObjectives(q.questID) or {}) do
        if not o.finished and connu(o.text) and o.text and o.text:lower():find(nom:lower(), 1, true) then return true end
      end
    end
  end
  return false
end

-- Réglages du jeu -----------------------------------------------------------------
-- Sans eux, le jeu ne désigne rien à la souris. Les valeurs d'origine sont gardées et rendues à la déconnexion.
local VOULU = { SoftTargetInteract = "3", SoftTargetIconGameObject = "1", SoftTargetIconInteract = "0", SoftTargetNameplateInteract = "0", SoftTargetInteractRange = "15", SoftTargetInteractArc = "2",
  SoftTargetInteractOnlyInRange = "0", SoftTargetInteractRangeIsHard = "0", nameplateGameObjectMaxDistance = "60" }
local function lit(k) local ok, v = pcall(C_CVar.GetCVar, k) return ok and v or nil end
local function pose()
  -- À la manette, le jeu gère lui-même cette désignation.
  if B.manette or InCombatLockdown() then return false end
  local d = BIGILUA_DB
  if type(d.interaction) ~= "table" then d.interaction = {} end
  for k, v in pairs(VOULU) do
    local a = lit(k)
    if a ~= nil and tonumber(a) ~= tonumber(v) then
      if d.interaction[k] == nil then d.interaction[k] = a end
      pcall(C_CVar.SetCVar, k, v)
    end
  end
  return true
end
local function rend(manette)
  local d = BIGILUA_DB
  if type(d) ~= "table" or type(d.interaction) ~= "table" then return end
  for k, a in pairs(d.interaction) do
    -- À la manette, le jeu choisit l'objet lui-même ; l'aura garde seulement de quoi le retrouver à l'écran.
    if not (manette and (k == "SoftTargetIconGameObject" or k == "nameplateGameObjectMaxDistance")) then
    -- Un réglage changé entre-temps par le joueur ou un autre addon lui appartient.
    if VOULU[k] and tonumber(lit(k)) == tonumber(VOULU[k]) then pcall(C_CVar.SetCVar, k, a) end
    -- Le jeu refuse parfois sans erreur, en combat surtout : la valeur reste alors gardée pour la prochaine fois.
    if not VOULU[k] or tonumber(a) == tonumber(VOULU[k]) or tonumber(lit(k)) ~= tonumber(VOULU[k]) then d.interaction[k] = nil end
    end
  end
  if not next(d.interaction) then d.interaction = nil end
end

-- Reconnaissance --------------------------------------------------------------------
-- Le curseur que le jeu réserve à l'objet dit sa nature. L'ordre compte : « questinteract » est d'abord une quête.
local CURSEURS = { { "quest", "quete" }, { "important", "quete" }, { "recurring", "quete" }, { "wrapper", "quete" }, { "gather", "plante" }, { "mine", "filon" }, { "picklock", "coffre" }, { "lootall", "coffre" }, { "pickup", "coffre" },
  { "mail", "service" }, { "speak", "service" }, { "buy", "service" }, { "trainer", "service" }, { "taxi", "service" }, { "innkeeper", "service" }, { "repair", "service" }, { "fishing", "service" } }
local sonde, numeros
local function duNom(s)
  if not connu(s) or type(s) ~= "string" then return end
  s = s:lower()
  for _, c in ipairs(CURSEURS) do if s:find(c[1], 1, true) then return c[2], s:find("unable", 1, true) ~= nil end end
  return nil, s:find("unable", 1, true) ~= nil
end
local function curseur(u)
  if not sonde then
    sonde = CreateFrame("Frame"):CreateTexture() numeros = {}
    -- Le jeu rend parfois un numéro d'image : la correspondance se construit une fois, à partir des noms.
    for _, n in ipairs({ "Quest", "QuestInteract", "QuestRepeatable", "GatherHerbs", "Mine", "PickLock", "LootAll", "Pickup", "Mail", "Speak", "Buy", "Trainer", "Taxi", "Innkeeper", "Repair" }) do
      for _, p in ipairs({ "", "Unable" }) do
        sonde:SetTexture([[Interface\Cursor\]] .. p .. n)
        local t = sonde:GetTexture()
        if type(t) == "number" then numeros[t] = { duNom(p .. n) } end
      end
    end
  end
  local ok, a = pcall(SetUnitCursorTexture, sonde, u, nil, true, false)
  if not ok or not connu(a) or not a then return end
  local t = sonde:GetTexture()
  if connu(t) and numeros[t] then return numeros[t][1], numeros[t][2] end
  local g, non = duNom(t)
  if not g then g, non = duNom(sonde.GetAtlas and sonde:GetAtlas()) end
  return g, non
end
local METIERS = { plante = { 2383, 8387 }, filon = { 2580, 8388 } }
local function saitRecolter(g)
  if not METIERS[g] then return true end
  for _, s in ipairs(METIERS[g]) do if C_SpellBook.IsSpellKnown(s) then return true end end
  return false
end
local OPTION = { quete = "objetsQuete", plante = "objetsRecolte", filon = "objetsRecolte", coffre = "objetsCoffres" }
-- Rend la nature de l'objet, et s'il est refusé pour l'instant (métier trop bas, serrure).
function B.NatureObjet(u)
  local g, non = curseur(u)
  if g ~= "plante" and g ~= "filon" and g ~= "service" and (g == "quete" or B.QueteUnite(u) or cite(UnitName(u))) then g = "quete" end
  if not OPTION[g] or not B.db[OPTION[g]] or not saitRecolter(g) then return end
  return g, non
end

-- Dessin -------------------------------------------------------------------------------
local TEINTES = { quete = { 1, .8, .36 }, plante = { .52, .95, .5 }, filon = { 1, .62, .36 }, coffre = { .74, .62, 1 } }
local GRAINS = 7
local function construit()
  local f = CreateFrame("Frame", nil, UIParent)
  f:SetSize(120, 120) f:SetFrameStrata("BACKGROUND") f:SetIgnoreParentAlpha(true) f:Hide()
  B.SurDecor(f)
  f.lueur = B.Lumiere(f, "lueur", 170, 92, { 1, 1, 1 }, 1, "BACKGROUND") f.lueur:SetPoint("CENTER", 0, -14)
  -- Deux anneaux écrasés, comme posés au sol : l'un tient, l'autre s'élargit en onde.
  f.a1 = B.Lumiere(f, "orbite", 118, 50, { 1, 1, 1 }, 1, "BORDER") f.a1:SetPoint("CENTER", 0, -20)
  f.a2 = B.Lumiere(f, "orbitefuite", 96, 40, { 1, 1, 1 }, 1, "BORDER", 1) f.a2:SetPoint("CENTER", 0, -20)
  f.colonne = B.Lumiere(f, "cone", 84, 96, { 1, 1, 1 }, 1, "BACKGROUND", 1) f.colonne:SetPoint("BOTTOM", f, "CENTER", 0, -24)
  f.grains = {}
  for i = 1, GRAINS do
    local g = B.Lumiere(f, "point", 7, 7, { 1, 1, 1 }, 1, "ARTWORK") g:SetAlpha(0)
    g.a, g.v, g.d = i / GRAINS * 6.28, .3 + (i * 37 % 10) / 28, (i * 53 % 17) / 17
    f.grains[i] = g
  end
  f.t, f.o, f.vif = 0, 0, 0
  return f
end
local function teinte(f, g)
  local c = TEINTES[g]
  for _, t in ipairs({ f.lueur, f.a1, f.a2, f.colonne }) do t:SetVertexColor(c[1], c[2], c[3]) end
  for _, x in ipairs(f.grains) do x:SetVertexColor(c[1] * .4 + .6, c[2] * .4 + .6, c[3] * .4 + .6) end
end
local max, min = math.max, math.min
local function anime(f, dt)
  f.t = f.t + dt
  f.o = B.Vers(f.o, f.but, dt, f.but > 0 and 7 or 12)
  if f.but == 0 and f.o < .02 then f.o = 0 f:Hide() return end
  f.vif = B.Vers(f.vif, f.pres and 1 or 0, dt, 6)
  local n, souffle = math.min(1, B.LUEUR), .5 + .5 * math.sin(f.t * 2.1)
  -- Un mètre à l'écran, à la distance de l'objet : l'aura garde sa taille dans le décor, et descend de la plaque vers le sol.
  local h, zoom = UIParent:GetHeight(), GetCameraZoom and GetCameraZoom()
  local m = B.Projection and connu(zoom) and B.Projection.focale(h) / (zoom + 4) or h / 24
  local e = max(.4, min(2.2, m * 2.5 / 118)) * B.db.objetsTaille
  f:SetScale((.82 + .18 * B.Sortie(f.o)) * e)
  if f.plaque then f:SetPoint("CENTER", f.plaque, "CENTER", 0, (B.db.objetsHaut - m * .8) / e) end
  local v = B.vueMonde
  local plat = v and v.sur and max(.3, min(.85, math.sin(v.incl))) or .45
  f:SetAlpha(f.o * (f.refus and .45 or 1))
  f.lueur:SetAlpha((.2 + .22 * f.vif + .08 * souffle) * n)
  f.a1:SetSize(118, 118 * plat) f.a1:SetAlpha((.26 + .34 * f.vif) * n)
  local onde = (f.t * .55) % 1
  local l = 50 + 104 * B.Sortie(onde)
  f.a2:SetSize(l, l * plat) f.a2:SetAlpha((1 - onde) * (.12 + .6 * f.vif) * n)
  f.colonne:SetAlpha((.05 + .16 * f.vif + .05 * souffle) * n)
  for _, g in ipairs(f.grains) do
    local v = (f.t * g.v + g.d) % 1 -- hauteur du grain, de 0 à 1
    local a = g.a + f.t * .35
    g:SetPoint("CENTER", f, "CENTER", math.cos(a) * 48 * (1 - .35 * v), -20 + math.sin(a) * 40 * plat + v * 72)
    g:SetAlpha(math.sin(v * math.pi) * (.3 + .6 * f.vif) * n)
  end
end

B.modules[#B.modules + 1] = { "objets", function()
  if not (C_NamePlate and SetUnitCursorTexture and UnitIsGameObject) then return end
  local f = construit()
  B.aura = f
  f:SetScript("OnUpdate", B.Garde("aura des objets", anime))
  f.but = 0
  local plaque, unite, nature, refus
  local function cherche()
    local la = UnitIsGameObject(SOFT)
    if not connu(la) or not la then return end
    local p = C_NamePlate.GetNamePlateForUnit(SOFT)
    if p then return p, SOFT end
    -- Le nom « softinteract » ne mène pas toujours à une barre : elle se retrouve alors parmi celles affichées.
    for i = 1, 40 do
      local u = "nameplate" .. i
      local o = UnitIsGameObject(u)
      if connu(o) and o then local q = C_NamePlate.GetNamePlateForUnit(u) if q then return q, u end end
    end
  end
  local function regarde(neuf)
    local p, u = cherche()
    if p ~= plaque or neuf then
      plaque, unite, nature = p, u, nil
      if p then nature, refus = B.NatureObjet(u) end
      if nature then
        teinte(f, nature)
        if not f:IsShown() or f.plaque ~= p then f.o = 0 end
        f.plaque = p
        f:SetParent(p) f:ClearAllPoints() f:SetFrameStrata("BACKGROUND") f:Show()
      end
    end
    f.but = nature and 1 or 0
    if nature then
      local v = UnitIsInInteractRange and UnitIsInInteractRange(unite)
      f.pres, f.refus = connu(v) and v and not refus or false, refus
    end
  end
  B.AuraRegarde = regarde
  local pose_ = pose()
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "QUEST_LOG_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT" }) do pcall(e.RegisterEvent, e, n) end
  local prevu
  e:SetScript("OnEvent", B.Garde("objets", function(_, n, u)
    if n == "PLAYER_LOGOUT" then rend() return end
    if n == "PLAYER_REGEN_ENABLED" or n == "PLAYER_ENTERING_WORLD" then if not B.manette and (not pose_ or n == "PLAYER_ENTERING_WORLD") then pose_ = pose() end return end
    if n == "NAME_PLATE_UNIT_REMOVED" and plaque and C_NamePlate.GetNamePlateForUnit(u) == plaque then plaque, nature, f.but, f.o = nil, nil, 0, 0 f:Hide() return end
    if n == "QUEST_LOG_UPDATE" then if not prevu then prevu = true C_Timer.After(.3, B.Garde("objets", function() prevu = false regarde(true) end)) end return end
    regarde(n == "PLAYER_SOFT_INTERACT_CHANGED")
  end))
  C_Timer.NewTicker(.15, B.Garde("objets", function()
    -- Passage à la manette, puis retour : les réglages du jeu suivent.
    if B.manette and pose_ and not InCombatLockdown() then rend(true) pose_ = false elseif not B.manette and not pose_ then pose_ = pose() end
    if plaque then regarde() end
  end))
  B.Note("objets", "aura prête")
end }

-- Module coupé après un arrêt brutal du jeu : les réglages gardés sont rendus au démarrage suivant.
local r = CreateFrame("Frame") r:RegisterEvent("PLAYER_ENTERING_WORLD")
r:SetScript("OnEvent", B.Garde("objets", function() r:UnregisterAllEvents() if B.db and B.Eteint("objets") then rend() end end))
