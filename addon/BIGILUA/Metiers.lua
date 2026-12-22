local _, B = ...
-- Métiers : l'objet au centre, ses composants en orbite. Fabriquer les fait converger.
local TS = C_TradeSkillUI
-- Le sort qui ouvre un métier porte presque toujours son nom ; ces exceptions viennent du client.
local SORTS = { [186] = 2656, [182] = 1278062, [393] = 1278067, [356] = 1278068 }
local DIFFICULTE = { [0] = { 1, .56, .32 }, { .96, .86, .4 }, { .5, .86, .5 }, { .56, .6, .64 } }

B.ModuleFenetre("métiers", function()
  local f, choisie, filtre, nombre, astres = nil, nil, "", 1, {}
  local function courant()
    local i = TS.GetChildProfessionInfo()
    if not i or i.professionID == 0 then i = TS.GetBaseProfessionInfo() end
    return i and i.professionID ~= 0 and i or nil
  end
  local function appris()
    local l, p = {}, { GetProfessions() }
    for k = 1, 7 do
      if p[k] then
        local nom, image, rang, max, _, _, ligne, plus = GetProfessionInfo(p[k])
        if nom then l[#l + 1] = { nom = nom, image = image, rang = rang or 0, max = max or 0, ligne = ligne, plus = plus or 0 } end
      end
    end
    return l
  end
  -- Ouvrir un métier, c'est lancer un sort : le bouton sécurisé se pose sous la souris.
  local function ouvrable(b, d, entre, sort)
    B.Prise(b, { type1 = "spell", spell = SORTS[d.ligne] or d.nom, entre = entre, sort = sort, roule = nil })
  end
  local function recettes(p)
    local l, cats, vues = {}, {}, {}
    for _, id in ipairs(TS.GetFilteredRecipeIDs() or {}) do
      if not vues[id] and TS.IsRecipeInSkillLine(id, p.professionID) then
        local r = TS.GetRecipeInfo(id)
        vues[id] = true
        if r and r.learned and not r.isDummyRecipe and (filtre == "" or r.name:lower():find(filtre, 1, true)) then
          local c = r.categoryID and TS.GetCategoryInfo(r.categoryID)
          local nom = c and c.name or "Autres"
          if not cats[nom] then cats[nom] = { nom = nom, ordre = c and c.uiOrder or 999, l = {} } l[#l + 1] = cats[nom] end
          table.insert(cats[nom].l, { id = id, nom = r.name, image = r.icon, dif = r.relativeDifficulty or 3, n = TS.GetCraftableCount(id) or 0, r = r })
        end
      end
    end
    table.sort(l, function(a, b) if a.ordre ~= b.ordre then return a.ordre < b.ordre end return a.nom < b.nom end)
    local plat = {}
    for _, c in ipairs(l) do
      table.sort(c.l, function(a, b) if (a.n > 0) ~= (b.n > 0) then return a.n > 0 end if a.dif ~= b.dif then return a.dif < b.dif end return a.nom < b.nom end)
      plat[#plat + 1] = { tete = c.nom, nb = #c.l }
      for _, r in ipairs(c.l) do plat[#plat + 1] = r end
    end
    return plat
  end
  local RAYON = 236
  local function place(a, v)
    -- « v » : 1 à sa place sur l'orbite, 0 au centre.
    local an = a.angle + (1 - v) * 1.1
    a.x_, a.y_ = math.cos(an) * RAYON * v, math.sin(an) * RAYON * v
    a:SetPoint("CENTER", f.ciel, "CENTER", a.x_, a.y_)
    a.fil:SetStartPoint("CENTER", f.ciel, a.x_ * .3, a.y_ * .3) a.fil:SetEndPoint("CENTER", f.ciel, a.x_ * .84, a.y_ * .84)
  end
  local function astre(k)
    local a = astres[k]
    if a then return a end
    a = CreateFrame("Button", nil, f.ciel)
    a:SetSize(78, 78)
    a.fil = f.ciel:CreateLine(nil, "BACKGROUND", nil, 2) a.fil:SetThickness(2)
    a.halo = B.Lumiere(a, "lueur", 170, 170, B.GLACE, .4, "BACKGROUND") a.halo:SetPoint("CENTER")
    a.c = B.Case(a, 70) a.c:SetPoint("CENTER")
    a.t = B.Texte(a, 17, "CENTER") a.t:SetSize(150, 20) a.t:SetWordWrap(false)
    a.n = B.Texte(a, 17, "CENTER", "SemiBold") a.n:SetSize(150, 20)
    a:SetScript("OnEnter", function() B.Ressort(a, "m_z", 1, function(_, v) a.c:SetScale(1 + .14 * v) end, 420, 20) if a.id then GameTooltip:SetOwner(a, "ANCHOR_RIGHT") GameTooltip:SetItemByID(a.id) GameTooltip:Show() end end)
    a:SetScript("OnLeave", function() B.Ressort(a, "m_z", 0, function(_, v) a.c:SetScale(1 + .14 * v) end) GameTooltip:Hide() end)
    astres[k] = a
    return a
  end
  local function converge(duree)
    for _, a in ipairs(astres) do if a:IsShown() then B.Tween(a, "m_o", 1, 0, math.max(.3, duree), function(_, v) place(a, v) a:SetAlpha(math.min(1, v * 2.2)) end, 0, function(x) return x * x * x end) end end
  end
  local function moule(duree)
    local s = TS.GetRecipeOutputItemData(choisie)
    f.empreinte:SetTexture(s and s.icon) f.moule:SetScale(1)
    B.Tween(f.moule, "m_o", 0, 1, math.max(.3, duree), function(_, v) f.voit:SetHeight(math.max(1, 330 * v)) f.moule:SetAlpha(math.min(1, v * 5)) f.front:SetAlpha(1) f.objet:SetAlpha(1 - .75 * math.min(1, v * 4)) end, 0, function(x) return x end)
  end
  local function demoule(ok)
    if f.moule:GetAlpha() == 0 then return end
    f.front:SetAlpha(0)
    B.Tween(f.moule, "m_o", 0, 1, ok and .28 or .2, function(_, v) f.moule:SetScale(ok and 1 - .58 * v or 1) f.moule:SetAlpha(1 - v * v) f.objet:SetAlpha(.25 + .75 * v) end)
  end
  local function revient(retard)
    for k, a in ipairs(astres) do if a:IsShown() then a:SetAlpha(0) B.Tween(a, "m_o", 0, 1, .7, function(_, v) place(a, v) a:SetAlpha(math.min(1, v * 1.3)) end, (retard or 0) + k * .05) end end
  end
  local function detail(neuf)
    local r = choisie and TS.GetRecipeInfo(choisie)
    f.Montre(f.atelier, r ~= nil) f.Montre(f.etabli, r ~= nil)
    if not r then return end
    local s = TS.GetRecipeSchematic(choisie, false)
    local sortie = TS.GetRecipeOutputItemData(choisie)
    local q = sortie and sortie.itemID and C_Item.GetItemQualityByID(sortie.itemID)
    f.objet.c.Met(sortie and sortie.icon or r.icon, q, s and s.quantityMax) f.objet.id = sortie and sortie.itemID
    f.nom:SetText(r.name) f.nom:SetTextColor(B.Qualite(q))
    local cr, cg, cb = B.Qualite(q) if (q or 1) < 2 then cr, cg, cb = B.GLACE[1], B.GLACE[2], B.GLACE[3] end
    f.soleil:SetVertexColor(cr, cg, cb) f.orbite:SetVertexColor(cr, cg, cb) f.soleil:SetAlpha(.34) f.orbite:SetAlpha(.3)
    local utiles = {}
    for _, e in ipairs(s and s.reagentSlotSchematics or {}) do
      if (e.reagentType == Enum.CraftingReagentType.Basic or e.required) and not e.hiddenInCraftingForm and e.reagents[1] then utiles[#utiles + 1] = e end
    end
    for k, e in ipairs(utiles) do
      local a, x = astre(k), e.reagents[1]
      a.angle = math.pi / 2 - (k - 1) * 2 * math.pi / #utiles + (#utiles == 2 and math.pi / 2 or 0)
      local nom, image, a_, qa
      if x.itemID then
        nom, image, qa, a_ = C_Item.GetItemNameByID(x.itemID), C_Item.GetItemIconByID(x.itemID), C_Item.GetItemQualityByID(x.itemID), C_Item.GetItemCount(x.itemID, true, false, true)
      elseif x.currencyID then local m = C_CurrencyInfo.GetCurrencyInfo(x.currencyID) nom, image, a_ = m.name, m.iconFileID, m.quantity end
      a.id = x.itemID
      -- Le nom se place du côté extérieur : ni le cercle ni les rayons ne le traversent.
      local cx, sy = math.cos(a.angle), math.sin(a.angle)
      a.t:ClearAllPoints() a.n:ClearAllPoints()
      if math.abs(cx) > .3 then
        local d = cx > 0 and "LEFT" or "RIGHT"
        a.t:SetJustifyH(d) a.n:SetJustifyH(d) a.t:SetPoint(d, a, "CENTER", cx > 0 and 46 or -46, 11) a.n:SetPoint(d, a, "CENTER", cx > 0 and 46 or -46, -11)
      else
        a.t:SetJustifyH("CENTER") a.n:SetJustifyH("CENTER") a.t:SetPoint("CENTER", a, "CENTER", 0, sy > 0 and 72 or -50) a.n:SetPoint("CENTER", a, "CENTER", 0, sy > 0 and 51 or -71)
      end
      local assez = (a_ or 0) >= e.quantityRequired
      a.c.Met(image, qa) a.c.i:SetDesaturated(not assez)
      a.t:SetText(nom or "…") a.t:SetTextColor(B.Qualite(qa))
      a.n:SetText((assez and "|cff9fe8b0" or "|cffff8a80") .. (a_ or 0) .. "|r / " .. e.quantityRequired)
      a.halo:SetAlpha(assez and .34 or 0)
      if assez then a.fil:SetColorTexture(cr, cg, cb, .6) else a.fil:SetColorTexture(.6, .7, .78, .16) end
      a:Show() a.fil:Show()
      if not neuf and not a.m_o then a.m_o = 1 end
      if not neuf and a.m_o == 1 then place(a, 1) end
    end
    for k = #utiles + 1, #astres do astres[k]:Hide() astres[k].fil:Hide() end
    if neuf then
      f.cuit = false demoule()
      B.Tween(f.objet, "m_i", 0, 1, .55, function(_, v) f.objet:SetScale(.8 + .2 * v) f.objet:SetAlpha(v) end)
      revient()
    end
    local n = TS.GetCraftableCount(choisie) or 0
    local manque = {}
    for _, x in ipairs(TS.GetRecipeRequirements(choisie) or {}) do manque[#manque + 1] = (x.met and "|cff9fe8b0" or "|cffff8a80") .. x.name .. "|r" end
    f.besoin:SetText(#manque > 0 and "Il faut : " .. table.concat(manque, ", ") or "")
    local d = DIFFICULTE[r.relativeDifficulty or 3] or DIFFICULTE[3]
    f.chance:SetText(({ [0] = "Fait progresser à coup sûr", "Fait souvent progresser", "Fait rarement progresser", "Ne fait plus progresser" })[r.relativeDifficulty or 3] or "") f.chance:SetTextColor(d[1], d[2], d[3])
    local desc = TS.GetRecipeDescription(choisie, {}) f.desc:SetText(desc or "")
    local ench = r.isEnchantingRecipe or s and s.recipeType == Enum.TradeskillRecipeType.Enchant
    nombre = math.max(1, math.min(nombre, math.max(1, n)))
    f.nb:SetText(nombre)
    f.compte:SetShown(not ench)
    f.faire.t:SetText(n == 0 and "Il manque des composants" or ench and "Enchanter" or nombre > 1 and "Fabriquer " .. nombre .. " fois" or "Fabriquer")
    f.faire.eteint = n == 0 or r.disabled or false f.faire.Peint()
    f.toutes.t:SetText("Tout (" .. n .. ")") f.toutes:SetShown(n > 1 and not ench)
    f.ench = ench
  end
  local function maj(_, neuf)
    if TS.IsDataSourceChanging() then return end
    local p = courant()
    local l = appris()
    f.titre:SetText(p and p.professionName or "Métiers")
    f.detail:SetText(p and p.skillLevel .. " / " .. p.maxSkillLevel .. ((p.skillModifier or 0) > 0 and "  |cff9fe8b0+" .. p.skillModifier .. "|r" or "") or #l == 0 and "aucun appris" or "")
    f.Montre(f.liste_, p ~= nil) f.Montre(f.accueil, p == nil) f.Montre(f.barre, p ~= nil)
    f.liste_:SetShown(p ~= nil) f.accueil:SetShown(p == nil) f.passage:SetShown(p ~= nil)
    for k, c in ipairs(f.cartes) do
      local d = l[k]
      c:SetShown(d ~= nil) c.d = d
      if d then c.c.Met(d.image) c.t:SetText(d.nom) c.n:SetText(d.rang .. " / " .. d.max) c.j:SetMinMaxValues(0, math.max(1, d.max)) if neuf then B.Tween(c, "m_j", 0, d.rang, 1, function(_, v) c.j:SetValue(v) end, .15 + k * .06) else c.j:SetValue(d.rang) end end
    end
    for k, c in ipairs(f.onglets) do local d = l[k] c.d = d c:SetShown(d ~= nil) if d then c.c.Met(d.image) c.vif = p and d.nom == p.professionName c:SetAlpha(c.vif and 1 or .5) end end
    if not p then choisie = nil detail() return end
    f.barre.j:SetMinMaxValues(0, math.max(1, p.maxSkillLevel)) B.Tween(f.barre, "m_j", neuf and 0 or f.barre.m_j or 0, p.skillLevel, .9, function(_, v) f.barre.j:SetValue(v) end)
    local r = recettes(p)
    local la = false
    for _, d in ipairs(r) do if d.id and d.id == choisie then la = true end end
    local change = not la
    if not la then choisie = nil for _, d in ipairs(r) do if d.id then choisie = d.id break end end end
    f.liste.Donne(r, neuf)
    f.rien:SetShown(#r == 0)
    detail(neuf or change)
  end
  local function fabrique(n)
    if not choisie then return end
    if f.ench then
      -- L'objet à enchanter se choisit dans le jeu : le sort attend un clic sur l'objet.
      TS.CraftRecipe(choisie, 1)
      f.besoin:SetText("|cffe9bd77Clique sur l'objet à enchanter, dans tes sacs ou sur toi.|r")
    else TS.CraftRecipe(choisie, n) end
  end
  f = B.Fen({ cle = "metiers", titre = "Métiers", scene = "plein", maj = B.Garde("métiers", maj), evs = { "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_DETAILS_UPDATE", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "GET_ITEM_INFO_RECEIVED" },
    ouvre = function() f.atelier.vu, f.etabli.vu = 0, 0 f.atelier.but, f.etabli.but = false, false end, ferme = function() f.Quitte() end })
  f.barre = f.Bloc(470, 20, "TOPLEFT", 122, -186, { dx = -60, delai = .06 })
  f.barre.j = B.BarreRonde(f.barre, B.GLACE, nil, 40) f.barre.j:SetSize(420, 7) f.barre.j:SetPoint("LEFT")
  local bl = f.Bloc(480, 700, "TOPLEFT", 118, -214, { duree = .3, prof = -5 })
  f.liste_ = bl
  B.Recherche(bl, 420, function(t) filtre = t maj(nil, true) end):SetPoint("TOPLEFT", 4, 0)
  f.liste = B.Liste(bl, 480, 636, 40, function(r)
    r.fond = r:CreateTexture(nil, "BACKGROUND", nil, 1) r.fond:SetTexture(B.IMG .. "fuite") r.fond:SetAllPoints() B.Masque(r, false, r.fond)
    B.Survol(r, nil, .26)
    r.c = B.Case(r, 48, 40) r.c:SetPoint("LEFT")
    r.t = B.Texte(r, 18, "LEFT") r.t:SetPoint("LEFT", 60, 0) r.t:SetSize(r.large - 130, 22) r.t:SetWordWrap(false)
    r.n = B.Texte(r, 17, "RIGHT", "SemiBold") r.n:SetPoint("RIGHT", -26, 0)
    r.d = CreateFrame("Frame", nil, r) r.d:SetSize(6, 18) r.d:SetPoint("RIGHT", -8, 0) r.d.x = B.Lamelle(r.d, 1, 1, 1, 1)
    r.k = B.Texte(r, 22, "LEFT", "Light") r.k:SetPoint("BOTTOMLEFT", 6, 4)
    r:SetScript("OnClick", function() if r.donnee and r.donnee.id then choisie, nombre = r.donnee.id, 1 f.liste.Donne(f.liste.donnees) detail(true) end end)
  end, function(r, d)
    local t = d.tete ~= nil
    r.c:SetShown(not t) r.d:SetShown(not t) r.fond:SetShown(not t) r:EnableMouse(not t)
    r.k:SetText(t and d.tete or "") r.k:SetTextColor(.66, .73, .78) r.t:SetText(t and "" or d.nom) r.n:SetText(not t and d.n > 0 and d.n or "")
    if t then return end
    r.c.Met(d.image) r.c.i:SetDesaturated(d.n == 0)
    local c = DIFFICULTE[d.dif] or DIFFICULTE[3] r.d.x:SetVertexColor(c[1], c[2], c[3], 1)
    local k = d.n > 0 and 1 or .72 r.t:SetTextColor(k, k, k)
    if d.id == choisie then r.fond:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3], .4) else r.fond:SetVertexColor(.6, .75, .85, .12) end
  end, 1, 5, true)
  f.liste:SetPoint("TOPLEFT", 0, -50)
  f.rien = B.Texte(bl, 24, "LEFT", "Light") f.rien:SetPoint("TOPLEFT", 6, -70) f.rien:SetText("Aucune recette.") f.rien:SetTextColor(.73, .8, .84)
  -- L'orbite
  f.atelier = f.Bloc(760, 760, "TOPLEFT", 630, -150, { duree = .5, prof = -10 })
  f.ciel = CreateFrame("Frame", nil, f.atelier) f.ciel:SetSize(10, 10) f.ciel:SetPoint("CENTER", 0, 10)
  f.soleil = B.Lumiere(f.ciel, "lueur", 760, 760, B.GLACE, .3, "BACKGROUND") f.soleil:SetPoint("CENTER")
  f.orbite = B.Lumiere(f.ciel, "orbite", RAYON * 2, RAYON * 2, B.GLACE, .3, "BACKGROUND", 1) f.orbite:SetPoint("CENTER")
  f.ronde = B.Lumiere(f.ciel, "orbitefuite", RAYON * 2, RAYON * 2, B.GLACE, .5, "BACKGROUND", 2) f.ronde:SetPoint("CENTER")
  f.onde = B.Lumiere(f.ciel, "orbite", 10, 10, B.GLACE, 1, "ARTWORK") f.onde:SetPoint("CENTER") f.onde:SetAlpha(0)
  local tour = 0
  f.atelier:SetScript("OnUpdate", function(_, dt) tour = tour - dt * (f.cuit and 2.6 or .22) f.ronde:SetRotation(tour) end)
  f.objet = CreateFrame("Button", nil, f.ciel) f.objet:SetSize(140, 140) f.objet:SetPoint("CENTER")
  f.objet.c = B.Case(f.objet, 136) f.objet.c:SetPoint("CENTER")
  f.objet:SetScript("OnEnter", function() if f.objet.id then GameTooltip:SetOwner(f.objet, "ANCHOR_RIGHT") GameTooltip:SetItemByID(f.objet.id) GameTooltip:Show() end end)
  f.objet:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- L'empreinte : pendant la fabrication, l'objet se dessine en lumière de bas en haut, puis se resserre dans sa case.
  f.moule = CreateFrame("Frame", nil, f.ciel) f.moule:SetSize(330, 330) f.moule:SetPoint("CENTER") f.moule:SetAlpha(0)
  f.voit = CreateFrame("Frame", nil, f.moule) f.voit:SetClipsChildren(true) f.voit:SetPoint("BOTTOMLEFT") f.voit:SetPoint("BOTTOMRIGHT") f.voit:SetHeight(1)
  f.empreinte = f.voit:CreateTexture(nil, "ARTWORK") f.empreinte:SetSize(330, 330) f.empreinte:SetPoint("BOTTOM") f.empreinte:SetBlendMode("ADD") f.empreinte:SetDesaturated(true) f.empreinte:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3], .5) f.empreinte:SetTexCoord(.08, .92, .08, .92) B.Masque(f.moule, true, f.empreinte)
  f.front = B.Lumiere(f.moule, "fuite", 330, 3, { 1, 1, 1 }, 1, "OVERLAY") f.front:SetPoint("CENTER", f.voit, "TOP")
  f.objet:SetFrameLevel(f.moule:GetFrameLevel() + 4)
  -- L'établi
  f.etabli = f.Bloc(400, 640, "TOPLEFT", 1420, -250, { dx = 60, delai = .1, prof = -14 })
  local e = f.etabli
  f.nom = B.Texte(e, 38, "LEFT", "Light") f.nom:SetPoint("TOPLEFT") f.nom:SetWidth(400)
  f.chance = B.Texte(e, 18, "LEFT") f.chance:SetPoint("TOPLEFT", f.nom, "BOTTOMLEFT", 0, -10)
  f.desc = B.Texte(e, 18, "LEFT") f.desc:SetPoint("TOPLEFT", f.chance, "BOTTOMLEFT", 0, -16) f.desc:SetWidth(390) f.desc:SetSpacing(4) f.desc:SetTextColor(.76, .82, .86)
  f.besoin = B.Texte(e, 18, "LEFT") f.besoin:SetPoint("BOTTOMLEFT", 0, 190) f.besoin:SetWidth(390)
  local c = CreateFrame("Frame", nil, e) c:SetSize(300, 44) c:SetPoint("BOTTOMLEFT", 0, 124) f.compte = c
  local function plus(n) nombre = math.max(1, nombre + n) detail() end
  B.Bouton(c, 46, 42, "-", function() plus(IsShiftKeyDown() and -5 or -1) end):SetPoint("LEFT")
  f.nb = B.Texte(c, 30, "CENTER", "Light") f.nb:SetPoint("LEFT", 50, 0) f.nb:SetWidth(70)
  B.Bouton(c, 46, 42, "+", function() plus(IsShiftKeyDown() and 5 or 1) end):SetPoint("LEFT", 124, 0)
  f.faire = B.Bouton(e, 260, 48, "Fabriquer", function() fabrique(nombre) end, true) f.faire:SetPoint("BOTTOMLEFT", 0, 62)
  f.toutes = B.Bouton(e, 120, 48, "Tout", function() fabrique(TS.GetCraftableCount(choisie) or 1) end) f.toutes:SetPoint("BOTTOMLEFT", 270, 62)
  -- Changer de métier sans repasser par l'accueil.
  f.passage = f.Bloc(460, 60, "TOPLEFT", 1420, -150, { dx = 60, delai = .05 })
  f.onglets, f.cartes = {}, {}
  for k = 1, 7 do
    local o = CreateFrame("Button", nil, f.passage) o:SetSize(50, 50) o:SetPoint("LEFT", (k - 1) * 58, 0)
    o.c = B.Case(o, 46) o.c:SetPoint("CENTER")
    local function eteint() o:SetAlpha(o.vif and 1 or .5) GameTooltip:Hide() end
    o:SetScript("OnEnter", function() o:SetAlpha(1) GameTooltip:SetOwner(o, "ANCHOR_BOTTOM") GameTooltip:SetText(o.d.nom) GameTooltip:Show() if not o.vif then ouvrable(o, o.d, nil, eteint) end end)
    o:SetScript("OnLeave", function() if o.vif or InCombatLockdown() then eteint() end end)
    f.onglets[k] = o
  end
  -- L'accueil : tes métiers en grandes lames.
  f.accueil = f.Bloc(1500, 640, "TOPLEFT", 122, -270, { duree = .4, prof = -8 })
  for k = 1, 7 do
    local o = CreateFrame("Button", nil, f.accueil) o:SetSize(700, 120)
    o:SetPoint("TOPLEFT", ((k - 1) % 2) * 760 + (3 - math.floor((k - 1) / 2)) * 28, -math.floor((k - 1) / 2) * 140)
    B.Lamelle(o, .6, .75, .85, .08) B.Survol(o, nil, .3)
    o.c = B.Case(o, 150, 120) o.c:SetPoint("LEFT")
    o.t = B.Texte(o, 34, "LEFT", "Light") o.t:SetPoint("TOPLEFT", 176, -22)
    o.n = B.Texte(o, 18, "RIGHT") o.n:SetPoint("TOPRIGHT", -50, -34) o.n:SetTextColor(.73, .8, .84)
    o.j = B.BarreRonde(o, B.GLACE, nil, 40) o.j:SetSize(470, 7) o.j:SetPoint("BOTTOMLEFT", 164, 28)
    o:HookScript("OnEnter", function() if o.d then ouvrable(o, o.d, nil, function() B.Allume(o, 0) end) end end)
    f.cartes[k] = o
  end
  B.Relais(f, { cadre = function() return ProfessionsFrame end, tsm = "CRAFTING", ferme = function() TS.CloseTradeSkill() if ProfessionsFrame and ProfessionsFrame:IsShown() and not InCombatLockdown() then HideUIPanel(ProfessionsFrame) end end })
  local function fini() f.cuit = false end
  local ev = CreateFrame("Frame")
  for _, n in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_CRAFT_BEGIN", "TRADE_SKILL_ITEM_CRAFTED_RESULT", "UPDATE_TRADESKILL_CAST_STOPPED" }) do ev:RegisterEvent(n) end
  ev:SetScript("OnEvent", B.Garde("métiers", function(_, n, x)
    if n == "TRADE_SKILL_SHOW" then
      choisie, nombre = nil, 1
      local deja = f.temoin:IsShown()
      f.Ouvre()
      if deja then maj(nil, true) end
    elseif n == "TRADE_SKILL_CLOSE" then f.Finit()
    elseif not f.temoin:IsShown() then return
    elseif n == "TRADE_SKILL_CRAFT_BEGIN" then
      f.cuit = true
      local _, _, _, debut, fin = UnitCastingInfo("player")
      local d = B.Connu(debut) and B.Connu(fin) and debut and (fin - debut) / 1000 - .05 or 1.2
      converge(d) moule(d)
    elseif n == "TRADE_SKILL_ITEM_CRAFTED_RESULT" then
      fini() demoule(true)
      B.Tween(f.onde, "m_o", 0, 1, .7, function(_, v) f.onde:SetSize(140 + 640 * v, 140 + 640 * v) f.onde:SetAlpha(1 - v) end)
      B.Tween(f.objet, "m_i", 0, 1, .6, function(_, v) f.objet:SetScale(1.16 - .16 * v) end)
      if x and x.itemID then B.Vol(C_Item.GetItemIconByID(x.itemID), f.objet, .1, 1.8) end
      revient(.1)
    elseif f.cuit then fini() demoule() revient() end
  end))
end)
