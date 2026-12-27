local _, B = ...
-- Pêche : une seule touche lance, ferre, pose l'appât. Elle n'agit qu'avec une canne en main, et reprend son rôle habituel ensuite.
-- Le jeu ne dit pas aux addons quand le poisson mord : la touche se presse au bruit de l'eau, que le module fait ressortir.
local connu = B.Connu
local APPATS = { { 6533, 100 }, { 6532, 100 }, { 7307, 100 }, { 6811, 50 }, { 6530, 50 }, { 6529, 1 } } -- du plus fort au plus faible, avec le rang de pêche demandé
-- Le bruitage monte à partir du volume choisi par le joueur : jamais d'un coup au maximum.
local SONS = { Sound_EnableSFX = 1, Sound_SFXVolume = function(v) return math.max(v, math.min(1, math.max(.1, v) * B.db.pecheForce)) end, Sound_MusicVolume = 0, Sound_AmbienceVolume = 0, Sound_DialogVolume = function(v) return v * .5 end }
-- Le bouchon tombe plus loin que les objets à ramasser : la portée de la touche d'interaction s'allonge.
local GESTES = { SoftTargetInteract = 3, SoftTargetInteractRange = 30, SoftTargetInteractArc = 2, autoLootDefault = 1 }
local function lit(k) local ok, v = pcall(C_CVar.GetCVar, k) return ok and v or nil end

local function pose(l)
  local d = BIGILUA_DB
  if type(d.pecheReglages) ~= "table" then d.pecheReglages = {} end
  for k, v in pairs(l) do
    local a = tonumber(lit(k))
    if a and not d.pecheReglages[k] then
      if type(v) == "function" then v = math.floor(v(a) * 100 + .5) / 100 end
      -- Valeur d'origine, puis valeur posée : la seconde sert à reconnaître un changement du joueur.
      if math.abs(a - v) > .005 then 
        pcall(C_CVar.SetCVar, k, tostring(v))
        -- Refusé par le jeu en combat : rien n'est noté, la fin du combat le reposera.
        local mis = tonumber(lit(k))
        if mis and math.abs(mis - v) < .01 then d.pecheReglages[k] = { a, v } end
      end
    end
  end
end
-- Rend les réglages d'origine. Une valeur changée entre-temps par le joueur lui appartient.
local function rend(l)
  local d = BIGILUA_DB
  if type(d) ~= "table" or type(d.pecheReglages) ~= "table" then return end
  local function encore(k, x) local v = tonumber(lit(k)) return v and math.abs(v - x[2]) < .005 end
  for k in pairs(l) do
    local x = d.pecheReglages[k]
    if type(x) ~= "table" or type(x[1]) ~= "number" or type(x[2]) ~= "number" then d.pecheReglages[k] = nil
    elseif not (GESTES[k] and InCombatLockdown()) then
      if encore(k, x) then pcall(C_CVar.SetCVar, k, tostring(x[1])) end
      -- Refusé par le jeu : gardé pour la prochaine fois.
      if not encore(k, x) then d.pecheReglages[k] = nil end
    end
  end
  if not next(d.pecheReglages) then d.pecheReglages = nil end
end
function B.PecheRend() rend(SONS) rend(GESTES) end
-- Jeu fermé brutalement pendant la pêche : les réglages de l'addon ne sont alors pas enregistrés, mais le son du jeu peut l'être.
-- Une copie des volumes, prise à chaque sortie normale, permet de reconnaître ce cas à la connexion : musique et ambiance coupées, voix à moitié.
local VOLUMES = { "Sound_MusicVolume", "Sound_AmbienceVolume", "Sound_DialogVolume", "Sound_SFXVolume", "Sound_EnableSFX" }
local ALLONGE = { "SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc", "autoLootDefault" }
local function copieSons()
  local c, g = {}, {}
  for _, k in ipairs(VOLUMES) do c[k] = tonumber(lit(k)) end
  for _, k in ipairs(ALLONGE) do g[k] = tonumber(lit(k)) end
  BIGILUA_DB.pecheVolumes = c
  -- Ceux-ci peuvent différer d'un personnage à l'autre.
  if type(BIGILUA_DB.pecheGestes) ~= "table" then BIGILUA_DB.pecheGestes = {} end
  BIGILUA_DB.pecheGestes[B.CleProfil()] = g
