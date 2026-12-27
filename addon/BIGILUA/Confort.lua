local _, B = ...
-- Petites aides : rangs de sorts à jour sur les barres, durée des vols, munitions, appels dans la barre des tâches.
local connu = B.Connu
local function ecoute(l, nom, f)
  local e = CreateFrame("Frame")
  for _, n in ipairs(l) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde(nom, f))
  return e
end
local function avis(s) if B.Avis then B.Avis(s) else UIErrorsFrame:AddMessage(s, 1, .82, .5) end end

-- Rangs ---------------------------------------------------------------------------
-- Un rang appris remplace le précédent partout où il est posé. Un rang plus bas gardé exprès, par un soigneur par exemple, ne bouge pas.
local function rangDe(id)
  local s = C_Spell.GetSpellSubtext(id)
  return connu(s) and type(s) == "string" and tonumber(s:match("%d+")) or nil
end
B.modules[#B.modules + 1] = { "rangs", function()
  local appris, prevu = {}, false
  local pose
  local function demande() if not prevu and next(appris) then prevu = true C_Timer.After(1, B.Garde("rangs", pose)) end end
  function pose()
    prevu = false
    if InCombatLockdown() or GetCursorInfo() then return end -- la fin du combat ou du geste relance
    local l = {}
    for id in pairs(appris) do l[#l + 1] = { id = id, nom = C_Spell.GetSpellName(id), rang = rangDe(id) } end
    -- Le texte du rang arrive parfois après le sort : quelques essais de plus.
    local suite = {}
    for _, n in ipairs(l) do if not n.rang and appris[n.id] < 5 then suite[n.id] = appris[n.id] + 1 if C_Spell.RequestLoadSpellData then C_Spell.RequestLoadSpellData(n.id) end end end
    appris = suite
    table.sort(l, function(a, b) return (a.rang or 0) < (b.rang or 0) end)
    local faits, dernier = {}, nil
    for _, n in ipairs(l) do
      if n.nom and n.rang and n.rang > 1 then
        for _, b in ipairs(B.BARRES) do
          for s = b[2], b[2] + 11 do
            local t, id = GetActionInfo(s)
            if t == "spell" and id and id ~= n.id and C_Spell.GetSpellName(id) == n.nom and rangDe(id) == n.rang - 1 then
              C_Spell.PickupSpell(n.id)
              if GetCursorInfo() then PlaceAction(s) ClearCursor() faits[n.nom], dernier = n.rang, n.nom end
            end
          end
        end
      end
    end
    local n = 0
    for _ in pairs(faits) do n = n + 1 end
    if n == 1 then avis(dernier .. " passe au rang " .. faits[dernier] .. " sur les barres")
    elseif n > 1 then avis(n .. " sorts passent au nouveau rang sur les barres") end
    demande()
  end
  ecoute({ "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_REGEN_ENABLED", "CURSOR_CHANGED" }, "rangs", function(_, n, id)
    if n == "LEARNED_SPELL_IN_SKILL_LINE" and connu(id) then appris[id] = 0 end
    demande()
  end)
end }
-- Sorts du maître de classe pas encore appris, dans l'ordre des niveaux. Le client ne les liste pas : ils viennent de Sorts.lua.
-- Un sort issu d'un talent n'est proposé que si ce talent est pris. Les arbres du jeu font foi.
local function talentsPris()
  local t = {}
  local config = C_SpecializationInfo.GetCombatConfigIDForSpecGroup and C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup() or 1)
  local i = config and C_Traits.GetConfigInfo(config)
  for _, arbre in ipairs(i and i.treeIDs or {}) do for _, n in ipairs(C_Traits.GetTreeNodes(arbre)) do
    local o = C_Traits.GetNodeInfo(config, n)
    for _, q in ipairs(o and o.entryIDs or {}) do
      local x = C_Traits.GetEntryInfo(config, q)
      local d = x and x.definitionID and C_Traits.GetDefinitionInfo(x.definitionID)
      local nom = d and d.spellID and C_Spell.GetSpellName(d.spellID)
      if nom then t[nom] = t[nom] or (o.currentRank or 0) > 0 end
    end
  end end
  return t
