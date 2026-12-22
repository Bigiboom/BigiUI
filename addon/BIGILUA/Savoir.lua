local _, B = ...
-- Grimoire : les familles de sorts à gauche, les sorts en cartes. Clic : lancer. Glisser : poser sur une barre.
local JOUEUR, FAMILIER = Enum.SpellBookSpellBank.Player, Enum.SpellBookSpellBank.Pet
B.ModuleFenetre("grimoire", function()
  local G = B.GLACE
  local f, choix, filtre = nil, 1, ""
  local function familles()
    local l = {}
    for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
      local s = C_SpellBook.GetSpellBookSkillLineInfo(i)
      if s and not s.shouldHide and s.numSpellBookItems > 0 then l[#l + 1] = { nom = s.name, icone = s.iconID, de = s.itemIndexOffset + 1, a = s.itemIndexOffset + s.numSpellBookItems, banque = JOUEUR } end
    end
    local n = C_SpellBook.HasPetSpells()
    if n and n > 0 then l[#l + 1] = { nom = "Familier", icone = "paw-print", de = 1, a = n, banque = FAMILIER } end
    return l
  end
  local function sorts(fam)
    local l = {}
    for _, k in ipairs(filtre == "" and { fam[choix] } or fam) do
      for i = k.de, k.a do
        local s = C_SpellBook.GetSpellBookItemInfo(i, k.banque)
        if s and s.name and (filtre == "" or s.name:lower():find(filtre, 1, true)) then
          local futur = s.itemType == Enum.SpellBookItemType.FutureSpell
          l[#l + 1] = { i = i, banque = k.banque, nom = s.name, icone = s.iconID, id = s.spellID, passif = s.isPassive, futur = futur, sous = futur and "Niveau " .. (C_SpellBook.GetSpellBookItemLevelLearned(i, k.banque) or "?") or s.isPassive and "Passif" or s.subName or "" }
        end
      end
    end
    -- Ce que tu sais lancer d'abord, puis le passif, puis ce qui reste à apprendre.
    local function poids(s) return s.futur and 3 or s.passif and 2 or 1 end
    table.sort(l, function(a, b) local x, y = poids(a), poids(b) if x ~= y then return x < y end return a.i < b.i end)
    return l
  end
  local function maj(_, neuf)
    local fam = familles()
    if not fam[choix] then choix = 1 end
    if not fam[1] then return end
    f.familles.Donne(fam)
    f.sorts.Donne(sorts(fam), neuf)
  end
  f = B.Fen({ cle = "grimoire", titre = "Grimoire", scene = "plein", maj = B.Garde("grimoire", maj), evs = { "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_LEVEL_UP" } })
  local br = f.Bloc(300, 34, "TOPLEFT", 1290, -196, { dx = 60, delai = .15 })
  B.Recherche(br, 300, function(t) filtre = t maj(nil, true) end):SetPoint("TOPLEFT")
  -- Les écoles : un sommaire en grandes lettres.
  local bf = f.Bloc(430, 640, "TOPLEFT", 118, -262, { dx = -80, delai = .05 })
  f.familles = B.Liste(bf, 430, 640, 64, function(r)
    r.lame = CreateFrame("Frame", nil, r) r.lame:SetPoint("LEFT", 0, 0) r.lame:SetSize(8, 38) B.Lamelle(r.lame, G[1], G[2], G[3], 1) r.lame:SetAlpha(0)
    r.g = B.Lumiere(r, "fuite", 300, 46, G, .2, "BACKGROUND") r.g:SetPoint("LEFT", 6, 0) r.g:SetAlpha(0)
    r.t = B.Texte(r, 36, "LEFT", "Light") r.t:SetSize(300, 44) r.t:SetWordWrap(false)
    r.n = B.Texte(r, 17, "LEFT") r.n:SetPoint("LEFT", r.t, "LEFT", 0, 0) r.n:SetTextColor(.78, .85, .89)
    r.m_s = 0
    function r.Choix(_, v) r.t:SetPoint("LEFT", 4 + 26 * v, 0) local a = math.max(0, math.min(1, v)) r.lame:SetAlpha(a) r.g:SetAlpha(a * .24) local k = .5 + .5 * v r.t:SetTextColor(k, k + .05 * (1 - v), k + .09 * (1 - v)) end
    r:SetScript("OnEnter", function() if r.rang ~= choix then B.Ressort(r, "m_s", .4, r.Choix) end end)
    r:SetScript("OnLeave", function() if r.rang ~= choix then B.Ressort(r, "m_s", 0, r.Choix) end end)
    r:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) choix = r.rang filtre = "" maj(nil, true) end)
  end, function(r, d, k)
    r.rang = k
    r.t:SetText(d.nom)
    r.n:SetPoint("LEFT", r.t, "LEFT", (r.t:GetStringWidth() or 100) + 14, -8) r.n:SetText(d.a - d.de + 1)
    B.Ressort(r, "m_s", k == choix and filtre == "" and 1 or 0, r.Choix)
  end, 1, 6)
  f.familles:SetPoint("TOPLEFT")
  local function bulle(r) GameTooltip:SetOwner(r, "ANCHOR_RIGHT") GameTooltip:SetSpellBookItem(r.donnee.i, r.donnee.banque) GameTooltip:Show() end
  -- Les sorts : l'image coule dans la lamelle.
  local bs = f.Bloc(1210, 690, "TOPLEFT", 540, -262, { duree = .3, prof = -6 })
  f.sorts = B.Liste(bs, 1210, 690, 84, function(r)
    r.fond = B.Lamelle(r, .04, .055, .075, .7)
    B.Survol(r, nil, .24)
    r.c = B.Case(r, 104, 84) r.c:SetPoint("LEFT")
    local ombre = r.c:CreateTexture(nil, "ARTWORK", nil, 4) ombre:SetTexture(B.BLANC) ombre:SetPoint("TOPRIGHT") ombre:SetPoint("BOTTOMRIGHT") ombre:SetWidth(70) ombre:AddMaskTexture(r.c.m)
    ombre:SetGradient("HORIZONTAL", CreateColor(.05, .075, .1, 0), CreateColor(.05, .075, .1, .96))
    r.t = B.Texte(r, 19, "LEFT") r.t:SetPoint("TOPLEFT", 112, -20) r.t:SetSize(r.large - 135, 22) r.t:SetWordWrap(false)
    r.s = B.Texte(r, 17, "LEFT") r.s:SetPoint("TOPLEFT", 107, -46) r.s:SetTextColor(.6, .68, .73)
    r.passe = B.Reflet(r, r.large, 84, B.Masque(r))
    local function zoom(_, v) r.c.i:SetTexCoord(.08 + .06 * v, .92 - .06 * v, .16 + .05 * v, .84 - .05 * v) end
    function r.Vif(v) B.Allume(r, v) B.Ressort(r, "m_i", v, zoom) if v > 0 then r.passe() end end
    r:RegisterForDrag("LeftButton")
    local function prend() local d = r.donnee if d and not d.futur and not d.passif and not InCombatLockdown() then C_SpellBook.PickupSpellBookItem(d.i, d.banque) end end
    r:SetScript("OnDragStart", prend)
    r:HookScript("OnEnter", function()
      local d = r.donnee
      if not d then return end
      if InCombatLockdown() or d.futur or d.passif then r.Vif(1) bulle(r) return end
      B.Prise(r, { type1 = "spell", spell = d.id, entre = function() r.Vif(1) bulle(r) end, sort = function() r.Vif(0) GameTooltip:Hide() end, glisse = prend, roule = f.sorts.Roule })
    end)
    r:HookScript("OnLeave", function() local d = r.donnee if InCombatLockdown() or d and (d.futur or d.passif) then r.Vif(0) GameTooltip:Hide() end end)
  end, function(r, d)
    r.c.Met(d.icone) r.c.i:SetDesaturated(d.futur) r.opacite = d.futur and .42 or 1
    r.t:SetText(d.nom) r.s:SetText(d.sous)
  end, 3, 12, true)
  f.sorts:SetPoint("TOPLEFT")
  B.Origine(f, SpellbookMicroButton)
end)

-- Talents : trois courants de lumière. On avance de gauche à droite, chaque point allume la suite.
-- Clic gauche : ajouter un point. Clic droit : le reprendre. Rien n'est définitif avant « Valider ».
B.ModuleFenetre("talents", function()
  local G = B.GLACE
  local X0, LARGE, HAUT, YN = 384, 1270, 258, 214
  local COULEURS = {}
  for i = 1, 3 do COULEURS[i] = select(2, B.Spe(i)) end
  -- Le lieu derrière les talents est celui de l'arbre regardé. Il ne change que si la souris y reste.
  local montre, vise, depuis = nil, nil, 0
  local function lieu(i, sens) if montre == i then return end montre = i local e, c = B.Spe(i) e[2] = .46 B.Fond(e, sens, c) end
  local f, noeuds, traits, courants, groupe = nil, {}, {}, {}, 1
  local config, neuve
  local function definition(n)
    local e = n.activeEntry and n.activeEntry.entryID or n.nextEntry and n.nextEntry.entryID or n.entryIDs[1]
    local i = e and C_Traits.GetEntryInfo(config, e)
    return i and i.definitionID and C_Traits.GetDefinitionInfo(i.definitionID)
  end
  local function permis() return not InCombatLockdown() and groupe == C_SpecializationInfo.GetActiveSpecGroup() end
  local function bulle(b)
    local n, d = b.n, definition(b.n)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    if d and d.spellID then GameTooltip:SetSpellByID(d.spellID) elseif d then GameTooltip:SetText(d.overrideName or "", 1, 1, 1) end
    GameTooltip:AddLine("Rang " .. n.currentRank .. " sur " .. n.maxRanks, .557, .863, .91)
    if not n.meetsEdgeRequirements then GameTooltip:AddLine("Il manque le talent relié.", 1, .5, .45) elseif not n.isAvailable then GameTooltip:AddLine("Pas assez de points dans cet arbre.", 1, .5, .45) end
    GameTooltip:Show()
  end
  -- Le chemin d'un talent : ce qui y mène reste éclairé, le reste recule.
  local function chemin(b)
    local vus, n = {}, 0
    if b then
      local function remonte(x) if vus[x] then return end vus[x] = true n = n + 1 for _, t in ipairs(traits) do if t.l:IsShown() and t.b == x then t.vu = true remonte(t.a) end end end
      for _, t in ipairs(traits) do t.vu = false end
      remonte(b)
    end
    local net_ = n < 2
    for _, x in ipairs(noeuds) do if x:IsShown() then local v = (net_ or vus[x]) and 1 or .4 if (x.m_d or 1) ~= v then B.Tween(x, "m_d", x.m_d or 1, v, .12, function(_, q) x:SetAlpha(q) end) end end end
    for _, t in ipairs(traits) do t.l:SetAlpha((net_ or t.vu) and 1 or .3) t.l:SetThickness(not net_ and t.vu and 4 or t.actif and 3 or 2) end
  end
  local maj
  local function noeud(i)
    local b = noeuds[i]
    if b then return b end
    b = CreateFrame("Button", nil, f.arbre)
    b:SetSize(50, 50)
    b:SetFrameLevel(f.arbre:GetFrameLevel() + 4)
    b.c = CreateFrame("Frame", nil, b) b.c:SetSize(50, 50) b.c:SetPoint("CENTER")
    b.halo = B.Lumiere(b.c, "lueur", 124, 124, G, 1, "BACKGROUND") b.halo:SetPoint("CENTER")
    local nuit = B.Image(b.c, "rond", 48, "BORDER") nuit:SetPoint("CENTER") nuit:SetVertexColor(.03, .045, .06, 1)
    b.i = b.c:CreateTexture(nil, "ARTWORK") b.i:SetSize(40, 40) b.i:SetPoint("CENTER") b.i:SetTexCoord(.08, .92, .08, .92) B.Rond(b.i)
    b.o = B.Image(b.c, "orbite", 50, "OVERLAY") b.o:SetPoint("CENTER")
    b.tour = B.Lumiere(b.c, "orbitefuite", 62, 62, G, 1, "OVERLAY", 2) b.tour:SetPoint("CENTER") b.tour:SetAlpha(0)
    b.onde = B.Lumiere(b.c, "orbite", 50, 50, G, 1, "OVERLAY", 3) b.onde:SetPoint("CENTER") b.onde:SetAlpha(0)
    b.t = B.Texte(b.c, 16, "CENTER", "SemiBold") b.t:SetPoint("LEFT", b.c, "RIGHT", 1, -14) b.t:SetSize(40, 20)
    b.verrou = B.Image(b.c, "cadenas", 17, "OVERLAY") b.verrou:SetPoint("CENTER", 15, 15) b.verrou:SetVertexColor(.8, .86, .9)
    -- Pastille sombre sous le rang : il se lit même posé sur un lien.
    local pas = CreateFrame("Frame", nil, b.c) pas:SetSize(46, 22) pas:SetPoint("CENTER", b.t, "CENTER") pas:SetFrameLevel(b.c:GetFrameLevel()) B.Lamelle(pas, .015, .02, .03, .92)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local function taille(_, v) b.c:SetScale((b.gros or 1) * (1 + .2 * v)) b.tour:SetAlpha(math.max(0, math.min(1, v))) end
    b:SetScript("OnEnter", function() b.vise = true b:SetFrameLevel(f.arbre:GetFrameLevel() + 9) B.Ressort(b, "m_z", 1, taille, 420, 18) chemin(b) bulle(b) end)
    b:SetScript("OnLeave", function() b.vise = false b:SetFrameLevel(f.arbre:GetFrameLevel() + 4) B.Ressort(b, "m_z", 0, taille, 300, 24) chemin() GameTooltip:Hide() end)
    function b.Entre(_, v) b:SetAlpha(v) b:SetPoint("CENTER", f.arbre, "TOPLEFT", b.px + 46 * (1 - v), -b.py) end
    b:SetScript("OnClick", B.Garde("talent", function(_, bouton)
      if not permis() then return end
      local n, fait = b.n, nil
      if bouton == "RightButton" then fait = n.canRefundRank and C_Traits.RefundRank(config, n.ID)
      elseif n.canPurchaseRank then if #n.entryIDs > 1 and not n.activeEntry then fait = C_Traits.SetSelection(config, n.ID, n.entryIDs[1]) else fait = C_Traits.PurchaseRank(config, n.ID) end end
      if fait then
        -- Une onde part du talent.
        for i, t in ipairs(courants) do if b.py > (i - 1) * HAUT and b.py <= i * HAUT then lieu(i, 0) B.Tween(t, "m_b", 1, 0, 1.1, function(_, v) t.brume:SetAlpha(.15 + .5 * v) end) end end
        B.Tween(b, "m_e", 0, 1, .6, function(_, v) b.onde:SetSize(50 + 90 * v, 50 + 90 * v) b.onde:SetAlpha((1 - v) * (bouton == "RightButton" and .4 or 1)) end)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) f.Rafraichit() bulle(b)
      end
    end))
    noeuds[i] = b
    return b
  end
  local function courant(i)
    local t = courants[i]
    if t then return t end
    t = f.Bloc(1500, HAUT, "TOPLEFT", 0, -YN - (i - 1) * HAUT, { dx = -60, delai = .06 + i * .07 })
    t.c = COULEURS[(i - 1) % 3 + 1]
    -- Le territoire de l'arbre : une lame à peine teintée.
    local terre = CreateFrame("Frame", nil, t) terre:SetSize(LARGE + 180, HAUT - 18) terre:SetPoint("LEFT", X0 - 90, 0) terre:SetFrameLevel(t:GetFrameLevel()) B.Lamelle(terre, .02 + t.c[1] * .07, .025 + t.c[2] * .07, .035 + t.c[3] * .07, .74)
    t.brume = B.Lumiere(t, "lueur", 1500, 400, t.c, .15, "BACKGROUND") t.brume:SetPoint("CENTER", t, "LEFT", 420, 0)
    t.n = B.Texte(t, 74, "LEFT", "Light") t.n:SetPoint("LEFT", 118, 18) t.n:SetTextColor(t.c[1], t.c[2], t.c[3])
    t.t = B.Texte(t, 20, "LEFT") t.t:SetPoint("LEFT", 122, -34) t.t:SetTextColor(.82, .87, .9)
    t.lit = B.Lumiere(t, "trait", LARGE + 60, 3, { .6, .75, .85 }, .2, "BORDER") t.lit:SetPoint("LEFT", X0 - 30, 0)
    t.vif = CreateFrame("Frame", nil, t) t.vif:SetPoint("LEFT", X0 - 30, 0) t.vif:SetSize(1, 40)
    local a = B.Lumiere(t.vif, "eclat", 1, 3, t.c, .95, "BORDER") a:ClearAllPoints() a:SetPoint("LEFT") a:SetPoint("RIGHT") a:SetHeight(3)
    t.tete = B.Lumiere(t.vif, "point", 60, 60, t.c, 1, "ARTWORK") t.tete:SetPoint("CENTER", t.vif, "RIGHT")
    courants[i] = t
    return t
  end
  function maj(_, neuf)
    neuve = neuf
    config = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(groupe)
    local info = config and C_Traits.GetConfigInfo(config)
    local arbre = info and info.treeIDs[1]
    if not arbre then f.detail:SetText("Talents indisponibles pour l'instant.") return end
    local l, y0, y1 = {}, 1e9, -1e9
    for _, id in ipairs(C_Traits.GetTreeNodes(arbre)) do
      local n = C_Traits.GetNodeInfo(config, id)
      if n and n.isVisible and n.ID ~= 0 and #n.entryIDs > 0 then l[#l + 1] = n y0, y1 = math.min(y0, n.posY), math.max(y1, n.posY) end
    end
    -- L'arbre du jeu est couché : ses étages deviennent la distance parcourue, ses colonnes la hauteur dans le courant.
    local arbres = C_Traits.GetGroupDisplayInfoByTreeID(arbre)
    table.sort(arbres, function(a, b) return a.orderIndex < b.orderIndex end)
    local ids, bornes = {}, {}
    for i, a in ipairs(arbres) do ids[i] = a.groupID bornes[a.groupID] = { 1e9, -1e9, i } end
    local function de(n) for _, g in ipairs(n.groupIDs) do if bornes[g] then return bornes[g] end end end
    for _, n in ipairs(l) do local b = de(n) if b then b[1], b[2] = math.min(b[1], n.posX), math.max(b[2], n.posX) end end
    local pose = {}
    for i, n in ipairs(l) do
      local b, g = noeud(i), de(n) or { n.posX, n.posX + 1, 1 }
      local c = COULEURS[(g[3] - 1) % 3 + 1]
      local colonne = (n.posX - g[1]) / math.max(1, g[2] - g[1]) - .5
      local y = (g[3] - .5) * HAUT + colonne * (HAUT - 84)
      local x = X0 + 30 + (n.posY - y0) / math.max(1, y1 - y0) * (LARGE - 60) - colonne * (HAUT - 74) * B.PENTE
      b.n, b.px, b.py, pose[n.ID] = n, x, y, b
      b:ClearAllPoints()
      if neuf then B.Tween(b, "m_a", 0, 1, .2, b.Entre, (x - X0) / LARGE * .1) b.Entre(nil, 0) else b.Entre(nil, 1) end
      local d = definition(n)
      b.i:SetTexture(d and (d.overrideIcon or d.spellID and C_Spell.GetSpellTexture(d.spellID)))
      local pris, plein = n.currentRank > 0, n.currentRank >= n.maxRanks
      local ouvert = pris or n.canPurchaseRank
      b.pris, b.pret = pris, not pris and n.canPurchaseRank
      b.i:SetDesaturated(not ouvert) b.i:SetAlpha(pris and 1 or ouvert and .92 or .55)
      b.verrou:SetShown(not ouvert)
      b.halo:SetVertexColor(c[1], c[2], c[3], pris and (plein and .62 or .42) or 0)
      b.tour:SetVertexColor(c[1], c[2], c[3]) b.onde:SetVertexColor(c[1], c[2], c[3])
      if pris then b.o:SetVertexColor(c[1], c[2], c[3]) elseif ouvert then b.o:SetVertexColor(.8, .87, .92) else b.o:SetVertexColor(.6, .75, .85) end
      b.oa = pris and 1 or ouvert and .7 or .3 b.o:SetAlpha(b.oa)
      b.t:SetText(n.currentRank .. "/" .. n.maxRanks)
      if plein then b.t:SetTextColor(c[1], c[2], c[3]) elseif ouvert then b.t:SetTextColor(.92, .95, .97) else b.t:SetTextColor(.58, .65, .7) end
      b.gros = n.maxRanks == 1 and 1.28 or 1.12 b.c:SetScale(b.gros)
      b:Show()
    end
    for i = #l + 1, #noeuds do noeuds[i]:Hide() end
    local k = 0
    for _, n in ipairs(l) do for _, e in ipairs(n.visibleEdges) do
      local a, b = pose[n.ID], pose[e.targetNode]
      if a and b then
        k = k + 1
        local t = traits[k]
        if not t then t = { l = f.arbre:CreateLine(nil, "BACKGROUND", nil, 1), g = B.Lumiere(f.arbre, "point", 26, 26, G, 1, "BORDER") } traits[k] = t end
        local c = COULEURS[(de(n) or { 0, 0, 1 })[3]] or COULEURS[1]
        t.a, t.b, t.actif = a, b, e.isActive
        t.l:SetThickness(e.isActive and 3 or 2)
        if e.isActive then t.l:SetColorTexture(c[1], c[2], c[3], .9) else t.l:SetColorTexture(.44, .54, .6, .9) end
        t.g:SetVertexColor(c[1], c[2], c[3], 1) t.g:SetAlpha(0)
        t.l:SetStartPoint("TOPLEFT", f.arbre, a.px, -a.py) t.l:SetEndPoint("TOPLEFT", f.arbre, b.px, -b.py)
        t.l:Show() t.g:Show()
      end
    end end
    for i = k + 1, #traits do traits[i].actif = false traits[i].l:Hide() traits[i].g:Hide() end
    for _, b in ipairs(noeuds) do b.m_d = 1 end
    for _, b in ipairs(noeuds) do if b.vise and b:IsShown() then chemin(b) end end
    local depense = {}
    for _, g in ipairs(#ids > 0 and C_Traits.GetGroupCurrencyInfo(config, ids) or {}) do depense[g.traitNodeGroupID] = g.currencyInfos[1] and g.currencyInfos[1].spent or 0 end
    for i, a in ipairs(arbres) do
      local t, n = courant(i), depense[a.groupID] or 0
      t.t:SetText(a.displayName) t.n:SetText(n)
      -- Le courant avance jusqu'à l'étage ouvert par les points dépensés.
      local but = math.max(1, math.min(1, n / 31) * LARGE)
      B.Tween(t, "m_l", neuf and 1 or t.m_l or but, but, .9, function(_, v) t.vif:SetWidth(math.max(1, v)) t.tete:SetAlpha(math.min(1, v / 40)) end, neuf and .25 or 0)
    end
    local m = C_Traits.GetTreeCurrencyInfo(config, arbre, false)[1]
    local reste = m and m.quantity or 0
    f.detail:SetText(reste == 0 and "Aucun point à placer" or reste == 1 and "1 point à placer" or reste .. " points à placer")
    if reste > 0 then f.detail:SetTextColor(B.OR[1], B.OR[2], B.OR[3]) else f.detail:SetTextColor(.82, .88, .91) end
    local attente = C_Traits.ConfigHasStagedChanges(config)
    f.valider:SetShown(attente) f.annuler:SetShown(attente)
    f.activer:SetShown(groupe ~= C_SpecializationInfo.GetActiveSpecGroup())
    f.segments:SetShown((GetNumSpecGroups() or 1) > 1)
  end
  f = B.Fen({ cle = "talents", titre = "Talents", scene = "plein", ouvre = function() montre, vise = B.MaSpe(), nil groupe = C_SpecializationInfo.GetActiveSpecGroup() or 1 f.segments.Va(groupe, true) end, maj = B.Garde("talents", maj),
    evs = { "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED" } })
  local bs = f.Bloc(500, 40, "TOPLEFT", 122, -178, { dx = -50, delai = .06 })
  f.segments = B.Segments(bs, { "Principale", "Secondaire" }, function(i) groupe = i maj(nil, true) end)
  f.segments:SetPoint("TOPLEFT")
  f.activer = B.Bouton(bs, 170, 34, "Activer celle-ci", function() if not InCombatLockdown() then C_SpecializationInfo.SetActiveSpecGroup(groupe) end end, true) f.activer:SetPoint("LEFT", f.segments, "RIGHT", 40, 0)
  f.arbre = f.Bloc(1700, 780, "TOPLEFT", 0, -YN, { duree = .2, prof = -7 })
  -- Les liens passent devant les territoires.
  f.arbre:SetFrameLevel(f:GetFrameLevel() + 4)
  local bv = f.Bloc(300, 40, "TOPLEFT", 1250, -132, { delai = .1 })
  f.valider = B.Bouton(bv, 150, 38, "Valider", function() if not InCombatLockdown() then C_Traits.CommitConfig(config) f.Rafraichit() end end, true) f.valider:SetPoint("RIGHT")
  f.annuler = B.Bouton(bv, 120, 38, "Annuler", function() C_Traits.RollbackConfig(config) f.Rafraichit() end) f.annuler:SetPoint("RIGHT", -162, 0)
  -- La vie des courants : une impulsion parcourt les liens actifs, les talents à portée respirent, l'anneau tourne sous la souris.
  local t = 0
  f.arbre:SetScript("OnUpdate", B.Garde("courants", function(_, dt)
    t = t + dt
    local x, y = B.Souris(f)
    local v = x > 90 and x < 1700 and math.floor((1080 - y - YN) / HAUT) + 1 or nil
    if v and (v < 1 or v > 3) then v = nil end
    if v ~= vise then vise, depuis = v, t elseif v and v ~= montre and t - depuis > .28 then lieu(v, v > (montre or 1) and 1 or -1) end
    if not B.db.anims then return end
    for i, x in ipairs(traits) do
      if x.actif then
        local v = (t * .55 + i * .37) % 1.6
        if v < 1 then x.g:SetPoint("CENTER", f.arbre, "TOPLEFT", x.a.px + (x.b.px - x.a.px) * v, -(x.a.py + (x.b.py - x.a.py) * v)) x.g:SetAlpha(math.sin(v * math.pi)) else x.g:SetAlpha(0) end
      end
    end
    for i, b in ipairs(noeuds) do
      if b.pret then b.o:SetAlpha(.62 + .38 * math.sin(t * 2.2 + i)) end
      if b.vise then b.tour:SetRotation(-t * 4) end
    end
    for i, c in ipairs(courants) do local s = 56 + 12 * math.sin(t * 2 + i) c.tete:SetSize(s, s) end
  end))
  B.Origine(f, TalentMicroButton)
end)
