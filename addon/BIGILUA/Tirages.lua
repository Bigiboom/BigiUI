local _, B = ...
-- Tirages de butin en groupe : besoin, cupidité ou passer. À la manette, le jeu garde sa propre liste, faite pour elle.
B.modules[#B.modules + 1] = { "tirages", function()
  if not RollOnLoot or not GetLootRollItemInfo or not GroupLootContainer then return end
  local NB, L, H, PAS, Y = 4, 340, 74, 80, 672
  local r = B.Racine("BIGILUATirages", nil, "tirages")
  -- Entre le centre de l'écran et la liste des objectifs, objets de quête compris.
  local X = math.min(390, r:GetWidth() / 2 - 380 - L / 2)
  B.Poignee("tirages", "Tirages de butin", r, "BOTTOM", X, Y, L, H)
  local places, attente = {}, {}
  local PASSE, BESOIN, CUPIDE, MODELE = 0, 1, 2, 4
  local suivant, ajoute
  local plus = B.Texte(r, 16, "LEFT") plus:SetTextColor(.82, .88, .91)
  local function compte()
    local haut = 0
    for i, c in ipairs(places) do if c.rollID then haut = i end end
    plus:SetPoint("BOTTOMLEFT", r, "BOTTOM", X - L / 2, Y + haut * PAS)
    plus:SetText(#attente > 0 and (#attente == 1 and "Encore un objet ensuite" or "Encore " .. #attente .. " objets ensuite") or "")
  end
  local function libere(c)
    if not c.rollID then return end
    c.rollID, c.resultat = nil, nil c:Hide()
    if suivant then suivant() end
  end
  local function choisit(c, quoi)
    -- L'objet qui vient de prendre la place ne reçoit pas le clic destiné au précédent.
    if not c.rollID or c.resultat or GetTime() - c.pose_ < .5 then return end
    RollOnLoot(c.rollID, quoi)
  end
  local function bouton(c, x, l, s, quoi, principal)
    local b = B.Bouton(c, l, 28, s, function() choisit(c, quoi) end, principal) b:SetPoint("BOTTOMLEFT", x, 8)
    b:HookScript("OnEnter", function() if b.eteint and b.raison then GameTooltip:SetOwner(b, "ANCHOR_TOP") GameTooltip:SetText(b.raison, 1, .6, .55, 1, true) GameTooltip:Show() end end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    function b.Permet(v, raison) b.eteint, b.raison = not v, not v and raison or nil b.Peint() end
    return b
  end
  for i = 1, NB do
    local c = CreateFrame("Frame", nil, r) c:SetSize(L, H) c:SetPoint("BOTTOM", X, Y + (i - 1) * PAS) c:SetFrameStrata("DIALOG") c:Hide()
    B.Ombre(c, .5) B.Carte(c, 8, B.FOND[1], B.FOND[2], B.FOND[3], .93)
    c.i = B.Case(c, 56) c.i:SetPoint("LEFT", 9, 1)
    c.t = B.Texte(c, 17, "LEFT", "SemiBold") c.t:SetPoint("TOPLEFT", 76, -8) c.t:SetSize(L - 88, 20) c.t:SetWordWrap(false)
    c.b = B.Barre(c, B.GLACE) c.b:SetPoint("BOTTOMLEFT", 8, 1) c.b:SetPoint("BOTTOMRIGHT", -8, 1) c.b:SetHeight(2)
    c.besoin = bouton(c, 76, 82, "Besoin", BESOIN, true)
    c.cupide = bouton(c, 162, 92, "Cupidité", CUPIDE)
    c.modele_ = bouton(c, 162, 92, "Apparence", MODELE)
    c.passer = bouton(c, 258, 74, "Passer", PASSE)
    c.res = B.Texte(c, 20, "LEFT", "SemiBold") c.res:SetPoint("BOTTOMLEFT", 76, 10)
    local s = CreateFrame("Button", nil, c) s:SetAllPoints(c.i)
    s:SetScript("OnEnter", function() if c.rollID then GameTooltip:SetOwner(s, "ANCHOR_LEFT") GameTooltip:SetLootRollItem(c.rollID) GameTooltip:Show() end end)
    s:SetScript("OnLeave", function() GameTooltip:Hide() end)
    s:SetScript("OnClick", function() local lien = c.rollID and GetLootRollItemLink and GetLootRollItemLink(c.rollID) if lien then HandleModifiedItemClick(lien) end end)
    c:SetScript("OnUpdate", B.Garde("temps du tirage", function()
      if c.resultat then if GetTime() > c.resultat then libere(c) end return end
      local reste = GetLootRollTimeLeft(c.rollID)
      if not B.Connu(reste) then return end
      if reste < 0 or reste > c.temps_ then reste = 0 end
      c.b:SetValue(reste)
      local presse = reste < 10000
      if presse ~= c.presse then c.presse = presse if presse then c.b:SetStatusBarColor(1, .45, .4) else c.b:SetStatusBarColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) end end
    end))
    places[i] = c
  end
  local function montre(c, id, temps)
    local image, nom, nb, qualite, _, besoin, cupide, _, pourquoiB, pourquoiC, _, _, modele = GetLootRollItemInfo(id)
    if nom == nil then return false end
    c.rollID, c.temps_, c.pose_, c.resultat, c.presse = id, temps, GetTime(), nil, nil
    c.i.Met(image, qualite, nb) B.MarqueObjet(c.i, B.Usage(GetLootRollItemLink and GetLootRollItemLink(id))) c.t:SetText(nom) c.t:SetTextColor(B.Qualite(qualite))
    c.b:SetMinMaxValues(0, temps) c.b:SetValue(temps) c.b:Show() c.res:SetText("")
    c.besoin.Permet(besoin, _G["LOOT_ROLL_INELIGIBLE_REASON" .. (pourquoiB or 0)])
    c.cupide.Permet(cupide, _G["LOOT_ROLL_INELIGIBLE_REASON" .. (pourquoiC or 0)])
    c.besoin:Show() c.passer:Show() c.modele_:SetShown(modele and true or false) c.cupide:SetShown(not modele)
    c:Show()
    B.Tween(c, "m_e", 0, 1, .35, function(_, v) c:SetAlpha(math.min(1, v * 2)) c:SetPoint("BOTTOM", X + 40 * (1 - v), Y + (c.rang_ - 1) * PAS) end, 0, B.Sortie)
    return true
  end
  for i, c in ipairs(places) do c.rang_ = i end
  local function connu(id)
    for _, c in ipairs(places) do if c.rollID == id then return c end end
    for k, a in ipairs(attente) do if a.id == id then return nil, k end end
  end
  -- Chaque objet garde sa place jusqu'au bout : rien ne glisse sous la souris.
  function suivant()
    for _, c in ipairs(places) do
      while not c.rollID and #attente > 0 do local a = table.remove(attente, 1) if not montre(c, a.id, a.temps) then C_Timer.After(.25, function() ajoute(a.id, a.temps, 1) end) end end
    end
    compte()
  end
  function ajoute(id, temps, essai)
    if not id or not temps or temps <= 0 then return end
    local c, k = connu(id)
    if c or k then return end
    -- L'objet n'est pas toujours connu à la première seconde.
    local _, nom = GetLootRollItemInfo(id)
    if nom == nil then
      -- Les cartes du jeu sont masquées : l'attente dure autant que le tirage.
      local reste = GetLootRollTimeLeft(id)
      if (essai or 0) * 250 < temps and not (B.Connu(reste) and reste <= 0) then C_Timer.After(.25, function() ajoute(id, temps, (essai or 0) + 1) end) end
      return
    end
    attente[#attente + 1] = { id = id, temps = temps }
    suivant()
  end
  local function tous()
    if not GetActiveLootRollIDs then return end
    for _, id in ipairs(GetActiveLootRollIDs() or {}) do ajoute(id, C_Loot.GetLootRollDuration(id)) end
  end
  B.Cacher(GroupLootContainer)
  -- Les quatre cartes du jeu n'ont pas ce cadre pour parent : elles se masquent une par une.
  for i = 1, 4 do B.Cacher(_G["GroupLootFrame" .. i]) end
  -- Le tirage bonus reste celui du jeu. Il dépendait du cadre masqué : il reçoit sa propre place.
  if GroupLootContainer_Update then
    hooksecurefunc("GroupLootContainer_Update", function()
      for _, n in ipairs({ "BonusRollFrame", "BonusRollLootWonFrame", "BonusRollMoneyWonFrame" }) do local b = _G[n] if b then b:ClearAllPoints() b:SetPoint("CENTER", UIParent, "CENTER", 0, 110) end end
    end)
  end
  local function manette() local ok, v = pcall(function() return InputUtil.IsGamepadUIEnabled() end) return ok and v or false end
  C_Timer.NewTicker(.5, function() local v = not manette() if v ~= r:IsShown() then r:SetShown(v) end end)
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "START_LOOT_ROLL", "CANCEL_LOOT_ROLL", "CANCEL_ALL_LOOT_ROLLS", "MAIN_SPEC_NEED_ROLL", "PLAYER_ENTERING_WORLD" }) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde("tirages", function(_, n, id, a, gagne)
    if n == "START_LOOT_ROLL" then ajoute(id, a)
    elseif n == "PLAYER_ENTERING_WORLD" then tous()
    elseif n == "CANCEL_ALL_LOOT_ROLLS" then attente = {} for _, c in ipairs(places) do libere(c) end compte()
    else
      local c, k = connu(id)
      if n == "CANCEL_LOOT_ROLL" then
        if StaticPopup_Hide then StaticPopup_Hide("CONFIRM_LOOT_ROLL", id) end
        if k then table.remove(attente, k) compte() elseif c then libere(c) end
      elseif c then
        for _, b in ipairs({ c.besoin, c.cupide, c.modele_, c.passer }) do b:Hide() end
        c.b:Hide() c.resultat = GetTime() + 5
        local son = gagne and SOUNDKIT.UI_NEED_ROLL_POSITIVE or SOUNDKIT.UI_NEED_ROLL_NEGATIVE if son and not manette() then PlaySound(son) end
        c.res:SetText(gagne and "Remporté avec " .. a or "Perdu avec " .. a)
        if gagne then c.res:SetTextColor(.5, .92, .56) else c.res:SetTextColor(1, .54, .5) end
      end
    end
  end))
  B.Note("tirages", "en place")