end
function B.SortsAVenir()
  local l, liste = {}, B.SORTS and B.SORTS[select(2, UnitClass("player"))]
  local su = C_SpellBook.IsSpellKnown or IsPlayerSpell
  if not liste or not su then return l end
  local ok, pris = pcall(talentsPris)
  if not ok then pris = {} end
  local horde = UnitFactionGroup("player") == "Horde"
  for id, niveau, k in liste:gmatch("(%d+),(%d+),(%w*)") do
    id = tonumber(id)
    if not (k == "a" and horde or k == "h" and not horde) and not su(id) and (not tonumber(k) or su(tonumber(k))) and (not C_Spell.DoesSpellExist or C_Spell.DoesSpellExist(id)) then
      local nom = C_Spell.GetSpellName(id)
      if nom and pris[nom] ~= false then l[#l + 1] = { id = id, niveau = tonumber(niveau), nom = nom } end
    end
  end
  return l
end
-- Nombre de sorts à acheter à ce niveau précis.
function B.SortsDuNiveau(niveau)
  local n = 0
  for _, s in ipairs(B.SortsAVenir()) do if s.niveau == niveau then n = n + 1 end end
  return n
end

-- Vols ----------------------------------------------------------------------------------
-- La durée d'un trajet s'apprend au premier vol, puis s'affiche aux suivants. Aller et retour prennent presque le même temps.
local function duree(s) s = math.max(0, math.ceil(s)) return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
B.modules[#B.modules + 1] = { "durée des vols", function()
  if not TakeTaxiNode or not UnitOnTaxi then return end
  local d = BIGILUA_DB
  if type(d.vols) ~= "table" then d.vols = {} end
  local r = B.Racine("BIGILUATrajet", nil, "trajet")
  B.Poignee("trajet", "Durée du vol", r, "BOTTOM", 0, 250, 260, 40)
  local f = CreateFrame("Frame", nil, r) f:SetSize(260, 40) f:SetPoint("BOTTOM", 0, 250) f:Hide()
  B.trajet = f
  B.Fond(f, .5)
  f.nom = B.Texte(f, 17, "LEFT") f.nom:SetPoint("TOPLEFT", 4, -2) f.nom:SetSize(190, 21) f.nom:SetWordWrap(false)
  f.temps = B.Texte(f, 18, "RIGHT", "SemiBold") f.temps:SetPoint("TOPRIGHT", -4, -2)
  f.b = B.BarreRonde(f, B.GLACE, 3, 30) f.b:SetPoint("BOTTOM", 0, 4) f.b:SetSize(252, 7)
  local vol
  -- Le chronomètre vit hors de l'interface : la cacher pendant un vol ne l'arrête pas.
  local h = CreateFrame("Frame") h:Hide()
  local function court(s) return (s:match("^(.-), ") or s) end
  hooksecurefunc("TakeTaxiNode", function(i)
    local ici
    for k = 1, NumTaxiNodes() do if TaxiNodeGetType(k) == "CURRENT" then ici = TaxiNodeName(k) end end
    local la = TaxiNodeName(i)
    if not connu(ici) or not connu(la) then return end
    local sur, retour = d.vols[ici .. "|" .. la], d.vols[la .. "|" .. ici]
    vol = { cle = ici .. "|" .. la, nom = court(la), total = sur or retour, environ = not sur and retour ~= nil, demande = GetTime() }
    f.o = 0 f:SetAlpha(0) f:Show() h:Show()
  end)
  -- Se poser avant la fin : ce trajet ne donne pas une durée juste.
  if TaxiRequestEarlyLanding then hooksecurefunc("TaxiRequestEarlyLanding", function() if vol then vol.ecourte = true end end) end
  h:SetScript("OnUpdate", B.Garde("durée du vol", function(_, dt)
    if not vol then f:Hide() h:Hide() return end
    local t, en_vol = GetTime(), UnitOnTaxi("player")
    if not vol.debut then
      if en_vol then vol.debut = t elseif t - vol.demande > 12 then vol = nil f:Hide() h:Hide() end
      return
    end
    local e = t - vol.debut
    if not en_vol then
      if not vol.ecourte and e > 5 then d.vols[vol.cle] = math.floor(e + .5) end
      if not vol.ecourte and FlashClientIcon then FlashClientIcon(true) end
      vol = nil f:Hide() h:Hide()
      return
    end
    f.o = B.Vers(f.o, B.Occupe() and 0 or 1, dt, 6) f:SetAlpha(f.o)
    f.nom:SetText("Vers " .. vol.nom)
    if vol.total then
      f.temps:SetText((vol.environ and "environ " or "") .. duree(vol.total - e))
      f.b:SetMinMaxValues(0, vol.total) f.b:SetValue(math.min(e, vol.total))
    else f.temps:SetText(duree(e)) f.b:SetMinMaxValues(0, 1) f.b:SetValue(0) end
  end))
end }

-- Munitions --------------------------------------------------------------------------------
B.modules[#B.modules + 1] = { "munitions", function()
  local _, classe = UnitClass("player")
  if classe ~= "HUNTER" then return end
  local palier = math.huge
  ecoute({ "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD" }, "munitions", function()
    if not GetInventoryItemID("player", INVSLOT_AMMO or 0) then return end
    local n = GetInventoryItemCount("player", INVSLOT_AMMO or 0)
    if not connu(n) then return end
    -- Un rachat, même petit, réarme les avis.
    if n > 250 then palier = math.huge return elseif n > 100 and palier == 50 then palier = 200 end
    for _, p in ipairs({ 50, 200 }) do
      if n <= p then
        if palier > p then palier = p avis("Plus que " .. n .. " munitions") end
        return
      end
    end
  end)
end }

-- Barre des tâches ----------------------------------------------------------------------------
-- Une invocation, une résurrection ou un champ de bataille expire vite : l'icône du jeu clignote quand sa fenêtre n'est pas devant.
B.modules[#B.modules + 1] = { "appels", function()
  if not FlashClientIcon then return end
  ecoute({ "CONFIRM_SUMMON", "RESURRECT_REQUEST", "PARTY_INVITE_REQUEST", "UPDATE_BATTLEFIELD_STATUS" }, "appels", function(_, n, i)
    if n == "UPDATE_BATTLEFIELD_STATUS" and not (connu(i) and GetBattlefieldStatus and GetBattlefieldStatus(i) == "confirm") then return end
    FlashClientIcon()
  end)
end }
