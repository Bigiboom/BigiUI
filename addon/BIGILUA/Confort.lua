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
-- Sorts que le maître de classe peut apprendre à ce niveau précis.
function B.SortsDuNiveau(niveau)
  local n = 0
  for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
    local k = C_SpellBook.GetSpellBookSkillLineInfo(i)
    if k and not k.isGuild and not k.shouldHide then
      for j = k.itemIndexOffset + 1, k.itemIndexOffset + k.numSpellBookItems do
        local s = C_SpellBook.GetSpellBookItemInfo(j, Enum.SpellBookSpellBank.Player)
        if s and s.itemType == Enum.SpellBookItemType.FutureSpell and C_SpellBook.GetSpellBookItemLevelLearned(j, Enum.SpellBookSpellBank.Player) == niveau then n = n + 1 end
      end
    end
  end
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
    if n > 400 then palier = math.huge return end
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
