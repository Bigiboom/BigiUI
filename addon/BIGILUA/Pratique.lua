local _, B = ...
-- Trois aides : la pause de la mana après un sort, une note sur un joueur, un bijou de vitesse porté à cheval.
local connu = B.Connu

-- Pause de la mana -------------------------------------------------------------------------
-- L'esprit ne rend plus de mana pendant les cinq secondes qui suivent un sort payé. Un trait se vide sous la barre du joueur.
local PAUSE = 5
B.modules[#B.modules + 1] = { "pause de la mana", function()
  if not B.cadreJoueur or UnitPowerType("player") ~= 0 and select(2, UnitClass("player")) ~= "DRUID" then return end
  local barre = B.cadreJoueur.energie
  local f = CreateFrame("Frame", nil, barre) f:SetPoint("BOTTOMLEFT", 0, -3) f:SetPoint("BOTTOMRIGHT", 0, -3) f:SetHeight(2) f:SetFrameLevel(barre:GetFrameLevel() + 3) f:Hide()
  local t = f:CreateTexture(nil, "OVERLAY") t:SetPoint("LEFT") t:SetHeight(2) t:SetColorTexture(1, 1, 1, .85)
  local fin = 0
  f:SetScript("OnUpdate", B.Garde("pause de la mana", function()
    local r = (fin - GetTime()) / PAUSE
    if r <= 0 or UnitPowerType("player") ~= 0 then f:Hide() return end
    t:SetWidth(math.max(1, (f:GetWidth() or 100) * r))
  end))
  local function paye(id)
    local ok, l = pcall(C_Spell.GetSpellPowerCost, id)
    if not ok or type(l) ~= "table" then return false end
    for _, x in ipairs(l) do if connu(x.type) and x.type == 0 and connu(x.cost) and x.cost > 0 then return true end end
    return false
  end
  local e = CreateFrame("Frame")
  e:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
  e:SetScript("OnEvent", B.Garde("pause de la mana", function(_, _, _, _, id)
    if UnitPowerType("player") ~= 0 or not connu(id) or not id or not paye(id) then return end
    fin = GetTime() + PAUSE f:Show()
  end))
  B.pauseMana = f
end }

-- Notes sur les joueurs ----------------------------------------------------------------------
-- Rangées pour tous les personnages du compte, jamais envoyées.
local function notes() local d = BIGILUA_DB if type(d.notes) ~= "table" then d.notes = {} end return d.notes end
local function cle(nom, suite)
  if not connu(nom) or type(nom) ~= "string" or nom == "" or nom:find("|", 1, true) or issecretvalue(suite) then return end
  return (suite and suite ~= "" and nom .. "-" .. suite or nom):gsub("[%s%-]+", "-"):lower()
end
function B.CleNote(u) if UnitIsPlayer(u) then return cle(UnitName(u)) end end
function B.Note_(k) local n = k and notes()[k] return type(n) == "table" and type(n.t) == "string" and n or nil end
function B.PoseNote(k, nom, texte)
  texte = (texte or ""):gsub("|", "/"):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  notes()[k] = texte ~= "" and { nom = nom, t = texte, d = time() } or nil
