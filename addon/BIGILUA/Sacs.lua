local _, B = ...
-- Sacs : objets regroupés par usage, sans case vide. Une jauge indique la place restante.
-- Les tuiles viennent du modèle officiel : utiliser, vendre, déposer marche aussi en combat.
local LT, HT, PAS, RANG, COL, LARGEUR = 50, 50, 58, 58, 9, 540
local FAMILLES = { "Équipement", "Consommables", "Quête", "Matériaux", "Divers", "À vendre", "Clés" }
-- Ce que ce personnage peut faire d'un objet. Rend « jamais », « connu », « niveau » (et lequel), « bloque », ou rien.
-- Armes et armures permises par classe : table SkillRaceClassInfo du jeu, un bit par classe.
local ARMURES = { [2] = 1103, [3] = 71, [4] = 3, [6] = 67, [7] = 2, [8] = 1024, [9] = 64 }
local ARMES = { [0] = 79, [1] = 71, [2] = 13, [3] = 13, [4] = 1115, [5] = 1091, [6] = 1031, [7] = 399, [8] = 7, [10] = 1493, [13] = 1101, [15] = 1501, [16] = 13, [18] = 13, [19] = 400 }
local usages, reporte = {}, false
local function rouge(c)
  if not B.Connu(c) or type(c) ~= "table" then return false end
  local r, g, b = c.r, c.g, c.b
  return B.Connu(r) and B.Connu(g) and B.Connu(b) and r > .9 and g < .3 and b < .3
end
local function debute(s, modele) if type(modele) ~= "string" then return false end local p = modele:match("^(.-)%%") return p ~= nil and p ~= "" and s:sub(1, #p) == p end
local function litUsage(id, classe, sous)
  local _, _, moi = UnitClass("player")
  local masque = classe == 4 and ARMURES[sous] or classe == 2 and ARMES[sous]
  if masque and moi and bit.band(masque, 2 ^ (moi - 1)) == 0 then return "jamais", nil, true end
  local nom, _, _, _, mini = C_Item.GetItemInfo(id)
  local sur, etat = nom ~= nil, nil
  mini = B.Connu(mini) and mini or 0
  -- La plaque s'apprend au niveau 40, comme la maille des chasseurs et des chamans.
  if classe == 4 and (sous == 4 or sous == 3 and (moi == 3 or moi == 7)) then mini = math.max(mini, 40) end
  -- Le reste se lit dans l'infobulle : le jeu y écrit en rouge ce qui manque.
  local ok, d = pcall(C_TooltipInfo and C_TooltipInfo.GetItemByID or error, id)
  local lignes = ok and B.Connu(d) and type(d) == "table" and d.lines
  if type(lignes) ~= "table" or #lignes < 2 then sur = false lignes = {} end
  for _, l in ipairs(lignes) do
    local s = l.leftText
    if not B.Connu(s) then sur = false
    elseif type(s) == "string" and (rouge(l.leftColor) or rouge(l.rightColor)) then
      if debute(s, ITEM_CLASSES_ALLOWED) or debute(s, ITEM_RACES_ALLOWED) then return "jamais", nil, true
      elseif s == ITEM_SPELL_KNOWN then etat = "connu"
      elseif s ~= LOCKED and s ~= ITEM_DISENCHANT_NOT_DISENCHANTABLE and not debute(s, DURABILITY_TEMPLATE) then etat = etat or "bloque" end
    end
  end
  local niveau = UnitLevel("player")
  if etat ~= "connu" and B.Connu(niveau) and niveau < mini then return "niveau", mini, sur end
  return etat, nil, sur
end
function B.Usage(objet)
  if not objet or objet == "" then return end
  local id, _, _, _, _, classe, sous = C_Item.GetItemInfoInstant(objet)
  if not id then return end
  local u = usages[id]
  if not u then
    -- Un sort attend sa cible (désenchanter, enchanter) : l'infobulle dit en rouge ce qui ne lui convient pas, pas ce qui manque au personnage.
    if SpellIsTargeting and SpellIsTargeting() then reporte = true return end
    local etat, valeur, sur = litUsage(id, classe, sous)
    -- Objet pas encore reçu du jeu : relu au prochain passage.
    if not sur then return etat, valeur end
    u = { etat, valeur } usages[id] = u
  end
  return u[1], u[2]
end
do
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "UPDATE_FACTION", "NEW_RECIPE_LEARNED", "CURRENT_SPELL_CAST_CHANGED" }) do e:RegisterEvent(n) end
  -- Niveau, métier, réputation : ce qui était interdit ne l'est peut-être plus.
  local prevu
  e:SetScript("OnEvent", function(_, n)
    if n == "CURRENT_SPELL_CAST_CHANGED" then if not reporte or SpellIsTargeting() then return end reporte = false end
    usages = {}
    if prevu then return end
    prevu = true
    C_Timer.After(.5, B.Garde("usage des objets", function() prevu = nil usages = {} for _, k in ipairs({ "sacs", "banque" }) do local w = B.fenetres and B.fenetres[k] if w then w.Rafraichit() end end end))
  end)
