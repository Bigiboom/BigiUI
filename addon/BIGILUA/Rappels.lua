local _, B = ...
-- Rappels : hors combat, l'amélioration ou le poison qui manque s'affiche. Un clic le relance.
-- En combat, le jeu cache les effets aux addons : la ligne disparaît d'elle-même.
local connu = B.Connu
-- Par classe : des familles de sorts équivalents. Un seul actif suffit. Le dernier utilisé est proposé.
-- « mien » : l'aura d'un coéquipier ne remplace pas la sienne.
local FAMILLES = {
  MAGE = { { 1459, 23028 }, { 6117, 7302, 168 } },
  PRIEST = { { 1243, 21562 }, { 588 }, { 14752, 27681 } },
  DRUID = { { 1126, 21849 }, { 467 } },
  WARLOCK = { { 706, 687 } },
  SHAMAN = { { 324 }, { arme = true, 8232, 8024, 8033, 8017 } },
  PALADIN = { { 19740, 19742, 20217, 19977, 20911, 1038, 25782, 25894, 25898, 25895, 25890, 25899 }, { mien = true, 465, 7294, 19746, 19876, 19888, 19891, 20218 } },
  HUNTER = { { mien = true, 13165, 13163, 13161, 5118, 13159, 20043 } },
  ROGUE = { { arme = true, poisons = { 20844, 8985, 8984, 2893, 2892, 8928, 8927, 8926, 6950, 6949, 6947, 10922, 10921, 10920, 10918, 3776, 3775, 9186, 6951, 5237 } } },
}
local COTE, ECART, N = 34, 10, 4

