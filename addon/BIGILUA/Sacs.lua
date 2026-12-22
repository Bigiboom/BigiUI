local _, B = ...
-- Sacs : tes affaires rangées par usage, en rangées. Aucune case vide, une jauge dit la place qui reste.
-- Les tuiles viennent du modèle officiel : utiliser, vendre, déposer marche aussi en combat.
local LT, HT, PAS, RANG, COL, LARGEUR = 50, 50, 58, 58, 9, 540
local FAMILLES = { "Équipement", "Consommables", "Quête", "Matériaux", "Divers", "À vendre", "Clés" }
local f, parents, cases, bandes, filtre, connus, ordre, refaire = nil, {}, {}, {}, "", nil, nil, 0

local function case(sac, i)
  local cle = sac * 1000 + i
  local b = cases[cle]
  if b then return b end
  if not parents[sac] then
    parents[sac] = CreateFrame("Frame", nil, f.corps)
    parents[sac]:SetAllPoints(f.corps)
    parents[sac]:SetID(sac)
  end
  b = CreateFrame("ItemButton", nil, parents[sac], "ContainerFrameItemButtonTemplate")
  b:SetID(i)
  b:SetSize(PAS, HT)
  -- Les décors du modèle disparaissent, son comportement reste.
  for _, t in ipairs({ b:GetRegions() }) do t:SetAlpha(0) end
  if b.GetNormalTexture and b:GetNormalTexture() then b:GetNormalTexture():SetAlpha(0) end
  b.vue = B.Case(b, LT)
  b.vue:SetPoint("CENTER")
  -- Un fond neutre et un simple trait de rareté : les couleurs des icônes cessent de se disputer.
  b.vue.fond:SetVertexColor(.09, .14, .17, .95) b.vue.g:SetTexture(nil) b.vue.calme = .34
  b.trait = B.Bord(b.vue, 8, .82, .94, 1, 1) b.trait:SetAlpha(0)
  b.halo = B.Lumiere(b, "lueur", 110, 110, B.GLACE, 1, "BACKGROUND") b.halo:SetPoint("CENTER") b.halo:SetAlpha(0)
  b.neuf = B.Carte(b.vue, 8, 1, 1, 1, 1, "OVERLAY", 4) b.neuf:SetAlpha(0)
  b.libre = B.Texte(b.vue, 14, "CENTER", "SemiBold") b.libre:SetPoint("CENTER") b.libre:SetTextColor(.82, .88, .91)
  -- La tuile se soulève sous la souris.
  local function leve(_, v) b.vue:SetPoint("CENTER", 0, 5 * v) b.vue:SetScale(1 + .13 * v) b.halo:SetAlpha(.5 * math.max(0, v)) b.trait:SetAlpha(math.max(0, math.min(1, v))) b.vue.Eveil(v) end
  b:HookScript("OnEnter", function() b:SetFrameLevel(60) B.Ressort(b.vue, "m_z", 1, leve, 420, 20) B.Jumeaux(connus and connus[cle]) end)
  b:HookScript("OnLeave", function() b:SetFrameLevel(20) B.Ressort(b.vue, "m_z", 0, leve, 300, 26) B.Jumeaux() end)
  function b.Entre(_, v) b.oe = v b:SetAlpha(v * (b.op or 1)) if b.bx then b:SetPoint("TOPLEFT", f.corps, "TOPLEFT", b.bx + 60 * (1 - v), b.by) end end
  cases[cle] = b
  return b
end
local function famille(s, i, o)
  if s == Enum.BagIndex.Keyring then return 7 end
  if o.quality == 0 then return 6 end
  local q = C_Container.GetContainerItemQuestInfo(s, i)
  if q and q.isQuestItem then return 3 end
  local _, _, _, _, _, c = C_Item.GetItemInfoInstant(o.itemID)
  if c == 2 or c == 4 then return 1 elseif c == 0 then return 2 elseif c == 12 then return 3 elseif c == 3 or c == 5 or c == 7 or c == 9 then return 4 end
  return 5
end
local function bande(k)
  local b = bandes[k]
  if b then return b end
  b = CreateFrame("Frame", nil, f.corps)
  b:SetSize(LARGEUR, 24)
  b.t = B.Texte(b, 17, "LEFT") b.t:SetPoint("LEFT") b.t:SetText(FAMILLES[k])
  b.n = B.Texte(b, 17, "LEFT") b.n:SetPoint("LEFT", b.t, "RIGHT", 10, 0) b.n:SetTextColor(.78, .85, .89)
  b.l = B.Lumiere(b, "fuite", 10, 2, B.GLACE, .5) b.l:SetPoint("LEFT", b.n, "RIGHT", 12, -1)
  function b.Entre(_, v) b:SetAlpha(v) b.l:SetWidth(math.max(1, (LARGEUR - 190) * v)) end
  bandes[k] = b
  return b