end
-- Dans un sac, un objet qui donne une quête pas encore prise passe avant tout.
function B.UsageSac(s, i, o)
  local q = C_Container.GetContainerItemQuestInfo(s, i)
  if q and q.questID and not q.isActive then return "quete" end
  return B.Usage(o.itemID)
end
-- Filtres rapides. Chacun reçoit la famille, le sac, la place et l'objet.
-- Le jeu retire l'état « nouveau » au survol : l'objet vu dans « Récents » y reste jusqu'à la fermeture des sacs.
local recents = {}
local FILTRES = { { "Tout" }, { "Équipable", function(k, _, _, o) return k == 1 and C_Item.IsUsableItem(o.itemID) and not (B.Usage(o.itemID)) end }, { "Quête", function(k) return k == 3 end }, { "Récents", function(_, s, i, o) local c = s * 1000 + i if C_NewItems.IsNewItem(s, i) then recents[c] = o.itemID end return recents[c] == o.itemID end }, { "À vendre", function(k) return k == 6 end } }
local LL, HL = 350, 34 -- une ligne de la vue en liste
local rapide = 1
local f, parents, cases, bandes, filtre, connus, ordre, refaire = nil, {}, {}, {}, "", nil, nil, 0

local function case(sac, i)
  local cle = sac * 1000 + i
  local b = cases[cle]
  if b then return b end
  if not parents[sac] then
    parents[sac] = CreateFrame("Frame", nil, f.corps)
    parents[sac]:SetAllPoints(f.corps)
    parents[sac]:SetID(sac)
    parents[sac].enCombat = InCombatLockdown() or nil
  end
  b = CreateFrame("ItemButton", nil, parents[sac], "ContainerFrameItemButtonTemplate")
  b.enCombat = InCombatLockdown() or nil
  b:SetID(i)
  b:SetSize(PAS, HT)
  -- Les décors du modèle disparaissent, son comportement reste.
  for _, t in ipairs({ b:GetRegions() }) do t:SetAlpha(0) end
  if b.GetNormalTexture and b:GetNormalTexture() then b:GetNormalTexture():SetAlpha(0) end
  b.vue = B.Case(b, LT)
  b.vue:SetPoint("CENTER")
  b.titre_ = B.Texte(b, 16, "LEFT") b.titre_:SetPoint("LEFT", 44, 0) b.titre_:SetSize(LL - 78, 19) b.titre_:SetWordWrap(false) b.titre_:Hide()
  b.combien = B.Texte(b, 15, "RIGHT", "SemiBold") b.combien:SetPoint("RIGHT", -8, 0) b.combien:SetTextColor(.82, .88, .91) b.combien:Hide()
  -- Fond neutre et trait de rareté.
  b.vue.fond:SetVertexColor(.09, .14, .17, .95) b.vue.g:SetTexture(nil) b.vue.calme = .34
  b.trait = B.Bord(b.vue, 8, .82, .94, 1, 1) b.trait:SetAlpha(.13)
  b.halo = B.Lumiere(b, "lueur", 110, 110, B.GLACE, 1, "BACKGROUND") b.halo:SetPoint("CENTER") b.halo:SetAlpha(0)
  b.neuf = B.Carte(b.vue, 8, 1, 1, 1, 1, "OVERLAY", 4) b.neuf:SetAlpha(0)
  b.libre = B.Texte(b.vue, 14, "CENTER", "SemiBold") b.libre:SetPoint("CENTER") b.libre:SetTextColor(.82, .88, .91)
  -- La tuile se soulève sous la souris.
  local function leve(_, v) if b.enListe then local e = .58 * (1 + .08 * v) b.vue:SetScale(e) b.vue:SetPoint("CENTER", b, "LEFT", 21 / e, 0) else b.vue:SetScale(1 + .13 * v) b.vue:SetPoint("CENTER", 0, 5 * v) end b.halo:SetAlpha(.5 * math.max(0, v)) b.trait:SetAlpha(math.max(.13, math.min(1, v))) b.vue.Eveil(v) end
  b:HookScript("OnEnter", function() b:SetFrameLevel(60) B.Ressort(b.vue, "m_z", 1, leve, 420, 20) B.Jumeaux(connus and connus[cle])
    local id = connus and connus[cle]
    if id and C_Item.GetItemSpell(id) then B.RoueSurvol({ genre = "item", id = id, icone = C_Item.GetItemIconByID(id), prend = function() C_Item.PickupItem(id) end }) end
  end)
  b:HookScript("OnLeave", function() b:SetFrameLevel(20) B.Ressort(b.vue, "m_z", 0, leve, 300, 26) B.Jumeaux() B.RoueSurvol(nil) end)
  b.Leve = leve
  function b.Entre(_, v) b.oe = v b:SetAlpha(v * (b.op or 1)) if b.bx then b:SetPoint("TOPLEFT", f.corps, "TOPLEFT", b.bx + 60 * (1 - v), b.by) end end
  cases[cle] = b
  return b