end }

-- Carte des vols : à côté d'elle, toutes les destinations par ordre alphabétique, avec leur prix et une recherche.
B.modules[#B.modules + 1] = { "vols", function()
  if not NumTaxiNodes or not TakeTaxiNode then return end
  local r = B.Racine("BIGILUAVols", "tailleFenetres")
  local f = CreateFrame("Frame", nil, r) f:SetSize(350, 580) f:SetFrameStrata("DIALOG") f:SetClampedToScreen(true) f:EnableMouse(true) f:Hide()
  B.Ombre(f) B.Carte(f, 14, B.FOND[1], B.FOND[2], B.FOND[3], .97)
  local t = B.Texte(f, 30, "LEFT", "Light") t:SetPoint("TOPLEFT", 22, -16) t:SetText("Destinations")
  local rien = B.Texte(f, 16, "LEFT") rien:SetPoint("TOPLEFT", 24, -116) rien:SetTextColor(.74, .81, .85)
  local toutes, filtre = {}, ""
  local liste = B.Liste(f, 316, 448, 44, function(b)
    B.Survol(b)
    b.t = B.Texte(b, 17, "LEFT") b.t:SetPoint("TOPLEFT", 8, -3) b.t:SetSize(214, 20) b.t:SetWordWrap(false)
    b.z_ = B.Texte(b, 14, "LEFT") b.z_:SetPoint("BOTTOMLEFT", 8, 3) b.z_:SetTextColor(.66, .74, .79)
    b.p_ = B.Texte(b, 15, "RIGHT", "SemiBold") b.p_:SetPoint("RIGHT", -8, 0)
    b:SetScript("OnClick", function()
      local d = b.donnee
      -- La destination est revérifiée par son nom : le vol part toujours vers la ligne cliquée.
      if d and TaxiNodeName(d.i) == d.entier and TaxiNodeGetType(d.i) == "REACHABLE" then TakeTaxiNode(d.i) end
    end)
  end, function(b, d)
    b.t:SetText(d.nom) b.z_:SetText(d.direct and d.zone or (d.zone ~= "" and d.zone .. ", " or "") .. "avec escale")
    b.p_:SetText(d.prix > 0 and B.Argent(d.prix) or "Gratuit")
    local cher = d.prix > GetMoney()
    b.t:SetTextColor(1, 1, 1, cher and .45 or 1) if cher then b.p_:SetTextColor(1, .5, .45) else b.p_:SetTextColor(1, 1, 1) end
  end)
  liste:SetPoint("TOPLEFT", 20, -108)
  local function trie(neuf)
    local l = {}
    for _, d in ipairs(toutes) do if filtre == "" or B.Pli(d.entier):find(filtre, 1, true) then l[#l + 1] = d end end
    rien:SetText(#l == 0 and (#toutes == 0 and "Aucun vol depuis ce maître de vol." or "Aucune destination à ce nom.") or "")
    liste.Donne(l, neuf)
  end
  local champ = B.Recherche(f, 306, function(s) filtre = B.Pli(s) trie(true) end, "Rechercher une ville")
  champ:SetPoint("TOPLEFT", 22, -64)
  local suivie = {}
  local function ouvre()
    local w
    for _, n in ipairs({ "FlightMapFrame", "TaxiFrame" }) do local x = _G[n] if x and x:IsShown() then w = x end end
    if not w then return end
    if not suivie[w] then suivie[w] = true w:HookScript("OnHide", function() f:Hide() end) end
    toutes = {}
    for i = 1, NumTaxiNodes() do
      if TaxiNodeGetType(i) == "REACHABLE" then
        local s = TaxiNodeName(i) or ""
        local nom, zone = s:match("^(.-), (.+)$")
        toutes[#toutes + 1] = { i = i, entier = s, nom = nom or s, zone = zone or "", prix = TaxiNodeCost(i) or 0, direct = TaxiIsDirectFlight(i) and true or false }
      end
    end
    table.sort(toutes, function(a, b) return B.Pli(a.entier) < B.Pli(b.entier) end)
    f:ClearAllPoints() f:SetPoint("TOPLEFT", w, "TOPRIGHT", 12, 0)
    filtre = "" champ:SetText("") champ:ClearFocus()
    -- La hauteur suit le nombre de destinations, jusqu'à dix lignes.
    f:SetHeight(132 + 44 * math.max(3, math.min(10, #toutes)))
    f:Show() trie(true)
    B.Tween(f, "m_e", 0, 1, .3, function(_, v) f:SetAlpha(v) end)
  end
  local e = CreateFrame("Frame") e:RegisterEvent("TAXIMAP_OPENED") e:RegisterEvent("TAXIMAP_CLOSED")
  -- La fenêtre du jeu s'ouvre sur le même événement : on passe après elle.
  e:SetScript("OnEvent", B.Garde("vols", function(_, n) if n == "TAXIMAP_CLOSED" then f:Hide() else C_Timer.After(0, B.Garde("vols", ouvre)) end end))
  B.Vols = f
end }