end
B.Jumeau(function(id) for cle, b in pairs(cases) do if b:IsShown() and not b:IsMouseOver() then local v = id and connus and connus[cle] == id b.halo:SetAlpha(v and .8 or 0) b.trait:SetAlpha(v and 1 or 0) b.vue.Eveil(v and 1 or 0) end end end)
local function brille(b) B.Tween(b.vue, "m_n", .9, 0, .9, function(_, v) b.neuf:SetAlpha(v) b.halo:SetAlpha(v) end) end
local function maj(_, neuf)
  local vues, libres, total, vide = {}, 0, 0, nil
  -- Tant que les sacs sont ouverts, chaque objet garde sa place : vendre vite ne fait jamais glisser le suivant sous la souris.
  local garde = ordre and not neuf and GetTime() > refaire
  local rangees, places = {}, {}
  for i = 1, #FAMILLES do
    rangees[i] = {}
    if garde then for n, x in ipairs(ordre[i]) do rangees[i][n] = { x[1], x[2] } places[x[1] * 1000 + x[2]] = rangees[i][n] end end
  end
  local avant = connus
  connus = {}
  for s = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
    for i = 1, C_Container.GetContainerNumSlots(s) do
      local o = C_Container.GetContainerItemInfo(s, i)
      total = total + 1
      local x = places[s * 1000 + i]
      if x then x[3] = o elseif o then local r = rangees[famille(s, i, o)] r[#r + 1] = { s, i, o } else vide = vide or { s, i } end
      if not o then libres = libres + 1 end
    end
  end
  local k = Enum.BagIndex.Keyring
  if C_ActionBar.ShouldShowKeyring() then for i = 1, C_Container.GetContainerNumSlots(k) do local o = C_Container.GetContainerItemInfo(k, i) local x = places[k * 1000 + i] if x then x[3] = o elseif o then rangees[7][#rangees[7] + 1] = { k, i, o } end end end
  local y, rang = 0, 0
  local function pose(b, n, haut)
    local l, c = math.floor((n - 1) / COL), (n - 1) % COL
    b.bx, b.by = c * PAS + 12, -haut - l * RANG
    vues[b] = true
    b:ClearAllPoints()
    if neuf then B.Tween(b, "m_e", 0, 1, .16, b.Entre, rang * .01) b.Entre(nil, 0) else b.Entre(nil, 1) end
    b:Show()
  end
  -- La première place libre reste visible : c'est là qu'on dépose.
  if vide then local d = 5 for i = 5, 1, -1 do if #rangees[i] > 0 then d = i break end end rangees[d].vide = vide end
  for i, r in ipairs(rangees) do
    if #r > 0 or r.vide then
      -- Le plus rare d'abord, puis par nom : l'ordre ne bouge pas quand un objet part.
      if not garde then table.sort(r, function(a, b) local p, q = a[3].quality or 1, b[3].quality or 1 if p ~= q then return p > q end p, q = a[3].itemName or "", b[3].itemName or "" if p ~= q then return p < q end return a[1] * 1000 + a[2] < b[1] * 1000 + b[2] end) end
      local t = bande(i)
      t:SetPoint("TOPLEFT", f.corps, "TOPLEFT", 14, -y)
      t.n:SetText(#r)
      if neuf then B.Tween(t, "m_e", 0, 1, .16, t.Entre, rang * .01) t.Entre(nil, 0) else t.Entre(nil, 1) end
      t:Show() vues[t] = true
      y = y + 31
      for n, x in ipairs(r) do
        local b, o = case(x[1], x[2]), x[3]
        b.op = filtre == "" and 1 or o and o.itemName and o.itemName:lower():find(filtre, 1, true) and 1 or .13
        pose(b, n, y)
        b.libre:SetText("")
        local cle = x[1] * 1000 + x[2]
        if o then
          b.vue.Met(o.iconFileID, o.quality, o.stackCount)
          b.vue.eteint = o.isLocked b.vue.Eveil(b:IsMouseOver() and 1 or 0)
          connus[cle] = o.itemID
          if avant and avant[cle] ~= o.itemID then brille(b) end
        else b.vue.Met(nil) b.op = b.op * .5 end
        if b.Cooldown then local d, t2, a = C_Container.GetContainerItemCooldown(x[1], x[2]) CooldownFrame_Set(b.Cooldown, d, t2, a) end
      end
      local n = #r
      if r.vide then
        n = n + 1
        local b = case(r.vide[1], r.vide[2])
        b.op = filtre == "" and 1 or .13
        pose(b, n, y)
        b.vue.Met(nil) b.libre:SetText(libres .. "\nlibres")
        if b.Cooldown then b.Cooldown:Hide() end
      end
      y = y + math.ceil(n / COL) * RANG + 9
      rang = rang + 1
    end
  end
  ordre = rangees
  for _, b in pairs(cases) do if not vues[b] then b:Hide() end end
  for _, b in pairs(bandes) do if not vues[b] then b:Hide() end end
  f.place:SetText(libres .. (libres > 1 and " places libres" or " place libre"))
  if libres < 4 then f.place:SetTextColor(1, .5, .45) f.jauge:SetStatusBarColor(.95, .43, .46) else f.place:SetTextColor(.82, .88, .91) f.jauge:SetStatusBarColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) end
  f.jauge:SetMinMaxValues(0, math.max(1, total))
  local plein = total - libres
  B.Tween(f.jauge, "m_v", neuf and 0 or f.jauge.m_v or plein, plein, .4, function(_, v) f.jauge:SetValue(v) end)
  f.or_:SetText(B.Argent(GetMoney()))
  local h = 104 + y + 34
  f:SetHeight(h)
  f:GetParent():SetHeight(h)
  -- Beaucoup d'objets : tout rétrécit plutôt que de sortir de l'écran.
  f:GetParent():SetScale(math.min(1, 900 / h))
end

B.ModuleFenetre("sacs", function()
  local G = B.GLACE
  f = B.Fen({ cle = "sacs", titre = "Sacs", l = LARGEUR, h = 400, point = "BOTTOMRIGHT", x = -30, y = 84, maj = B.Garde("sacs", maj),
    evs = { "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY", "GET_ITEM_INFO_RECEIVED" },
    ouvre = function() local p = B.fenetres.perso if p then p.Rafraichit() end end,
    ferme = function() connus, ordre = nil, nil local p = B.fenetres.perso if p then p.Rafraichit() end if B.SacsOuverts() then CloseAllBags() end end })
  f.corps = CreateFrame("Frame", nil, f) f.corps:SetPoint("TOPLEFT", 0, -104) f.corps:SetSize(LARGEUR, 10)
  f.jauge = B.BarreRonde(f, G, nil, 30) f.jauge:SetSize(150, 8) f.jauge:SetPoint("TOPLEFT", 104, -22)
  f.place = B.Texte(f, 18, "LEFT") f.place:SetPoint("LEFT", f.jauge, "RIGHT", 12, 0)
  B.Recherche(f, 330, function(t) filtre = t f.Rafraichit() end):SetPoint("TOPLEFT", 2, -56)
  B.Bouton(f, 110, 32, "Ranger", function() refaire = GetTime() + 3 C_Container.SortBags() end):SetPoint("TOPRIGHT", -2, -56)
  f.or_ = B.Texte(f, 20, "RIGHT", "SemiBold") f.or_:SetPoint("BOTTOMRIGHT", -6, 0)
  -- Les sacs du jeu continuent de s'ouvrir et de se fermer, sans se voir. La carte suit leur état.
  local jeu = { ContainerFrameCombinedBags }
  for i = 1, 13 do jeu[#jeu + 1] = _G["ContainerFrame" .. i] end
  for _, w in ipairs(jeu) do B.Fantome(w) end
  function B.SacsOuverts() for _, w in ipairs(jeu) do if w:IsShown() then return true end end return false end
  -- La petite fenêtre « combien en prendre ? » du jeu passerait derrière nos sacs.
  if StackSplitFrame then StackSplitFrame:SetFrameStrata("FULLSCREEN_DIALOG") end
  local prevu
  local function suit()
    if prevu then return end
    prevu = true
    C_Timer.After(0, B.Garde("suivi des sacs", function() prevu = false f.temoin:SetShown(B.SacsOuverts()) end))
  end
  for _, n in ipairs({ "OpenAllBags", "CloseAllBags", "ToggleAllBags", "ToggleBackpack", "OpenBackpack", "CloseBackpack", "ToggleBag", "OpenBag", "CloseBag" }) do if _G[n] then hooksecurefunc(n, suit) end end
end)