end
-- Le modèle du jeu pose sa bulle contre la case, par-dessus le bord de la fenêtre, et la repose plusieurs fois par seconde.
hooksecurefunc(GameTooltip, "SetBagItem", function(bulle)
  local o = f and f:IsShown() and bulle:GetOwner()
  if o and o.vue and o.Leve and o:GetParent() and o:GetParent():GetParent() == f.corps then
    local b, h = f:GetTop(), o:GetTop()
    -- La fenêtre et la bulle n'ont pas la même échelle.
    local k = f:GetEffectiveScale() / bulle:GetEffectiveScale()
    bulle:ClearAllPoints() bulle:SetPoint("TOPRIGHT", f, "TOPLEFT", -10, B.Connu(b) and B.Connu(h) and b and h and math.min(0, h - b) * k or 0)
  end
end)
-- Le jeu refuse d'utiliser un objet depuis une case créée pendant un combat : toutes les cases existent donc avant.
local function prepare(presse)
  if InCombatLockdown() or not f then return end
  local refaites, reste = false, presse and 1000 or 6
  for cle, b in pairs(cases) do if b.enCombat then b:Hide() cases[cle] = nil refaites = true end end
  for s, p in pairs(parents) do if p.enCombat then parents[s] = nil end end
  local sacs = { Enum.BagIndex.Keyring }
  for s = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do sacs[#sacs + 1] = s end
  for _, s in ipairs(sacs) do
    for i = 1, C_Container.GetContainerNumSlots(s) or 0 do
      if not cases[s * 1000 + i] then
        -- Quelques cases par image : la partie ne se fige pas.
        if reste == 0 then C_Timer.After(0, B.Garde("cases des sacs", prepare)) if refaites then f.Rafraichit() end return end
        case(s, i):Hide() reste = reste - 1
      end
    end
  end
  if refaites then f.Rafraichit() end
end
-- Un sac de composants, d'herbes ou de flèches ne prend pas n'importe quel objet : ses places se comptent à part.
function B.SacCommun(s) local _, f = C_Container.GetContainerNumFreeSlots(s) return s <= 4 and (f or 0) == 0 end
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
  -- Un clic sur le nom d'une famille la replie ; le choix est gardé.
  b = CreateFrame("Button", nil, f.corps)
  b:SetSize(LARGEUR - 40, 26)
  b.pli_ = B.Image(b, "fleche", 13) b.pli_:SetPoint("LEFT", 0, 0) b.pli_:SetAlpha(.6)
  b:SetScript("OnEnter", function() b.pli_:SetAlpha(1) end) b:SetScript("OnLeave", function() b.pli_:SetAlpha(.6) end)
  b:SetScript("OnClick", function() B.db.sacsPlies["f" .. k] = not B.db.sacsPlies["f" .. k] or nil f.Rafraichit() end)
  b.t = B.Texte(b, 18, "LEFT", "SemiBold") b.t:SetPoint("LEFT", 20, 0) b.t:SetText(FAMILLES[k])
  b.n = B.Texte(b, 17, "LEFT") b.n:SetPoint("LEFT", b.t, "RIGHT", 10, 0) b.n:SetTextColor(.78, .85, .89, .7)
  b.l = B.Lumiere(b, "fuite", 10, 2, B.GLACE, .45) b.l:SetPoint("LEFT", b.n, "RIGHT", 12, -1)
  function b.Entre(_, v) b:SetAlpha(v) b.l:SetWidth(math.max(1, (LARGEUR - 190) * v)) end
  bandes[k] = b
  return b
end
B.Jumeau(function(id) for cle, b in pairs(cases) do if b:IsShown() and not b:IsMouseOver() then local v = id and connus and connus[cle] == id b.halo:SetAlpha(v and .8 or 0) b.trait:SetAlpha(v and 1 or .13) b.vue.Eveil(v and 1 or 0) end end end)
local function brille(b) B.Tween(b.vue, "m_n", .9, 0, .9, function(_, v) b.neuf:SetAlpha(v) b.halo:SetAlpha(v) end) end
local function maj(_, neuf)
  local vues, libres, total, vide, reserves, pleins = {}, 0, 0, nil, 0, 0
  local liste, garde_ = B.db.sacsVue == "liste", FILTRES[rapide][2]
  -- Recherche et filtre rapide : seuls les objets qui correspondent restent, rien ne se cache plus bas.
  local trie = garde_ or filtre ~= ""
  -- Places fixes : chaque objet reste dans sa case, dans l'ordre des sacs, cases vides comprises.
  local fixe = B.db.sacsVue == "fixe" and not trie
  local function passe(k, s, i, o) return (not garde_ or garde_(k, s, i, o)) and (filtre == "" or (B.Pli(o.itemName or C_Item.GetItemNameByID(o.itemID)):find(filtre, 1, true) and true or false)) end
  local colonnes, pasX, pasY = liste and 2 or COL, liste and LL + 4 or PAS, liste and HL + 2 or RANG
  -- Tant que les sacs sont ouverts, chaque objet garde sa place : vendre vite ne fait jamais glisser le suivant sous la souris.
  local garde = ordre and not neuf and not fixe and GetTime() > refaire
  local rangees, places = {}, {}
  for i = 1, #FAMILLES do
    rangees[i] = {}
    if garde then for n, x in ipairs(ordre[i]) do
      local s, k = x[1], x[2]
      local o = C_Container.GetContainerItemInfo(s, k)
      -- Un autre objet a pris la case : il rejoint sa propre famille, et sa place ici reste vide.
      local autre = x.saut or o and (x[4] and x[4] ~= o.itemID or trie and not passe(i, s, k, o))
      rangees[i][n] = { s, k, nil, x[4], saut = autre or nil }
      if not autre then places[s * 1000 + k] = rangees[i][n] end
    end end
  end
  local avant = connus
  connus = {}
  for s = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
    local commun = B.SacCommun(s)
    for i = 1, C_Container.GetContainerNumSlots(s) do
      local o = C_Container.GetContainerItemInfo(s, i)
      if commun then total = total + 1 end if o then pleins = pleins + 1 end
      local x = places[s * 1000 + i]
      if fixe then rangees[1][#rangees[1] + 1] = { s, i, o } elseif x then x[3] = o elseif o then local k = famille(s, i, o) local r = rangees[k] if passe(k, s, i, o) then r[#r + 1] = { s, i, o } end elseif commun then vide = vide or { s, i } end
      if not o then if commun then libres = libres + 1 else reserves = reserves + 1 end end
    end
  end
  local k = Enum.BagIndex.Keyring
  if C_ActionBar.ShouldShowKeyring() then for i = 1, C_Container.GetContainerNumSlots(k) do local o = C_Container.GetContainerItemInfo(k, i) local x = places[k * 1000 + i] if x then x[3] = o elseif o and passe(7, k, i, o) then rangees[7][#rangees[7] + 1] = { k, i, o } end end end
  local y, rang = 0, 0
  local function pose(b, n, haut)
    local l, c = math.floor((n - 1) / colonnes), (n - 1) % colonnes
    b.bx, b.by = c * pasX + (liste and 6 or 12), -haut - l * pasY
    if b.enListe ~= liste then
      b.enListe = liste
      b:SetSize(liste and LL or PAS, liste and HL or HT)
      b.titre_:SetShown(liste) b.combien:SetShown(liste) b.Leve(nil, 0)
    end
    vues[b] = true
    b:ClearAllPoints()
    if neuf then B.Tween(b, "m_e", 0, 1, .16, b.Entre, rang * .01) b.Entre(nil, 0) else b.Entre(nil, 1) end
    b:Show()
  end
  -- La première place libre reste visible : c'est là qu'on dépose.
  if vide and not trie then local d = 5 for i = 5, 1, -1 do if #rangees[i] > 0 and not B.db.sacsPlies["f" .. i] then d = i break end end rangees[d].vide = vide end
  for i, r in ipairs(rangees) do
    if #r > 0 or r.vide then
      -- Le plus rare d'abord, puis par nom : l'ordre ne bouge pas quand un objet part.
      if not garde and not (fixe and i == 1) then table.sort(r, function(a, b) local p, q = a[3].quality or 1, b[3].quality or 1 if p ~= q then return p > q end p, q = a[3].itemName or "", b[3].itemName or "" if p ~= q then return p < q end return a[1] * 1000 + a[2] < b[1] * 1000 + b[2] end) end
      local t = bande(i)
      t:SetPoint("TOPLEFT", f.corps, "TOPLEFT", 14, -y)
      local seul = fixe and i == 1
      t.t:SetText(seul and "Tous les sacs" or FAMILLES[i]) t.pli_:SetShown(not seul) t:EnableMouse(not seul)
      -- Places gardées après une vente : elles ne comptent plus.
      local la = 0 for _, x in ipairs(r) do if x[3] and not x.saut then la = la + 1 end end
      t.n:SetText(seul and pleins or la)
      if neuf then B.Tween(t, "m_e", 0, 1, .16, t.Entre, rang * .01) t.Entre(nil, 0) else t.Entre(nil, 1) end
      t:Show() vues[t] = true
      local plie = not trie and not seul and B.db.sacsPlies["f" .. i]
      t.pli_:SetRotation(plie and math.pi / 2 or 0)
      y = y + 31
      if plie then for _, x in ipairs(r) do if x[3] then x[4] = x[3].itemID connus[x[1] * 1000 + x[2]] = x[4] end end end
      for n, x in ipairs(plie and {} or r) do if not x.saut then
        local b, o = case(x[1], x[2]), x[3]
        if o then x[4] = o.itemID end
        b.op = 1
        pose(b, n, y)
        b.libre:SetText("")
        local cle = x[1] * 1000 + x[2]
        if o then
          b.vue.Met(o.iconFileID, o.quality, not liste and o.stackCount or nil)
          local etat, valeur = B.UsageSac(x[1], x[2], o)
          B.MarqueObjet(b.vue, etat, valeur)
          if liste then
            b.titre_:SetText(o.itemName or C_Item.GetItemNameByID(o.itemID) or "") b.titre_:SetTextColor(B.Qualite(o.quality or 1))
            -- En liste, le niveau requis s'écrit en toutes lettres, à la place du nombre.
            local niv = etat == "niveau" and B.db.marquesObjets and (o.stackCount or 1) < 2
            b.combien:SetText(niv and "niv. " .. valeur or (o.stackCount or 1) > 1 and o.stackCount or "")
            if niv then b.vue.marque_:Hide() b.combien:SetTextColor(B.AMBRE[1], B.AMBRE[2], B.AMBRE[3]) else b.combien:SetTextColor(.82, .88, .91) end
          end
          b.vue.eteint = o.isLocked b.vue.Eveil(b:IsMouseOver() and 1 or 0)
          connus[cle] = o.itemID
          -- Une recherche effacée ramène des objets déjà là : seule une vraie arrivée brille.
          if ordre and avant and avant[cle] ~= o.itemID then brille(b) end
        else b.vue.Met(nil) b.titre_:SetText("") b.combien:SetText("") b.op = b.op * .5 end
        if b.Cooldown then local d, t2, a = C_Container.GetContainerItemCooldown(x[1], x[2]) CooldownFrame_Set(b.Cooldown, d, t2, a) end
      end end
      local n = plie and 0 or #r
      -- La place libre reste visible même quand toutes les familles sont repliées : c'est là qu'on dépose.
      if r.vide then
        n = n + 1
        local b = case(r.vide[1], r.vide[2])
        b.op = liste and 1 or .6
        pose(b, n, y)
        b.vue.Met(nil) b.libre:SetText(liste and "" or "+") b.titre_:SetText("Place libre") b.titre_:SetTextColor(.62, .69, .74) b.combien:SetText(libres) b.combien:SetTextColor(.82, .88, .91)
        if b.Cooldown then b.Cooldown:Hide() end
      end
      y = y + math.ceil(n / colonnes) * pasY + 15
      rang = rang + 1
    end
  end
  ordre = rangees
  local rien = y == 0
  f.rien:SetShown(rien) if rien then y = 60 end
  for _, b in pairs(cases) do if not vues[b] then b:Hide() end end
  for _, b in pairs(bandes) do if not vues[b] then b:Hide() end end
  f.place:SetText(reserves > 0 and libres .. (libres > 1 and " libres + " or " libre + ") .. reserves .. (reserves > 1 and " réservées" or " réservée") or libres .. (libres > 1 and " places libres" or " place libre"))
  if libres < 4 then f.place:SetTextColor(1, .5, .45) f.jauge:SetStatusBarColor(.95, .43, .46) else f.place:SetTextColor(.82, .88, .91) f.jauge:SetStatusBarColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) end
  f.jauge:SetMinMaxValues(0, math.max(1, total))
  local plein = total - libres
  B.Tween(f.jauge, "m_v", neuf and 0 or f.jauge.m_v or plein, plein, .4, function(_, v) f.jauge:SetValue(v) end)
  f.or_:SetText(B.Argent(GetMoney()))
  -- Beaucoup d'objets : la vue défile. Elle rétrécit à peine, les noms restent lisibles.
  local l, corps = liste and LL * 2 + 16 or LARGEUR, math.min(y, liste and 760 or 840)
  -- À sa place d'origine, la fenêtre s'arrête sous la minicarte.
  local m, base = Minimap, f:GetParent():GetParent()
  if not B.db.places.fen_sacs and m and m:IsVisible() and m:GetBottom() and base:GetBottom() then
    local e, k = base:GetEffectiveScale(), m:GetEffectiveScale()
    if m:GetRight() * k > (base:GetRight() - 30 - l) * e and m:GetTop() * k > (base:GetTop() + base:GetBottom()) * e / 2 then
      corps = math.max(math.min(corps, 260), math.min(corps, m:GetBottom() * k / e - base:GetBottom() - 84 - 176 - 30))
    end
  end
  local h = 142 + corps + 34
  f.zone.Fenetre(l, corps) f.zone.Hauteur(y)
  f:SetSize(l, h)
  f:GetParent():SetSize(l, h)
  f:GetParent().plafond = 900 f:GetParent().Ajuste()
end

B.ModuleFenetre("sacs", function()
  local G = B.GLACE
  -- Ces pages libèrent la place des sacs ; le marchand reprend l'affichage de l'argent.
  local function voisines() for _, k in ipairs({ "perso", "metiers", "marchand" }) do local p = B.fenetres[k] if p then p.Rafraichit() end end if B.CarteDecale then B.CarteDecale() C_Timer.After(.5, B.CarteDecale) end end
  f = B.Fen({ cle = "sacs", titre = "Sacs", l = LARGEUR, h = 400, point = "BOTTOMRIGHT", x = -30, y = 84, maj = B.Garde("sacs", maj),
    evs = { "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY", "GET_ITEM_INFO_RECEIVED" },
    ouvre = voisines,
    ferme = function() f.chercher:SetText("") f.chercher:ClearFocus() filtre = "" f.zone.Haut() connus, ordre = nil, nil rapide = 1 recents = {} f.filtres.Va(1, true) voisines() if B.SacsOuverts() then CloseAllBags() end end })
  -- Voile propre à la fenêtre : l'en-tête se lit sur n'importe quel décor.
  local nuit = f:CreateTexture(nil, "BACKGROUND", nil, -7) nuit:SetTexture(B.IMG .. "nuit") nuit:SetPoint("TOPLEFT", -120, 90) nuit:SetPoint("BOTTOMRIGHT", 90, -80) nuit:SetVertexColor(.014, .02, .03, .62)
  f.zone = B.Zone(f, LARGEUR, 10) f.zone:SetPoint("TOPLEFT", 0, -142) f.corps = f.zone.c
  f.jauge = B.BarreRonde(f, G, nil, 30) f.jauge.fond:SetVertexColor(1, 1, 1, .16) f.jauge:SetSize(120, 6) f.jauge:SetPoint("TOPLEFT", 104, -21)
  f.place = B.Texte(f, 18, "LEFT") f.place:SetPoint("LEFT", f.jauge, "RIGHT", 12, 0)
  f.chercher = B.Recherche(f, 264, function(t) filtre = B.Pli(t) ordre = nil f.zone.Haut() f.Rafraichit() end) f.chercher:SetPoint("TOPLEFT", 2, -56)
  B.Bouton(f, 110, 32, "Ranger", function() refaire = GetTime() + 3 C_Container.SortBags() end):SetPoint("TOPRIGHT", -2, -56)
  -- Familles, liste avec les noms ou places fixes, au choix. Le bouton annonce la vue suivante.
  local vue_ vue_ = B.Bouton(f, 124, 32, "", function() if InCombatLockdown() then return end local v = B.db.sacsVue B.db.sacsVue = v == nil and "liste" or v == "liste" and "fixe" or nil ordre = nil vue_.Nomme() f.zone.Haut() f.Rafraichit() end)
  vue_:SetPoint("TOPRIGHT", -120, -56) f.bvue = vue_
  function vue_.Nomme() local v = B.db.sacsVue vue_.t:SetText(v == nil and "Liste" or v == "liste" and "Places fixes" or "Familles") end vue_.Nomme()
  local noms = {} for i, x in ipairs(FILTRES) do noms[i] = x[1] end
  f.filtres = B.Segments(f, noms, function(i) rapide = i ordre = nil f.zone.Haut() f.Rafraichit() end, 15) f.filtres:SetPoint("TOPLEFT", 2, -100) f.filtres.Va(1, true)
  f.rien = B.Texte(f.corps, 17, "CENTER") f.rien:SetPoint("TOP", 0, -20) f.rien:SetText("Aucun objet ici.") f.rien:SetTextColor(.7, .77, .82) f.rien:Hide()
  local ligne = B.Lumiere(f, "fuite", LARGEUR, 2, { 1, 1, 1 }, .16) ligne:SetPoint("BOTTOMRIGHT", 0, 34) ligne:SetTexCoord(1, 0, 0, 1)
  f.or_ = B.Texte(f, 20, "RIGHT", "SemiBold") f.or_:SetPoint("BOTTOMRIGHT", -6, 0)
  -- Les sacs du jeu continuent de s'ouvrir et de se fermer, sans se voir. La carte suit leur état.
  local jeu = { ContainerFrameCombinedBags }
  for i = 1, 13 do jeu[#jeu + 1] = _G["ContainerFrame" .. i] end
  for _, w in ipairs(jeu) do B.Fantome(w) end
  function B.SacsOuverts() for _, w in ipairs(jeu) do if w:IsShown() then return true end end return false end
  -- La petite fenêtre « combien en prendre ? » du jeu passerait derrière nos sacs.
  if StackSplitFrame then StackSplitFrame:SetFrameStrata("FULLSCREEN_DIALOG") end
  prepare(true)
  local garnit = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED" }) do garnit:RegisterEvent(n) end
  garnit:SetScript("OnEvent", B.Garde("cases des sacs", function() prepare() end))
  local prevu
  local function suit()
    if prevu then return end
    prevu = true
    C_Timer.After(0, B.Garde("suivi des sacs", function() prevu = false f.temoin:SetShown(B.SacsOuverts()) end))
  end
  for _, n in ipairs({ "OpenAllBags", "CloseAllBags", "ToggleAllBags", "ToggleBackpack", "OpenBackpack", "CloseBackpack", "ToggleBag", "OpenBag", "CloseBag" }) do if _G[n] then hooksecurefunc(n, suit) end end
end)