end
local function repareSons()
  local function v(k) return tonumber(lit(k)) or -1 end
  local g = type(BIGILUA_DB.pecheGestes) == "table" and BIGILUA_DB.pecheGestes[B.CleProfil()]
  -- La portée allongée de la touche d'interaction, si elle ne l'était pas à la dernière sortie.
  if type(g) == "table" and type(g.SoftTargetInteractRange) == "number" and g.SoftTargetInteractRange ~= 30 and v("SoftTargetInteract") == 3 and v("SoftTargetInteractRange") == 30 and v("SoftTargetInteractArc") == 2 then
    for _, k in ipairs(ALLONGE) do if type(g[k]) == "number" then pcall(C_CVar.SetCVar, k, tostring(g[k])) end end
  end
  local c = BIGILUA_DB.pecheVolumes
  if type(c) ~= "table" then return end
  local m, a, d = tonumber(c.Sound_MusicVolume) or 0, tonumber(c.Sound_AmbienceVolume) or 0, tonumber(c.Sound_DialogVolume) or 0
  if m + a > .01 and d > .02 and v("Sound_MusicVolume") == 0 and v("Sound_AmbienceVolume") == 0 and math.abs(v("Sound_DialogVolume") - d / 2) < .011 then
    for _, k in ipairs(VOLUMES) do if type(c[k]) == "number" then pcall(C_CVar.SetCVar, k, tostring(c[k])) end end
  end
end
local depart = CreateFrame("Frame") depart:RegisterEvent("PLAYER_LOGIN") depart:RegisterEvent("PLAYER_LOGOUT")
depart:SetScript("OnEvent", B.Garde("pêche", function(_, n) B.PecheRend() if n == "PLAYER_LOGOUT" then copieSons() else repareSons() end end))

local function canne(id)
  if not connu(id) or not id then return false end
  local _, _, _, _, _, classe, genre = C_Item.GetItemInfoInstant(id)
  return classe == 2 and genre == 20
end
function B.EstCanne(id) return canne(id) end