B.modules[#B.modules + 1] = { "rappels", function()
  local _, classe = UnitClass("player")
  local familles = FAMILLES[classe] or {}
  local r = B.Racine("BIGILUARappels", nil, "rappels")
  B.Poignee("rappels", "Rappels", r, "CENTER", 0, -205, 200, 52)
  local d = BIGILUA_DB
  if type(d.rappels) ~= "table" then d.rappels = {} end
  local cle = B.CleProfil()
  if type(d.rappels[cle]) ~= "table" then d.rappels[cle] = {} end
  local memoire = d.rappels[cle]
  -- Le cadre protégé se cache seul en combat, sans l'addon.
  local s = CreateFrame("Frame", "BIGILUARappelsZone", r, "SecureHandlerStateTemplate")
  s:SetSize(200, 52) s:SetPoint("CENTER", 0, -205)
  RegisterStateDriver(s, "visibility", "[combat][vehicleui][petbattle] hide; show")
  local boutons = {}
  for i = 1, N do
    local b = CreateFrame("Button", "BIGILUARappel" .. i, s, "SecureActionButtonTemplate")
    b:SetSize(COTE, COTE) b:RegisterForClicks("AnyUp") b:SetAttribute("useOnKeyDown", false) b:SetAttribute("unit", "player")
    b.halo = B.Lumiere(b, "lueur", COTE * 2.2, COTE * 2.2, B.OR, .5, "BACKGROUND") b.halo:SetPoint("CENTER")
    b.i = b:CreateTexture(nil, "ARTWORK") b.i:SetAllPoints() b.i:SetTexCoord(.08, .92, .08, .92)
    B.Bord(b, 6, 1, 1, 1, .35)
    b.t = B.Texte(b, 13, "CENTER") b.t:SetPoint("TOP", b, "BOTTOM", 0, -3) b.t:SetTextColor(B.OR[1], B.OR[2], B.OR[3])
    b:SetScript("OnEnter", function() if b.quoi then GameTooltip:SetOwner(b, "ANCHOR_TOP") GameTooltip:SetText(b.quoi, 1, 1, 1) GameTooltip:AddLine(b.aide, .8, .86, .9, true) GameTooltip:Show() end end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide() boutons[i] = b
  end
  local noms = {}
  local function nom(id) local n = noms[id] if not n then n = C_Spell.GetSpellName(id) or nil noms[id] = n end return n end
  -- Un nom ne répond que si le sort est dans le grimoire.
  local function su(n) local i = n and C_Spell.GetSpellInfo(n) return i and connu(i.spellID) and i.spellID or nil end
  local function actif(n, mien)
    local a = C_UnitAuras.GetAuraDataBySpellName("player", n, mien and "HELPFUL|PLAYER" or "HELPFUL")
    if not a then return end
    if not connu(a.expirationTime) or a.expirationTime == 0 then return math.huge end
    return a.expirationTime - GetTime()
  end
  local function etat(k, x)
    if x.arme then
      local v, reste = B.Enduit(16)
      local v2, reste2 = B.Enduit(17)
      if v == nil or v2 == nil then return end
      -- Une canne, un outil ou des mains vides ne reçoivent pas de poison.
      local function lame(i) local id = GetInventoryItemID("player", i) if not connu(id) or not id or B.EstCanne(id) then return false end local _, _, _, _, _, c = C_Item.GetItemInfoInstant(id) return c == 2 end
      local main = lame(16) and not (v and reste > B.db.rappelAvant * 60) and 16 or lame(17) and x.poisons and not (v2 and reste2 > B.db.rappelAvant * 60) and 17
      if not main then return end
      if x.poisons then
        local prefere
        for _, id in ipairs(x.poisons) do local n = C_Item.GetItemCount(id) if connu(n) and n > 0 and (not prefere or memoire[k .. ":" .. main] == id) then prefere = id end end
        if prefere then return { objet = prefere, main = main, image = C_Item.GetItemIconByID(prefere), quoi = C_Item.GetItemNameByID(prefere) or "Poison", bientot = main == 16 and v or main == 17 and v2 } end
        return
      end
    else
      for _, id in ipairs(x) do
        local n = nom(id)
        local reste = n and actif(n, x.mien)
        if reste then if su(n) then memoire[k] = id end if reste > B.db.rappelAvant * 60 then return end x.bientot = true break end
        x.bientot = nil
      end
    end
    local choix = memoire[k] and su(nom(memoire[k])) and memoire[k]
    if not choix then for _, id in ipairs(x) do if su(nom(id)) then choix = id break end end end
    if not choix then return end
    return { sort = nom(choix), image = C_Spell.GetSpellTexture(nom(choix)), quoi = nom(choix), bientot = x.bientot }
  end
  -- Vie ou mana basse après un combat : le meilleur repas des sacs, tant que rien n'est déjà consommé.
  local REPAS = { vie = 433, mana = 430 }
  local stock, bas = nil, {}
  local function part(quoi)
    local a, b
    if quoi == "vie" then a, b = UnitHealth("player"), UnitHealthMax("player")
    else
      if UnitPowerType("player") ~= 0 then return 1 end
      a, b = UnitPower("player", 0), UnitPowerMax("player", 0)
    end
    return connu(a) and connu(b) and b > 0 and a / b or 1
  end
  local function repas(l)
    if B.db.rappelRepas <= 0 or IsMounted() or UnitOnTaxi("player") or UnitIsDeadOrGhost("player") or UnitInVehicle("player") or B.Occupe() then return end
    for _, quoi in ipairs({ "vie", "mana" }) do
      if #l < N and part(quoi) < B.db.rappelRepas and not actif(nom(REPAS[quoi]) or "") then
        if not stock then stock = {} for _, q in ipairs({ "vie", "mana" }) do local id, nb = B.Consommable(q) stock[q] = id and { id, nb } or false end end
        local x = stock[quoi]
        if x then l[#l + 1] = { objet = x[1], repas = true, image = C_Item.GetItemIconByID(x[1]), quoi = C_Item.GetItemNameByID(x[1]) or "", nb = x[2], aide = quoi == "vie" and "Un clic pour manger." or "Un clic pour boire." } end
      end
    end
  end
  local function calme()
    return not IsResting() and not IsMounted() and not UnitOnTaxi("player") and not UnitIsDeadOrGhost("player") and not UnitInVehicle("player") and not (IsStealthed and IsStealthed()) and not B.Occupe()
  end
  local sale = true
  -- Poison ou arme que le joueur vient de poser : c'est lui qui sera proposé la prochaine fois, main par main.
  local avant = {}
  local function pose(sort)
    for k, x in ipairs(familles) do if x.arme and connu(sort) and sort then
      if x.poisons then
        for _, id in ipairs(x.poisons) do
          local _, s_ = C_Item.GetItemSpell(id)
          if connu(s_) and s_ == sort then
            C_Timer.After(.4, B.Garde("rappels", function()
              for _, main in ipairs({ 16, 17 }) do local v, reste = B.Enduit(main) if v and reste > (avant[main] or 0) + 5 then memoire[k .. ":" .. main] = id end end
              sale = true
            end))
            return
          end
        end
      else local n = C_Spell.GetSpellName(sort) for _, id in ipairs(x) do if n and nom(id) == n then memoire[k] = id end end end
    end end
  end
  local function maj()
    sale = false
    if InCombatLockdown() then return end
    local l = {}
    repas(l)
    if calme() then for k, x in ipairs(familles) do local m = #l < N and etat(k, x) if m then l[#l + 1] = m end end end
    for i, b in ipairs(boutons) do
      local m = l[i]
      if m then
        if m.objet then b:SetAttribute("type", "item") b:SetAttribute("item", "item:" .. m.objet) b:SetAttribute("target-slot", m.main) b:SetAttribute("spell", nil)
        else b:SetAttribute("type", "spell") b:SetAttribute("spell", m.sort) b:SetAttribute("target-slot", nil) end
        b.i:SetTexture(m.image) b.quoi, b.aide = m.quoi, m.aide or m.bientot and "Bientôt fini. Un clic le relance." or "Absent. Un clic le lance."
        b.t:SetText(m.repas and tostring(m.nb or "") or m.bientot and "bientôt" or "")
        b:ClearAllPoints() b:SetPoint("CENTER", ((i - 1) - (#l - 1) / 2) * (COTE + ECART), 6)
      end
      b:SetShown(m ~= nil and m ~= false)
    end
    s.nb = #l
  end
  B.RappelsMaj = maj
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_UPDATE_RESTING", "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do pcall(e.RegisterEvent, e, n) end
  e:RegisterUnitEvent("UNIT_AURA", "player")
  if classe == "ROGUE" or classe == "SHAMAN" then e:RegisterUnitEvent("UNIT_SPELLCAST_START", "player") e:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player") end
  e:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
  e:RegisterUnitEvent("UNIT_HEALTH", "player")
  e:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
  e:SetScript("OnEvent", B.Garde("rappels", function(_, n, _, _, sort)
    if n == "UNIT_SPELLCAST_START" then for _, main in ipairs({ 16, 17 }) do local v, reste = B.Enduit(main) avant[main] = v and reste or 0 end return end
    if n == "UNIT_SPELLCAST_SUCCEEDED" then pose(sort) return end
    if n == "UNIT_HEALTH" or n == "UNIT_POWER_UPDATE" then
      -- Seul le passage du seuil compte, pas chaque point regagné.
      if InCombatLockdown() then return end
      local quoi = n == "UNIT_HEALTH" and "vie" or "mana"
      local v = part(quoi) < B.db.rappelRepas
      if v == bas[quoi] then return end
      bas[quoi] = v
    elseif n == "BAG_UPDATE_DELAYED" then stock = nil
    -- Rien n'est suivi pendant le combat : les seuils repartent de zéro.
    elseif n == "PLAYER_REGEN_ENABLED" then bas.vie, bas.mana = nil, nil end
    sale = true
  end))
  local tic, t = 0, 0
  s:SetScript("OnUpdate", B.Garde("rappels, image", function(_, dt)
    tic = tic + dt
    if sale and tic > .5 or tic > 10 then tic = 0 maj() end
    if (s.nb or 0) == 0 then return end
    t = t + dt
    local p = .3 + .25 * (B.db.anims and math.sin(t * 2.6) or 0)
    for i = 1, s.nb do boutons[i].halo:SetAlpha(p * math.min(1, B.LUEUR or 1)) end
  end))
end }

-- Barres -------------------------------------------------------------------------------
-- Une copie des barres par spécialisation. Le jeu en vide parfois au changement de spécialisation : la copie les remet, sans toucher aux places occupées.
local DEBUT, FIN = 1, 120
local function groupe() local g = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetActiveSpecGroup() return connu(g) and g or 1 end
local function lieu()
  local d = BIGILUA_DB
  if type(d.barres) ~= "table" then d.barres = {} end
  local k = B.CleProfil()
  if type(d.barres[k]) ~= "table" then d.barres[k] = {} end
  return d.barres[k]
end
local function lisBarres()
  local l, n = {}, 0
  for s = DEBUT, FIN do
    local genre, id = GetActionInfo(s)
    if connu(genre) and genre and connu(id) and id then
      -- Une macro se retrouve par son nom : son numéro change quand une autre est supprimée.
      if genre == "macro" then id = GetActionText and GetActionText(s) or GetMacroInfo and GetMacroInfo(id) end
      if (genre == "spell" or genre == "item" or genre == "macro") and connu(id) and id then l[s] = { genre, id } n = n + 1 end
    end
  end
  return l, n
end
-- Places de la copie qui sont vides aujourd'hui et dont l'action existe encore.
local function manques(c)
  local l = {}
  for s, x in pairs(c.l or {}) do
    if not GetActionInfo(s) and (x[1] ~= "spell" or C_Spell.GetSpellInfo(C_Spell.GetSpellName(x[2]) or "")) and (x[1] ~= "macro" or GetMacroIndexByName and GetMacroIndexByName(x[2]) > 0) then l[#l + 1] = s end
  end
  table.sort(l)
  return l
end
function B.BarresCopie()
  local l, n = lisBarres()
  if n == 0 then return false end
  lieu()[groupe()] = { l = l, n = n, t = time() }
  return n
end
function B.BarresManques() local c = lieu()[groupe()] return c and #manques(c) or 0, c end
function B.BarresRemet()
  if InCombatLockdown() or GetCursorInfo() then return false end
  local c, n = lieu()[groupe()], 0
  if not c then return 0 end
  for _, s in ipairs(manques(c)) do
    local x = c.l[s]
    -- Le rang exact s'il est toujours connu : un rang bas est souvent gardé exprès.
    if x[1] == "spell" then C_Spell.PickupSpell(C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(x[2]) and x[2] or C_Spell.GetSpellInfo(C_Spell.GetSpellName(x[2])).spellID)
    elseif x[1] == "item" then C_Item.PickupItem(x[2])
    elseif GetMacroIndexByName and GetMacroIndexByName(x[2]) > 0 then PickupMacro(x[2]) end
    if GetCursorInfo() then PlaceAction(s) ClearCursor() n = n + 1 end
  end
  return n
end
B.modules[#B.modules + 1] = { "barres gardées", function()
  local r = B.Racine("BIGILUABarresGardees", nil, "barres")
  local f = CreateFrame("Frame", nil, r) f:SetSize(430, 62) f:SetPoint("TOP", 0, -190) f:SetFrameStrata("DIALOG") f:Hide()
  B.Poignee("barres", "Barres à remettre", r, "TOP", 0, -190, 430, 62)
  B.Fond(f, .8)
  f.t = B.Texte(f, 17, "LEFT") f.t:SetPoint("TOPLEFT", 6, -4) f.t:SetSize(230, 54) f.t:SetWordWrap(true) f.t:SetJustifyV("MIDDLE")
  local stable = 0 -- moment à partir duquel les barres peuvent être copiées
  local demande = false -- question sans réponse : la copie reste intacte jusque-là
  local function ferme() f:Hide() end
  local oui = B.Bouton(f, 96, 32, "Remettre", function()
    local n = B.BarresRemet()
    if not n then return end
    demande = false ferme() stable = GetTime() + 5
    if B.Avis then B.Avis(n .. (n > 1 and " actions remises" or " action remise") .. " sur les barres") end
  end, true) oui:SetPoint("RIGHT", -86, 0)
  -- Refus : les barres actuelles deviennent la copie, la question ne revient pas.
  local non = B.Bouton(f, 76, 32, "Laisser", function() demande = false ferme() B.BarresCopie() end) non:SetPoint("RIGHT", -4, 0)
  local function verifie()
    if InCombatLockdown() then demande = true return end
    local n = B.BarresManques()
    demande = n >= 4
    if demande then f.t:SetText(n .. " actions ont disparu des barres.") f:Show() else ferme() end
  end
  B.BarresVerifie = verifie
  local spe = groupe()
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "ACTIONBAR_SLOT_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do pcall(e.RegisterEvent, e, n) end
  local prevu
  e:SetScript("OnEvent", B.Garde("barres gardées", function(_, n)
    if n == "PLAYER_REGEN_DISABLED" then ferme() return end
    if n == "PLAYER_REGEN_ENABLED" then if demande then C_Timer.After(1, B.Garde("barres gardées", verifie)) end return end
    if n ~= "ACTIONBAR_SLOT_CHANGED" then
      local g = groupe()
      if n == "PLAYER_ENTERING_WORLD" or g ~= spe then spe = g stable = GetTime() + 8 C_Timer.After(4, B.Garde("barres gardées", verifie)) end
      return
    end
    -- Un changement du joueur, barres stables : la copie suit, quelques secondes plus tard.
    if GetTime() < stable or demande or prevu then return end
    prevu = true
    C_Timer.After(3, B.Garde("barres gardées", function() prevu = false if GetTime() > stable and not demande and not InCombatLockdown() and groupe() == spe then B.BarresCopie() end end))
  end))
  C_Timer.After(20, B.Garde("barres gardées", function() if not lieu()[groupe()] and not InCombatLockdown() then B.BarresCopie() end end))
end }