end
B.modules[#B.modules + 1] = { "notes sur les joueurs", function()
  local f, k, nom
  local function cadre()
    if f then return end
    f = B.Fen({ cle = "note", titre = "Note", l = 460, h = 150, y = 60, maj = function() end })
    local dos = CreateFrame("Frame", nil, f) dos:SetPoint("TOPLEFT", -34, 26) dos:SetPoint("BOTTOMRIGHT", 34, -30) dos:SetFrameLevel(math.max(1, f:GetFrameLevel() - 1)) dos:EnableMouse(true)
    B.Carte(dos, 14, .03, .045, .062, .96) B.Bord(dos, 14, 1, 1, 1, .1)
    f.dit = B.Texte(f, 15, "LEFT") f.dit:SetPoint("TOPLEFT", 1, -48) f.dit:SetTextColor(.7, .78, .83)
    f.e = B.Champ(f, 456, "Bon soigneur, à réinviter…", 120) f.e:SetPoint("TOPLEFT", 0, -72)
    local function garde() B.PoseNote(k, nom, f.e:GetText()) f.temoin:Hide() end
    f.e:SetScript("OnEnterPressed", garde)
    f.e:SetScript("OnEscapePressed", function() f.temoin:Hide() end)
    f.oui = B.Bouton(f, 130, 32, "Enregistrer", garde, true) f.oui:SetPoint("BOTTOMRIGHT", 0, 0)
    -- Un combat commence : le clavier revient au personnage, le texte reste.
    f.e:RegisterEvent("PLAYER_REGEN_DISABLED") f.e:HookScript("OnEvent", function() f.e:ClearFocus() end)
    f.non = B.Bouton(f, 110, 32, "Effacer", function() f.e:SetText("") garde() end) f.non:SetPoint("BOTTOMRIGHT", -146, 0)
  end
  function B.EcrisNote(k_, nom_)
    if not k_ or InCombatLockdown() then return end
    cadre() k, nom = k_, nom_
    f.dit:SetText(nom_) f.temoin:Show()
    local n = B.Note_(k) f.e:SetText(n and n.t or "") f.e:SetFocus() f.non:SetShown(n ~= nil)
  end
  if Menu and Menu.ModifyMenu then
    for _, m in ipairs({ "PLAYER", "PARTY", "RAID_PLAYER", "RAID", "FRIEND", "ENEMY_PLAYER", "TARGET", "COMMUNITIES_GUILD_MEMBER", "COMMUNITIES_WOW_MEMBER" }) do
      Menu.ModifyMenu("MENU_UNIT_" .. m, B.Garde("notes, menu", function(_, racine, d)
        if not d or InCombatLockdown() then return end
        local q, n
        if d.unit and connu(d.unit) and UnitExists(d.unit) then if UnitIsPlayer(d.unit) and not UnitIsUnit(d.unit, "player") then q, n = B.CleNote(d.unit), UnitName(d.unit) end
        elseif d.name then q, n = cle(d.name, d.surname or d.server), d.name end
        if not q or not connu(n) then return end
        racine:CreateDivider()
        racine:CreateButton(B.Note_(q) and "Modifier la note" or "Ajouter une note", function() B.EcrisNote(q, n) end)
      end))
    end
  end
  if TooltipDataProcessor and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(t)
      if t ~= GameTooltip or not next(notes()) then return end
      local ok, _, u = pcall(t.GetUnit, t)
      if not ok or not connu(u) or not u then return end
      local ok2, q = pcall(B.CleNote, u)
      local n = ok2 and B.Note_(q)
      if n then t:AddLine("Note : " .. n.t, B.OR[1], B.OR[2], B.OR[3], true) end
    end)
  end
end }

-- Bijou de vitesse ----------------------------------------------------------------------------
-- La carotte se porte à cheval et l'ancien bijou revient à pied. Éteint au départ : l'équipement appartient au joueur.
local VITESSE, PLACE = 11122, 14
B.modules[#B.modules + 1] = { "bijou de monture", function()
  local d = BIGILUA_DB
  if type(d.bijou) ~= "table" then d.bijou = {} end
  local moi = B.CleProfil()
  local function porte(i) local id = GetInventoryItemID("player", i) return connu(id) and id or nil end
  local function aCheval() return IsMounted() and not UnitOnTaxi("player") and not (UnitInBattleground and UnitInBattleground("player")) end
  local attend, rendu, essais, maj = false, false, 0, nil
  -- Dix essais, puis le prochain évènement prend le relais : jamais une demande sans fin.
  -- Un long vol ne compte pas.
  local function plusTard()
    if attend or essais >= 10 then return end
    attend, essais = true, essais + (UnitOnTaxi("player") and 0 or 1)
    C_Timer.After(2, B.Garde("bijou de monture", function() attend = false maj() end))
  end
  function maj()
    if InCombatLockdown() or UnitIsDeadOrGhost("player") then return end
    local avant = d.bijou[moi]
    if CursorHasItem and CursorHasItem() or UnitOnTaxi("player") then if avant then plusTard() end return end
    if B.db.bijouMonture and aCheval() then
      -- Bijou déjà rendu, puis nouvelle monture avant le contrôle : on repart de zéro.
      if avant and rendu and porte(PLACE) ~= VITESSE then avant, d.bijou[moi] = nil, nil end
      if avant then rendu = false return end
      if porte(13) == VITESSE or porte(14) == VITESSE or C_Item.GetItemCount(VITESSE) < 1 then return end
      local lien = GetInventoryItemLink("player", PLACE)
      if not lien then return end
      d.bijou[moi], rendu = lien, false
      C_Item.EquipItemByName(VITESSE, PLACE)
    elseif avant and not aCheval() then
      -- Remis seulement si la carotte est toujours là : un autre bijou, c'est le joueur qui l'a choisi.
      -- Le jeu refuse l'échange pendant une incantation ou un étourdissement : le souvenir reste tant qu'il n'est pas fait.
      if porte(PLACE) ~= VITESSE or GetInventoryItemLink("player", 13) == avant or C_Item.GetItemCount(avant) < 1 and essais > 3 then d.bijou[moi], rendu = nil, false return end
      if not (UnitCastingInfo("player") or UnitChannelInfo("player")) and C_Item.GetItemCount(avant) > 0 then rendu = true C_Item.EquipItemByName(avant, PLACE) end
      plusTard()
    end
  end
  B.BijouMaj = maj
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_UNGHOST", "PLAYER_ALIVE" }) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde("bijou de monture", function() essais = 0 C_Timer.After(.3, B.Garde("bijou de monture", maj)) end))
end }