B.modules[#B.modules + 1] = { "pêche", function()
  local SORT = C_Spell.GetSpellName(7620)
  if not SORT or not SetOverrideBinding then return end
  local r = B.Racine("BIGILUAPeche", nil, "peche")
  B.Poignee("peche", "Pêche", r, "BOTTOM", 0, 296, 300, 58)
  local f = CreateFrame("Frame", nil, r) f:SetSize(300, 58) f:SetPoint("BOTTOM", 0, 296) f:Hide()
  B.peche = f
  B.Fond(f, .5)
  f.nom = B.Texte(f, 17, "LEFT") f.nom:SetPoint("TOPLEFT", 4, -2)
  f.prises = B.Texte(f, 17, "RIGHT", "SemiBold") f.prises:SetPoint("TOPRIGHT", -4, -2)
  f.geste = B.Texte(f, 15, "LEFT") f.geste:SetPoint("BOTTOMLEFT", 4, 4) f.geste:SetTextColor(.78, .86, .9)
  f.appat = B.Texte(f, 14, "RIGHT") f.appat:SetPoint("BOTTOMRIGHT", -4, 5) f.appat:SetTextColor(B.OR[1], B.OR[2], B.OR[3])

  -- Le raccourci appartient à un cadre protégé : quand la canne quitte la main en plein combat, il rend lui-même la touche.
  local tete = CreateFrame("Frame", "BIGILUAPecheTete", UIParent, "SecureHandlerStateTemplate")
  tete:SetAttribute("_onstate-canne", "if newstate == 'non' then self:ClearBindings() end")
  local suivie
  local function suis()
    if suivie or InCombatLockdown() then return end
    local id = GetInventoryItemID("player", 16)
    local genre = connu(id) and id and select(3, C_Item.GetItemInfoInstant(id))
    if connu(genre) and genre and genre ~= "" then suivie = genre RegisterStateDriver(tete, "canne", "[worn:" .. genre .. "] oui; non") end
  end
  local bouton = CreateFrame("Button", "BIGILUAPecheTouche", UIParent, "SecureActionButtonTemplate")
  bouton:SetSize(1, 1) bouton:SetPoint("TOPLEFT", -10, 10) bouton:RegisterForClicks("AnyUp") bouton:SetAttribute("useOnKeyDown", false)
  local pret, bouchon, prises, dernier, arme = false, false, 0, -99, nil
  local armes = {}
  local function touche() return B.db.pecheTouche end
  local function nomTouche() local k = GetBindingText(touche()) return k and k ~= "" and k or touche() end
  local function appatEnMain() local v, reste = B.Enduit(16) return v and reste or nil end
  local function niveau()
    local p = { GetProfessions() }
    for k = 1, 8 do if p[k] then
      local _, _, rang, maxi, _, _, ligne, plus = GetProfessionInfo(p[k])
      if ligne == 356 then return rang, maxi, plus end
    end end
  end
  local refus, essai = {}, nil -- appâts que le jeu n'a pas acceptés, et celui qui vient d'être tenté
  local function appat()
    if not B.db.pecheAppat then return end
    local rang = niveau()
    for _, x in ipairs(APPATS) do
      local n = C_Item.GetItemCount(x[1])
      if connu(n) and n > 0 and not refus[x[1]] and (not connu(rang) or not rang or rang >= x[2]) then return x[1] end
    end
  end
  -- Ce que fera la prochaine pression. Interdit en combat : la fin du combat relance.
  local function arrange()
    if InCombatLockdown() then return end
    ClearOverrideBindings(tete)
    if not pret then return end
    if bouchon then arme = "ferrer" SetOverrideBinding(tete, true, touche(), "INTERACTTARGET") return end
    local a = not appatEnMain() and appat()
    if a then
      arme = "appat"
      bouton:SetAttribute("type", "item") bouton:SetAttribute("item", "item:" .. a) bouton:SetAttribute("target-slot", 16)
    else
      arme = "lancer"
      bouton:SetAttribute("type", "spell") bouton:SetAttribute("spell", SORT) bouton:SetAttribute("target-slot", nil)
    end
    SetOverrideBindingClick(tete, true, touche(), "BIGILUAPecheTouche", "LeftButton")
  end
  local MOTS = { lancer = "lancer la ligne", ferrer = "ferrer au bruit de l'eau", appat = "poser l'appât" }
  local function ecrit()
    if not pret then return end
    local rang, maxi, plus = niveau()
    f.nom:SetText("Pêche" .. (connu(rang) and rang and "   " .. rang .. (connu(plus) and plus and plus > 0 and " + " .. plus or "") .. " / " .. maxi or ""))
    f.prises:SetText(prises > 0 and prises .. (prises > 1 and " prises" or " prise") or "")
    -- En combat, la touche ne change plus : son annonce non plus.
    if not InCombatLockdown() then f.geste:SetText("|cffffffff" .. nomTouche() .. "|r   " .. (MOTS[arme] or "")) end
    local a = appatEnMain()
    f.appat:SetText(a and ("Appât " .. (a >= 60 and math.ceil(a / 60) .. " min" or math.ceil(a) .. " s")) or "")
  end
  local function range()
    local id = GetInventoryItemID("player", 16)
    local la = canne(id)
    if not la then
      -- Les armes tenues avant la canne reviennent à la même touche si un combat commence.
      if not InCombatLockdown() then armes[16], armes[17] = GetInventoryItemLink("player", 16), GetInventoryItemLink("player", 17) end
    end
    if la then suis() end
    if la == pret then if pret then if not InCombatLockdown() then pose(GESTES) end arrange() ecrit() end return end
    pret = la
    refus, essai = {}, nil
    if pret then prises = 0 pose(GESTES) if InCombatLockdown() then f.geste:SetText("") end f:Show() else bouchon = false f:Hide() B.PecheRend() end
    arrange() ecrit()
  end
  B.PecheMaj = function() arrange() ecrit() end
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "LOOT_OPENED", "PLAYER_LOGOUT", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "UPDATE_BINDINGS" }) do pcall(e.RegisterEvent, e, n) end
  for _, n in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_INVENTORY_CHANGED" }) do e:RegisterUnitEvent(n, "player") end
  e:SetScript("OnEvent", B.Garde("pêche", function(_, n, _, _, id)
    if n == "PLAYER_LOGOUT" then B.PecheRend() return end
    if n == "PLAYER_EQUIPMENT_CHANGED" or n == "PLAYER_ENTERING_WORLD" then range() return end
    if n == "PLAYER_REGEN_ENABLED" then range() if not pret then B.PecheRend() end return end
    if not pret then return end
    if n == "PLAYER_REGEN_DISABLED" then
      -- Dernier instant permis : la touche rend les armes. Le jeu autorise leur changement en combat, pas celui d'une armure.
      if InCombatLockdown() then return end
      ClearOverrideBindings(tete)
      if not B.db.pecheArmes or not armes[16] then f.geste:SetText("")
      else
        local m = "/equipslot 16 " .. (armes[16]:match("%[(.-)%]") or "") if armes[17] then m = m .. "\n/equipslot 17 " .. (armes[17]:match("%[(.-)%]") or "") end
        bouton:SetAttribute("type", "macro") bouton:SetAttribute("macrotext", m)
        SetOverrideBindingClick(tete, true, touche(), "BIGILUAPecheTouche", "LeftButton")
        f.geste:SetText("|cffffffff" .. nomTouche() .. "|r   |cffff8070reprendre les armes|r")
      end
      return
    end
    if n == "UNIT_SPELLCAST_CHANNEL_START" then
      if connu(id) and id and C_Spell.GetSpellName(id) == SORT then bouchon, dernier = true, GetTime() if B.db.pecheSon then pose(SONS) end arrange() ecrit() end
    elseif n == "UNIT_SPELLCAST_CHANNEL_STOP" then
      if bouchon then
        bouchon, dernier = false, GetTime() arrange() ecrit()
        -- Le son revient après une longue pause, canne toujours en main.
        C_Timer.After(25, B.Garde("pêche", function() if not bouchon and GetTime() - dernier > 24 then rend(SONS) end end))
      end
    elseif n == "LOOT_OPENED" then if IsFishingLoot and IsFishingLoot() then prises = prises + 1 ecrit() end
    elseif n ~= "UPDATE_BINDINGS" then arrange() ecrit() end
  end))
  local tic = 0
  f:SetScript("OnUpdate", B.Garde("pêche, image", function(_, dt)
    f.o = B.Vers(f.o or 0, B.Occupe() and 0 or 1, dt, 6) f:SetAlpha(f.o)
    tic = tic + dt if tic < 1 then return end
    tic = 0
    -- L'appât s'épuise sans prévenir : la touche propose alors le suivant.
    if not bouchon and arme == "lancer" and not appatEnMain() and appat() then arrange() end
    if not InCombatLockdown() then ecrit() end
  end))
  -- Appât refusé par le jeu : au bout de quelques secondes, le suivant est proposé, ou la ligne part sans.
  local echecs = {}
  bouton:HookScript("PostClick", function()
    if arme ~= "appat" or InCombatLockdown() then return end
    local id = tonumber((bouton:GetAttribute("item") or ""):match("%d+"))
    if not id or essai == id then return end
    essai = id
    C_Timer.After(8, B.Garde("pêche", function()
      if essai == id then essai = nil if appatEnMain() then echecs[id] = nil end if pret and not appatEnMain() then
        -- Un pas suffit à interrompre la pose : écarté au deuxième échec seulement.
        echecs[id] = (echecs[id] or 0) + 1
        if echecs[id] > 1 then echecs[id] = nil refus[id] = true end
        B.PecheMaj()
      end end
    end))
  end)
  C_Timer.After(1, B.Garde("pêche", range))
end }
