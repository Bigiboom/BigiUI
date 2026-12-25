local _, B = ...
-- Outils : ensembles d'équipement, sorts au clic, créatures rares, contenants à ouvrir.
local connu = B.Connu
local function ecoute(l, nom, f)
  local e = CreateFrame("Frame")
  for _, n in ipairs(l) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde(nom, f))
  return e
end

-- Ensembles d'équipement ------------------------------------------------------------------------
-- Ce sont les ensembles du jeu : ils sont gardés par le serveur et restent sans BigiUI.
B.ModuleFenetre("ensembles", function()
  local S = C_EquipmentSet
  if not S or not S.GetEquipmentSetIDs then return end
  local f, vise, quoi
  local arme = 0
  local MAX = MAX_EQUIPMENT_SETS_PER_PLAYER or 10
  local function dit(s) if B.Avis then B.Avis(s) end end
  function B.Ensembles()
    local l = {}
    for _, id in ipairs(S.GetEquipmentSetIDs() or {}) do
      local nom, image, _, porte, nb, _, _, perdus = S.GetEquipmentSetInfo(id)
      if nom then l[#l + 1] = { id = id, nom = nom, image = image, porte = porte, nb = nb or 0, perdus = perdus or 0 } end
    end
    return l
  end
  function B.MetEnsemble(id)
    if InCombatLockdown() then dit("L'équipement se change hors combat.") return false end
    if UnitCastingInfo("player") or S.EquipmentSetContainsLockedItems(id) then dit("Impossible pour l'instant.") return false end
    if S.UseEquipmentSet(id) == false then dit("Le jeu a refusé l'échange.") return false end
    return true
  end
  -- La carotte portée à cheval n'est pas l'équipement choisi.
  local function carotte()
    local l = BIGILUA_DB.bijou
    if type(l) == "table" and l[B.CleProfil()] then dit("Le bijou de monture est porté : descendre de cheval d'abord.") return true end
  end
  function B.CreeEnsemble(nom)
    if carotte() then return false end
    nom = strtrim(nom or "")
    if nom == "" then dit("Un nom est nécessaire.") return false end
    if #B.Ensembles() >= MAX then dit("Le jeu garde " .. MAX .. " ensembles au maximum.") return false end
    for _, e in ipairs(B.Ensembles()) do if e.nom:lower() == nom:lower() then dit("Ce nom est déjà pris.") return false end end
    S.ClearIgnoredSlotsForSave()
    local image = GetInventoryItemTexture("player", 16) or GetInventoryItemTexture("player", 5)
    S.CreateEquipmentSet(nom, image and tostring(image) or nil)
    return true
  end
  local function maj(_, neuf)
    local l = B.Ensembles()
    f.liste_.Donne(l, neuf)
    f.vide:SetShown(#l == 0)
    f.compte_:SetText(#l .. " sur " .. MAX)
  end
  -- Remplacer et supprimer demandent un second clic, sur la même ligne.
  local function confirme(r, geste, texte, f_)
    if vise == r.donnee.id and quoi == geste then
      if B.Double() then return end
      vise, quoi = nil, nil
      f_(r.donnee.id)
    else
      vise, quoi = r.donnee.id, geste
      B.Arme() dit(texte)
      arme = arme + 1
      local n = arme
      C_Timer.After(5, B.Garde("ensembles", function() if n == arme and vise then vise, quoi = nil, nil if f.temoin:IsShown() then maj() end end end))
    end
    maj()
  end
  f = B.Fen({ cle = "ensembles", titre = "Ensembles", l = 720, h = 560, y = 20, maj = B.Garde("ensembles", maj), ouvre = function() vise, quoi = nil, nil end,
    evs = { "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED" } })
  local dos = CreateFrame("Frame", nil, f) dos:SetPoint("TOPLEFT", -34, 26) dos:SetPoint("BOTTOMRIGHT", 34, -30) dos:SetFrameLevel(math.max(1, f:GetFrameLevel() - 1)) dos:EnableMouse(true)
  local om = dos:CreateTexture(nil, "BACKGROUND", nil, -8) om:SetTexture(B.IMG .. "nuit") om:SetPoint("TOPLEFT", -60, 46) om:SetPoint("BOTTOMRIGHT", 60, -70) om:SetVertexColor(0, 0, 0, .8)
  B.Carte(dos, 14, .03, .045, .062, .96) B.Bord(dos, 14, 1, 1, 1, .1)
  f.compte_ = B.Texte(f, 15, "RIGHT") f.compte_:SetPoint("TOPRIGHT", -8, -72) f.compte_:SetTextColor(.7, .78, .83)
  local aide = B.Texte(f, 15, "LEFT") aide:SetPoint("TOPLEFT", 4, -72) aide:SetTextColor(.74, .81, .85) aide:SetText("Un clic sur un ensemble le met.")
  f.liste_ = B.Liste(f, 720, 350, 58, function(r)
    r.i = r:CreateTexture(nil, "ARTWORK") r.i:SetSize(38, 38) r.i:SetPoint("LEFT", 4, 0) r.i:SetTexCoord(.08, .92, .08, .92)
    r.t = B.Texte(r, 19, "LEFT") r.t:SetPoint("TOPLEFT", 56, -7) r.t:SetSize(340, 24) r.t:SetWordWrap(false)
    r.q = B.Texte(r, 14, "LEFT") r.q:SetPoint("TOPLEFT", 56, -33) r.q:SetSize(340, 18) r.q:SetWordWrap(false)
    B.Survol(r, nil, .1)
    r:SetScript("OnClick", function() if r.donnee and not r.donnee.porte then B.MetEnsemble(r.donnee.id) end end)
    r.garde = B.Bouton(r, 140, 34, "Remplacer", function() confirme(r, "garde", "Second clic : l'ensemble prend l'équipement porté.", function(id)
      if carotte() then return end
      -- Les emplacements laissés de côté par le joueur le restent.
      local ignores = S.GetIgnoredSlots and S.GetIgnoredSlots(id) or {}
      S.ClearIgnoredSlotsForSave()
      for k, v in pairs(ignores) do if v then S.IgnoreSlotForSave(k) end end
      S.SaveEquipmentSet(id)
      S.ClearIgnoredSlotsForSave()
    end) end) r.garde:SetPoint("RIGHT", -146, 0)
    r.ote = B.Bouton(r, 130, 34, "Supprimer", function() confirme(r, "ote", "Second clic : l'ensemble est supprimé, les objets restent.", S.DeleteEquipmentSet) end) r.ote:SetPoint("RIGHT", -6, 0)
  end, function(r, d)
    r.donnee = d
    r.i:SetTexture(d.image or 134400) r.t:SetText(d.nom)
    r.q:SetText(d.porte and "Porté" or d.perdus > 0 and (d.perdus > 1 and d.perdus .. " objets introuvables dans les sacs" or "Un objet introuvable dans les sacs") or d.nb .. (d.nb > 1 and " objets" or " objet"))
    if d.porte then r.q:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) elseif d.perdus > 0 then r.q:SetTextColor(1, .55, .48) else r.q:SetTextColor(.68, .76, .81) end
    r.garde.t:SetText(vise == d.id and quoi == "garde" and "Confirmer" or "Remplacer")
    r.ote.t:SetText(vise == d.id and quoi == "ote" and "Confirmer" or "Supprimer")
  end) f.liste_:SetPoint("TOPLEFT", 0, -106)
  f.vide = B.Texte(f, 17, "CENTER") f.vide:SetPoint("CENTER", f.liste_, "CENTER") f.vide:SetTextColor(.74, .81, .85) f.vide:SetText("Aucun ensemble. Le premier se crée ci-dessous.")
  local nom = B.Champ(f, 420, "Nom du nouvel ensemble", 16) nom:SetPoint("BOTTOMLEFT", 4, 20)
  local function cree() if B.CreeEnsemble(nom:GetText()) then nom:SetText("") nom:ClearFocus() end end
  nom:SetScript("OnEnterPressed", cree)
  B.Bouton(f, 260, 42, "Garder l'équipement porté", cree, true):SetPoint("BOTTOMRIGHT", -6, 14)
  -- Un champ actif garderait les touches du combat.
  ecoute({ "PLAYER_REGEN_DISABLED" }, "ensembles", function() nom:ClearFocus() end)
  function B.PageEnsembles() f.temoin:SetShown(not f.temoin:IsShown()) end
end)

-- Sorts au clic ------------------------------------------------------------------------------------
-- Les cadres de BigiUI suivent les sorts au clic du jeu. ClickCastFrames est la liste commune que lisent les addons du même genre.
function B.SortsAuClic()
  if InCombatLockdown() or not ToggleClickBindingFrame then return false end
  ToggleClickBindingFrame()
  -- L'aide du jeu recouvre le grimoire ouvert à côté.
  local aide = ClickBindingFrame and ClickBindingFrame.TutorialFrame
  if aide and aide:IsShown() then aide:Hide() end
  return true
end
B.modules[#B.modules + 1] = { "sorts au clic", function()
  if type(ClickCastFrames) ~= "table" then ClickCastFrames = {} end
  local function inscrit(c) if c then ClickCastFrames[c] = true end end
  for _, u in ipairs({ "player", "target", "targettarget" }) do inscrit(_G["BIGILUACadre_" .. u]) end
  for _, u in ipairs({ "pet", "focus" }) do inscrit(_G["BIGILUAUnite_" .. u]) end
  for i = 1, 4 do inscrit(_G["BIGILUAUnite_party" .. i]) end
  for i = 1, 40 do inscrit(_G["BIGILUAUnite_raid" .. i]) end
end }

-- Créatures rares ----------------------------------------------------------------------------------
-- Vue par sa barre de nom, en cible ou par le repère que le jeu pose sur la minicarte. Annoncée une fois par quart d'heure.
B.modules[#B.modules + 1] = { "créatures rares", function()
  local vues = {}
  local function annonce(nom, detail)
    if not connu(nom) or type(nom) ~= "string" or nom == "" or GetTime() - (vues[nom] or -9999) < 900 then return end
    vues[nom] = GetTime()
    if B.db.raresSon then PlaySound(SOUNDKIT.RAID_WARNING) end
    -- En combat, le grand titre attendrait la fin : une ligne suffit.
    if B.Moment and not InCombatLockdown() then B.Moment({ haut = "Créature rare", grand = nom, bas = detail, c = B.OR, tient = 2 }) elseif B.Avis then B.Avis("Créature rare : " .. nom) end
  end
  local function regarde(u)
    if not connu(u) or type(u) ~= "string" or IsInInstance() then return end
    local g = UnitClassification(u)
    if not connu(g) or g ~= "rare" and g ~= "rareelite" then return end
    -- Le familier d'un chasseur garde le rang de la créature apprivoisée.
    local joueur, mort = UnitPlayerControlled(u), UnitIsDead(u)
    if not connu(joueur) or joueur or not connu(mort) or mort then return end
    local n = UnitLevel(u)
    annonce(UnitName(u), (connu(n) and n and n > 0 and "Niveau " .. n or "Niveau inconnu") .. (g == "rareelite" and ", élite" or ""))
  end
  local function repere(id)
    if IsInInstance() or not C_VignetteInfo or not connu(id) or not id then return end
    local v = C_VignetteInfo.GetVignetteInfo(id)
    if not v or not connu(v.onMinimap) or not v.onMinimap or not connu(v.isDead) or v.isDead then return end
    -- Un repère peut aussi montrer un coffre ou un évènement : seules les créatures comptent ici.
    if not connu(v.objectGUID) or type(v.objectGUID) ~= "string" or not v.objectGUID:find("^Creature") then return end
    if not connu(v.atlasName) or type(v.atlasName) ~= "string" or not v.atlasName:lower():find("kill", 1, true) then return end
    annonce(v.name, "Repérée sur la minicarte")
  end
  ecoute({ "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "VIGNETTE_MINIMAP_UPDATED" }, "créatures rares", function(_, n, a)
    if n == "NAME_PLATE_UNIT_ADDED" then regarde(a) elseif n == "PLAYER_TARGET_CHANGED" then if UnitExists("target") then regarde("target") end else repere(a) end
  end)
end }

-- Contenants ------------------------------------------------------------------------------------------
-- Coquillages, bourses et petits sacs du butin s'ouvrent seuls. Jamais chez un marchand, à la banque ou au courrier : le même geste y vendrait ou déposerait l'objet.
-- Un objet inhabituel ou mieux, un coffre verrouillé et un cadeau restent fermés.
B.modules[#B.modules + 1] = { "contenants", function()
  local OUVERTES = { MERCHANT_SHOW = "MERCHANT_CLOSED", BANKFRAME_OPENED = "BANKFRAME_CLOSED", MAIL_SHOW = "MAIL_CLOSED", TRADE_SHOW = "TRADE_CLOSED", AUCTION_HOUSE_SHOW = "AUCTION_HOUSE_CLOSED", GUILDBANKFRAME_OPENED = "GUILDBANKFRAME_CLOSED" }
  local ferme, ouvert, essais, prevu, coupe, enCours = {}, {}, {}, false, false, false
  local essaie
  local function plusTard(s) if prevu then return end prevu = true C_Timer.After(s, B.Garde("contenants", function() prevu = false essaie() end)) end
  local function serrure(sac, i)
    local d = C_TooltipInfo and C_TooltipInfo.GetBagItem(sac, i)
    -- Infobulle illisible : on ne tente rien.
    if not d or type(d.lines) ~= "table" or #d.lines < 1 then return true end
    for _, l in ipairs(d.lines) do if not connu(l.leftText) or l.leftText == LOCKED then return true end end
    return false
  end
  -- Toute fenêtre ouverte auprès d'un personnage, même après un rechargement.
  local function avecQuelquun()
    local M = C_PlayerInteractionManager
    if not M or not M.IsInteractingWithNpcOfType or not Enum.PlayerInteractionType then return false end
    for _, t in pairs(Enum.PlayerInteractionType) do if t ~= 0 and M.IsInteractingWithNpcOfType(t) then return true end end
    return false
  end
  -- La pêche allume le ramassage automatique : le choix du joueur est celui d'avant.
  local function ramasse()
    local r = BIGILUA_DB.pecheReglages
    local v = type(r) == "table" and r.autoLootDefault
    if type(v) == "table" then v = v[1] end
    if v ~= nil and v ~= false then return tonumber(v) == 1 end
    return C_CVar.GetCVarBool("autoLootDefault")
  end
  function B.Contenant()
    for sac = 0, 4 do
      for i = 1, C_Container.GetContainerNumSlots(sac) or 0 do
        local x = C_Container.GetContainerItemInfo(sac, i)
        if x and connu(x.hasLoot) and x.hasLoot and not x.isLocked and connu(x.itemID) and x.itemID and (x.quality or 9) <= 1 and (essais[x.itemID] or 0) < 3 then
          local _, _, _, _, _, classe, sous = C_Item.GetItemInfoInstant(x.itemID)
          -- Classe 15, sous-classe 3 : les objets de fête, dont les cadeaux.
          local q = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(sac, i)
          if not (classe == 15 and sous == 3) and classe ~= 12 and not (q and (q.isQuestItem or q.questID)) and not serrure(sac, i) then return sac, i, x.itemID end
        end
      end
    end
  end
  function essaie()
    if coupe or next(ouvert) or InCombatLockdown() or UnitIsDeadOrGhost("player") or not ramasse() or IsMounted() or IsStealthed and IsStealthed() then return end
    local libres = 0
    for i = 0, 4 do local n, famille = C_Container.GetContainerNumFreeSlots(i) if (famille or 0) == 0 then libres = libres + (n or 0) end end
    if libres < 3 then return end
    local sac, i, id = B.Contenant()
    if not sac then return end
    if UnitCastingInfo("player") or UnitChannelInfo("player") or CursorHasItem and CursorHasItem() or SpellIsTargeting and SpellIsTargeting() or GetNumLootItems() > 0 or avecQuelquun() then plusTard(2) return end
    local avant = C_Item.GetItemCount(id)
    essais[id] = (essais[id] or 0) + 1
    enCours = true
    C_Container.UseContainerItem(sac, i)
    enCours = false
    C_Timer.After(1.5, B.Garde("contenants", function() if C_Item.GetItemCount(id) < avant then essais[id] = nil end plusTard(.1) end))
  end
  local e = ecoute({ "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED", "PLAYER_MOUNT_DISPLAY_CHANGED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }, "contenants", function(_, n, addon, quoi)
    if n == "ADDON_ACTION_BLOCKED" or n == "ADDON_ACTION_FORBIDDEN" then
      if addon == "BIGILUA" and (enCours or type(quoi) == "string" and quoi:find("UseContainerItem", 1, true)) then coupe = true B.Note("contenants", "refusé par le jeu, arrêté") end
      return
    end
    if OUVERTES[n] then ouvert[n] = true return end
    if ferme[n] then ouvert[ferme[n]] = nil end
    plusTard(1)
  end)
  for a, b in pairs(OUVERTES) do ferme[b] = a pcall(e.RegisterEvent, e, a) pcall(e.RegisterEvent, e, b) end
end }
