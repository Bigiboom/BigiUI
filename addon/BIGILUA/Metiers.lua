local _, B = ...
-- Métiers : objet au centre, composants autour. Ils convergent pendant la fabrication.
local TS = C_TradeSkillUI
-- Le sort qui ouvre un métier porte presque toujours son nom ; ces exceptions viennent du client.
local SORTS = { [186] = 2656, [182] = 1278062, [393] = 1278067, [356] = 1278068 }
local DIFFICULTE = { [0] = { 1, .56, .32 }, { .96, .86, .4 }, { .5, .86, .5 }, { .56, .6, .64 } }

B.ModuleFenetre("métiers", function()
  local G = B.GLACE
  local f, choisie, filtre, nombre, astres = nil, nil, "", 1, {}
  local manque, source = false, nil -- « À apprendre » : les recettes que ce personnage n'a pas, et d'où elles viennent
  local function courant()
    local i = TS.GetChildProfessionInfo()
    if not i or i.professionID == 0 then i = TS.GetBaseProfessionInfo() end
    return i and i.professionID ~= 0 and i or nil
  end
  local function appris()
    local l, p = {}, { GetProfessions() }
    for k = 1, 7 do
      if p[k] then
        local nom, image, rang, max, n, de, ligne, plus = GetProfessionInfo(p[k])
        if nom then
          -- Le premier sort ouvre le métier ; les autres (désenchanter, par exemple) ne figurent nulle part ailleurs, pas même au grimoire.
          local autres = {}
          for i = 2, n or 0 do
            local s = C_SpellBook.GetSpellBookItemInfo(de + i, Enum.SpellBookSpellBank.Player)
            if s and s.spellID and not s.isPassive and s.spellID ~= SORTS[ligne] and s.name ~= nom then autres[#autres + 1] = { i = de + i, id = s.spellID, icone = s.iconID } end
          end
          l[#l + 1] = { nom = nom, image = image, rang = rang or 0, max = max or 0, ligne = ligne, plus = plus or 0, autres = autres }
        end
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
    local rang = p.skillLevel or 0
    for _, id in ipairs((manque and TS.GetAllRecipeIDs or TS.GetFilteredRecipeIDs)() or {}) do
      if not vues[id] and TS.IsRecipeInSkillLine(id, p.professionID) then
        local r = TS.GetRecipeInfo(id)
        vues[id] = true
        if r and (r.learned or false) ~= manque and not r.isDummyRecipe and (filtre == "" or B.Pli(r.name):find(filtre, 1, true)) then
          local c = r.categoryID and TS.GetCategoryInfo(r.categoryID)
          local nom = c and c.name or "Autres"
          if not cats[nom] then cats[nom] = { nom = nom, ordre = c and c.uiOrder or 999, l = {} } l[#l + 1] = cats[nom] end
          table.insert(cats[nom].l, { id = id, nom = r.name, image = r.icon, dif = r.relativeDifficulty or 3, n = manque and 0 or TS.GetCraftableCount(id) or 0, r = r, manque = manque, rang = manque and B.Ency and B.Ency.RangRecette(id) or nil, tot = manque and B.Ency and (B.Ency.RangRecette(id) or 0) > rang or nil })
        end
      end
    end
    table.sort(l, function(a, b) if a.ordre ~= b.ordre then return a.ordre < b.ordre end return a.nom < b.nom end)
    local plat = {}
    for _, c in ipairs(l) do
      table.sort(c.l, function(a, b) if manque and (a.rang or 0) ~= (b.rang or 0) then return (a.rang or 0) < (b.rang or 0) end if (a.n > 0) ~= (b.n > 0) then return a.n > 0 end if a.dif ~= b.dif then return a.dif < b.dif end return a.nom < b.nom end)
      plat[#plat + 1] = { tete = c.nom, nb = #c.l }
      for _, r in ipairs(c.l) do plat[#plat + 1] = r end
    end
    return plat
  end
  local RAYON = 200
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
    a.jet = B.Lumiere(f.ciel, "point", 54, 54, G, 1, "ARTWORK", 3) a.jet:SetAlpha(0)
    a.halo = B.Lumiere(a, "lueur", 170, 170, G, .4, "BACKGROUND") a.halo:SetPoint("CENTER")
    a.c = B.Case(a, 70) a.c:SetPoint("CENTER")
    a.t = B.Texte(a, 17, "CENTER") a.t:SetSize(150, 20) a.t:SetWordWrap(false)
    a.n = B.Texte(a, 20, "CENTER", "SemiBold") a.n:SetSize(150, 20)
    a:SetScript("OnEnter", function() B.Ressort(a, "m_z", 1, function(_, v) a.c:SetScale(1 + .14 * v) end, 420, 20) if a.id then GameTooltip:SetOwner(a, "ANCHOR_RIGHT") GameTooltip:SetItemByID(a.id) GameTooltip:Show() end end)
    a:SetScript("OnLeave", function() B.Ressort(a, "m_z", 0, function(_, v) a.c:SetScale(1 + .14 * v) end) GameTooltip:Hide() end)
    astres[k] = a
    return a
  end
  local function converge(duree)
    for _, a in ipairs(astres) do if a:IsShown() then 
      -- Convergence partielle, pour garder les composants lisibles.
      B.Tween(a, "m_o", 0, 1, math.max(.3, duree), function(_, v)
        place(a, 1 - .16 * v) a:SetAlpha(1 - .2 * v)
        local p = (v * math.max(2, duree * 1.6) + a.angle * .2) % 1
        a.jet:SetPoint("CENTER", f.ciel, "CENTER", a.x_ * (.84 - .54 * p), a.y_ * (.84 - .54 * p)) a.jet:SetAlpha(v < 1 and math.sin(p * math.pi) or 0)
      end, 0, function(x) return x end) end end
  end
  local function moule(duree)
    f.cuisson:SetMinMaxValues(0, 1)
    B.Tween(f.cuisson, "m_o", 0, 1, math.max(.3, duree), function(_, v) f.cuisson:SetValue(v) f.cuisson:SetAlpha(1) f.reste:SetText((string.format("%.1f s", math.max(0, duree * (1 - v))):gsub("%.", ","))) end, 0, function(x) return x end)
    -- Fabrication en série pendant une recherche sans résultat : aucune recette n'est affichée.
    local s = choisie and TS.GetRecipeOutputItemData(choisie)
    f.empreinte:SetTexture(s and s.icon) f.moule:SetScale(1)
    B.Tween(f.moule, "m_o", 0, 1, math.max(.3, duree), function(_, v) f.voit:SetHeight(math.max(1, 330 * v)) f.moule:SetAlpha(math.min(1, v * 5)) local y = 2 * v - 1 f.front:SetWidth(math.max(1, 300 * math.sqrt(math.max(0, 1 - y * y)))) f.front:SetAlpha(.55) f.objet:SetAlpha(1 - .4 * math.min(1, v * 4)) end, 0, function(x) return x end)
  end
  local function demoule(ok)
    B.Tween(f.cuisson, "m_o", 1, 0, .2, function(_, v) f.cuisson:SetAlpha(v) end)
    if f.moule:GetAlpha() == 0 then return end
    f.front:SetAlpha(0)
    B.Tween(f.moule, "m_o", 0, 1, ok and .28 or .2, function(_, v) f.moule:SetScale(ok and 1 - .58 * v or 1) f.moule:SetAlpha(1 - v * v) f.objet:SetAlpha(.6 + .4 * v) end)
  end
  local function revient(retard)
    for k, a in ipairs(astres) do a.jet:SetAlpha(0) if a:IsShown() then local d = f.serie and .84 or 0 B.Tween(a, "m_o", d, 1, .26, function(_, v) place(a, v) a:SetAlpha(math.min(1, v * 1.3)) end, d > 0 and 0 or (retard or 0) + k * .015) end end
    f.serie = nil
  end
  local function detail(neuf)
    local r = choisie and TS.GetRecipeInfo(choisie)
    f.Montre(f.atelier, r ~= nil) f.Montre(f.etabli, r ~= nil and not (B.fenetres.sacs and B.fenetres.sacs.temoin:IsShown())) f.Montre(f.agir, r ~= nil) f.agir:SetShown(r ~= nil)
    if not r then return end
    local s = TS.GetRecipeSchematic(choisie, false)
    local sortie = TS.GetRecipeOutputItemData(choisie)
    local q = sortie and sortie.itemID and C_Item.GetItemQualityByID(sortie.itemID)
    f.objet.c.Met(sortie and sortie.icon or r.icon, q, s and s.quantityMax) f.objet.id = sortie and sortie.itemID
    f.nom:SetText(r.name) f.nom:SetTextColor(B.Qualite(q))
    local cr, cg, cb = B.Qualite(q) if (q or 1) < 2 then cr, cg, cb = G[1], G[2], G[3] end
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
        a.t:SetPoint("CENTER") a.n:SetJustifyH(d) a.n:SetPoint(d, a, "CENTER", cx > 0 and 46 or -46, 0)
      else
        a.t:SetJustifyH("CENTER") a.n:SetJustifyH("CENTER") a.t:SetPoint("CENTER") a.n:SetPoint("CENTER", a, "CENTER", 0, sy > 0 and 51 or -51)
      end
      local assez = (a_ or 0) >= e.quantityRequired
      a.c.Met(image, qa) a.c.i:SetDesaturated(not assez)
      a.t:SetText("")
      local l = f.fiche_[k] if l then l.c.Met(image, qa) l.t:SetText(nom or "…") l.t:SetTextColor(B.Qualite(qa)) l.n:SetText((assez and "|cff9fe8b0" or "|cffff8a80") .. (a_ or 0) .. "|r / " .. e.quantityRequired) l.id = x.itemID l:Show() end
      a.n:SetText((assez and "|cff9fe8b0" or "|cffff8a80") .. (a_ or 0) .. "|r / " .. e.quantityRequired)
      a.halo:SetAlpha(assez and .34 or 0)
      if assez then a.fil:SetColorTexture(cr, cg, cb, .6) else a.fil:SetColorTexture(.6, .7, .78, .16) end
      a:Show() a.fil:Show()
      if not neuf and not a.m_o then a.m_o = 1 end
      if not neuf and a.m_o == 1 then place(a, 1) end
    end
    for k = #utiles + 1, #f.fiche_ do f.fiche_[k]:Hide() end f.desc:ClearAllPoints() f.desc:SetPoint("TOPLEFT", f.chance, "BOTTOMLEFT", 0, -64 - 40 * math.min(8, #utiles))
    for k = #utiles + 1, #astres do astres[k]:Hide() astres[k].fil:Hide() end
    if neuf then
      f.cuit = false demoule()
      B.Tween(f.objet, "m_i", 0, 1, .55, function(_, v) f.objet:SetScale(.8 + .2 * v) f.objet:SetAlpha(v) end)
      revient()
    end
    local n = TS.GetCraftableCount(choisie) or 0
    local outils = {}
    for _, x in ipairs(TS.GetRecipeRequirements(choisie) or {}) do outils[#outils + 1] = (x.met and "|cff9fe8b0" or "|cffff8a80") .. x.name .. "|r" end
    f.besoin:SetText(#outils > 0 and "Il faut : " .. table.concat(outils, ", ") or "")
    local d = DIFFICULTE[r.relativeDifficulty or 3] or DIFFICULTE[3]
    f.chance:SetText(({ [0] = "Fait progresser à coup sûr", "Fait souvent progresser", "Fait rarement progresser", "Ne fait plus progresser" })[r.relativeDifficulty or 3] or "") f.chance:SetTextColor(d[1], d[2], d[3])
    local desc = TS.GetRecipeDescription(choisie, {}) f.desc:SetText(desc or "")
    local ench = r.isEnchantingRecipe or s and s.recipeType == Enum.TradeskillRecipeType.Enchant
    nombre = math.max(1, math.min(nombre, math.max(1, n)))
    f.nb:SetText(nombre)
    f.compte:SetShown(not ench)
    f.faire.t:SetText(n == 0 and "Il manque des composants" or ench and (SpellIsTargeting() and "Cliquez sur l'objet" or "Enchanter") or nombre > 1 and "Fabriquer " .. nombre .. " fois" or "Fabriquer 1")
    f.faire.eteint = n == 0 or r.disabled or false f.faire.Peint()
    f.toutes.t:SetText("Les " .. n .. " possibles") f.toutes:SetShown(n > 1 and not ench)
    f.ench = ench
    source = nil
    if not r.learned then
      local p = courant()
      local l, ou, rang
      if B.Ency then l, ou, rang = B.Ency.Recette(choisie, p and (p.parentProfessionID and p.parentProfessionID ~= 0 and p.parentProfessionID or p.professionID)) end
      source = ou
      local tot = rang and p and rang > p.skillLevel
      f.chance:SetText(rang and rang > 0 and "À apprendre, dès " .. rang or "À apprendre")
      if tot then f.chance:SetTextColor(1, .54, .5) else f.chance:SetTextColor(.62, .91, .69) end
      f.desc:SetText(l and table.concat(l, "\n") or "La provenance vient de l'encyclopédie, qui n'est pas chargée.") f.besoin:SetText("")
      f.compte:Hide() f.toutes:Hide() f.faire.t:SetText("Où la trouver") f.faire.eteint = ou == nil f.faire.Peint()
    end
  end
  local function maj(_, neuf)
    if TS.IsDataSourceChanging() then return end
    local p = courant()
    local l = appris()
    -- Décor propre au métier.
    if f.temoin:IsShown() then local e = B.Atelier(p) B.FondLieu(e, 0, nil, true) f.fer:SetTexture(B.IMG .. (e[1] == "couture" and "tambour" or "cadran")) end
    f.titre:SetText(p and p.professionName or "Métiers")
    f.detail:SetText(p and p.skillLevel .. " / " .. p.maxSkillLevel .. ((p.skillModifier or 0) > 0 and "  |cff9fe8b0+" .. p.skillModifier .. "|r" or "") or #l == 0 and "aucun appris" or "")
    f.Montre(f.liste_, p ~= nil) f.Montre(f.accueil, p == nil) f.Montre(f.barre, p ~= nil)
    local quitte = p and f.accueil:IsShown()
    f.liste_:SetShown(p ~= nil) f.accueil:SetShown(p == nil) f.passage:SetShown(p ~= nil)
    -- La carte du métier disparaît sous la souris : le bouton sûr resté dessus recevrait les clics destinés à la liste.
    if quitte then B.LachePrise() end
    f.vide:SetShown(#l == 0)
    for k, c in ipairs(f.cartes) do
      local d = l[k]
      c:SetShown(d ~= nil) c.d = d
      for i, a in ipairs(c.autres) do a.d = d and d.autres[i] a:SetShown(a.d ~= nil) if a.d then a.c.Met(a.d.icone) end end
      if d then c.c.Met(d.image) c.t:SetText(d.nom) c.n:SetText(d.rang .. " / " .. d.max) c.j:SetMinMaxValues(0, math.max(1, d.max)) if neuf then B.Tween(c, "m_j", 0, d.rang, 1, function(_, v) c.j:SetValue(v) end, .15 + k * .06) else c.j:SetValue(d.rang) end end
    end
    for k, c in ipairs(f.onglets) do local d = l[k] c.d = d c:SetShown(d ~= nil) if d then c.c.Met(d.image) c.vif = p and d.nom == p.professionName c:SetAlpha(c.vif and 1 or .5) end end
    if not p then choisie = nil detail() return end
    f.barre.j:SetMinMaxValues(0, math.max(1, p.maxSkillLevel)) B.Tween(f.barre, "m_j", neuf and 0 or f.barre.m_j or 0, p.skillLevel, .9, function(_, v) f.barre.j:SetValue(v) end)
    local r = recettes(p)
    local la = false
    for _, d in ipairs(r) do if d.id and d.id == choisie then la = true end end
    local change = not la
    if not la then choisie, nombre = nil, 1 for _, d in ipairs(r) do if d.id then choisie = d.id break end end end
    f.liste.Donne(r, neuf)
    f.rien:SetText(manque and filtre == "" and "Toutes les recettes sont apprises." or "Aucune recette.") f.rien:SetShown(#r == 0)
    detail(neuf or change)
  end
  local function fabrique(n)
    if not choisie then return end
    if source then f.temoin:Hide() B.PageEncyclopedie(source[1], source[2]) return end
    if manque then return end
    if f.ench then
      -- L'objet à enchanter se choisit dans le jeu : le sort attend un clic sur l'objet.
      TS.CraftRecipe(choisie, 1)
      -- Sans le bâtonnet requis, rien n'est lancé : la page garde alors ce qui manque.
      C_Timer.After(.1, function() if f.temoin:IsShown() and SpellIsTargeting() then OpenAllBags() detail() end end)
    else TS.CraftRecipe(choisie, n) end
  end
  f = B.Fen({ cle = "metiers", titre = "Métiers", scene = "plein", maj = B.Garde("métiers", maj), evs = { "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_DETAILS_UPDATE", "CURRENT_SPELL_CAST_CHANGED", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "GET_ITEM_INFO_RECEIVED" },
    ouvre = function() f.atelier.vu, f.etabli.vu, f.agir.vu = 0, 0, 0 f.atelier.but, f.etabli.but, f.agir.but = false, false, false end, ferme = function() f.Quitte() end })
  f.barre = f.Bloc(470, 20, "TOPLEFT", 122, -186, { dx = -60, delai = .06 })
  f.barre.j = B.BarreRonde(f.barre, G, nil, 40) f.barre.j:SetSize(420, 7) f.barre.j:SetPoint("LEFT")
  local bl = f.Bloc(480, 700, "TOPLEFT", 118, -214, { duree = .3 })
  f.liste_ = bl
  B.Recherche(bl, 420, function(t) filtre = B.Pli(t) maj(nil, true) end):SetPoint("TOPLEFT", 4, 0)
  local choix = B.Segments(bl, { "Connues", "À apprendre" }, function(i)
    if (i == 2) == manque then return end
    manque, choisie, nombre = i == 2, nil, 1
    if manque and B.Ency then B.Ency.Charge() end
    maj(nil, true)
  end, 16, 26) choix:SetPoint("TOPLEFT", 4, -42) choix.Va(1, true)
  f.liste = B.Liste(bl, 480, 596, 40, function(r)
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
    r.k:SetText(t and d.tete or "") r.k:SetTextColor(.78, .85, .89) r.t:SetText(t and "" or d.nom) r.n:SetText(not t and (d.manque and d.rang and d.rang > 0 and d.rang or d.n > 0 and d.n) or "") r.n:SetTextColor(1, d.tot and .54 or 1, d.tot and .5 or 1)
    if t then return end
    r.c.Met(d.image) r.c.i:SetDesaturated(d.n == 0)
    local c = DIFFICULTE[d.dif] or DIFFICULTE[3] r.d.x:SetVertexColor(c[1], c[2], c[3], 1)
    local k = d.n > 0 and 1 or .72 r.t:SetTextColor(k, k, k)
    if d.id == choisie then r.fond:SetVertexColor(G[1], G[2], G[3], .4) else r.fond:SetVertexColor(.03, .045, .06, .8) end
  end, 1, 5, "droit")
  f.liste:SetPoint("TOPLEFT", 0, -90)
  f.rien = B.Texte(bl, 24, "LEFT", "Light") f.rien:SetPoint("TOPLEFT", 6, -110) f.rien:SetText("Aucune recette.") f.rien:SetTextColor(.82, .88, .91)
  -- L'orbite
  f.atelier = f.Bloc(760, 760, "TOPLEFT", 630, -152, { duree = .5 })
  f.ciel = CreateFrame("Frame", nil, f.atelier) f.ciel:SetSize(10, 10) f.ciel:SetPoint("CENTER", 0, 10) f.ciel:SetScale(.84)
  -- Cadran de fond.
  local fer = f.ciel:CreateTexture(nil, "BACKGROUND", nil, -2) fer:SetTexture(B.IMG .. "cadran") fer:SetSize(500, 500) fer:SetPoint("CENTER") f.fer = fer
  f.soleil = B.Lumiere(f.ciel, "lueur", 620, 620, G, .3, "BACKGROUND") f.soleil:SetPoint("CENTER")
  f.orbite = B.Lumiere(f.ciel, "orbite", RAYON * 2, RAYON * 2, G, .3, "BACKGROUND", 1) f.orbite:SetPoint("CENTER")
  f.ronde = B.Lumiere(f.ciel, "orbitefuite", RAYON * 2, RAYON * 2, G, .5, "BACKGROUND", 2) f.ronde:SetPoint("CENTER")
  f.onde = B.Lumiere(f.ciel, "orbite", 10, 10, G, 1, "ARTWORK") f.onde:SetPoint("CENTER") f.onde:SetAlpha(0)
  local tour = 0
  f.atelier:SetScript("OnUpdate", function(_, dt) tour = tour - dt * (f.cuit and 2.6 or .22) f.ronde:SetRotation(tour) end)
  f.objet = CreateFrame("Button", nil, f.ciel) f.objet:SetSize(140, 140) f.objet:SetPoint("CENTER")
  f.objet.c = B.Case(f.objet, 136) f.objet.c:SetPoint("CENTER")
  f.objet:SetScript("OnEnter", function() if f.objet.id then GameTooltip:SetOwner(f.objet, "ANCHOR_RIGHT") GameTooltip:SetItemByID(f.objet.id) GameTooltip:Show() end end)
  f.objet:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- Progression de la fabrication : icône révélée de bas en haut.
  f.moule = CreateFrame("Frame", nil, f.ciel) f.moule:SetSize(330, 330) f.moule:SetPoint("CENTER") f.moule:SetAlpha(0)
  f.voit = CreateFrame("Frame", nil, f.moule) f.voit:SetClipsChildren(true) f.voit:SetPoint("BOTTOMLEFT") f.voit:SetPoint("BOTTOMRIGHT") f.voit:SetHeight(1)
  f.empreinte = f.voit:CreateTexture(nil, "ARTWORK") f.empreinte:SetSize(330, 330) f.empreinte:SetPoint("BOTTOM") f.empreinte:SetBlendMode("ADD") f.empreinte:SetDesaturated(true) f.empreinte:SetVertexColor(G[1], G[2], G[3], .5) f.empreinte:SetTexCoord(.08, .92, .08, .92) local mq = f.moule:CreateMaskTexture() mq:SetTexture(B.IMG .. "lueur", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") mq:SetPoint("CENTER", f.moule) mq:SetSize(400, 400) B.Decoupe(f.empreinte, mq)
  f.front = B.Lumiere(f.moule, "trait", 300, 5, { 1, 1, 1 }, 1, "OVERLAY") f.front:SetPoint("CENTER", f.voit, "TOP")
  -- Le temps qui reste, et ce qui vient d'être fait.
  f.cuisson = B.BarreRonde(f.ciel, G, nil, 0) f.cuisson:SetSize(150, 8) f.cuisson:SetPoint("CENTER", 0, -86) f.cuisson:SetAlpha(0) f.cuisson:SetFrameLevel(f.moule:GetFrameLevel() + 5)
  f.reste = B.Texte(f.cuisson, 22, "CENTER", "SemiBold") f.reste:SetPoint("TOP", f.cuisson, "BOTTOM", 0, -7)
  f.gagne = CreateFrame("Frame", nil, f.ciel) f.gagne:SetSize(460, 40) f.gagne:SetFrameLevel(f.moule:GetFrameLevel() + 6) f.gagne:SetAlpha(0)
  f.gagne.t = B.Texte(f.gagne, 32, "CENTER", "SemiBold") f.gagne.t:SetPoint("CENTER")
  f.objet:SetFrameLevel(f.moule:GetFrameLevel() + 4)
  -- L'établi
  f.etabli = f.Bloc(400, 640, "TOPLEFT", 1420, -250, { dx = 60, delai = .1 })
  local e = f.etabli
  B.Nuit(e, 580, 620, -90, 110, .84)
  -- Commandes de fabrication, sous l'objet.
  f.agir = f.Bloc(640, 60, "TOPLEFT", 700, -884, { dy = -20, delai = .1 })
  f.nom = B.Texte(e, 38, "LEFT", "Light") f.nom:SetPoint("TOPLEFT") f.nom:SetWidth(400)
  f.chance = B.Texte(e, 18, "LEFT") f.chance:SetPoint("TOPLEFT", f.nom, "BOTTOMLEFT", 0, -10)
  -- Fiche de recette : composant, quantité en sac, quantité requise.
  local ent = B.Texte(e, 17, "LEFT") ent:SetPoint("TOPLEFT", f.chance, "BOTTOMLEFT", 0, -24) ent:SetText("Composants") ent:SetTextColor(.78, .85, .89)
  local sac = B.Texte(e, 17, "RIGHT") sac:SetPoint("TOPRIGHT", ent, "TOPLEFT", 390, 0) sac:SetText("en sac / requis") sac:SetTextColor(.78, .85, .89)
  f.fiche_ = {}
  for k = 1, 8 do
    local l = CreateFrame("Frame", nil, e) f.fiche_[k] = l l:SetSize(390, 38) l:SetPoint("TOPLEFT", ent, "BOTTOMLEFT", 0, -6 - (k - 1) * 40)
    local tr = l:CreateTexture(nil, "BACKGROUND") tr:SetColorTexture(1, 1, 1, .1) tr:SetHeight(1) tr:SetPoint("BOTTOMLEFT") tr:SetPoint("BOTTOMRIGHT")
    l.c = B.Case(l, 30) l.c:SetPoint("LEFT")
    l.t = B.Texte(l, 18, "LEFT") l.t:SetPoint("LEFT", 42, 0) l.t:SetSize(240, 22) l.t:SetWordWrap(false)
    l.n = B.Texte(l, 18, "RIGHT", "SemiBold") l.n:SetPoint("RIGHT") l.n:SetSize(100, 22)
    l:EnableMouse(true) l:SetScript("OnEnter", function() if l.id then GameTooltip:SetOwner(l, "ANCHOR_LEFT") GameTooltip:SetItemByID(l.id) GameTooltip:Show() end end) l:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  f.desc = B.Texte(e, 18, "LEFT") f.desc:SetPoint("TOPLEFT", f.chance, "BOTTOMLEFT", 0, -16) f.desc:SetWidth(390) f.desc:SetSpacing(4) f.desc:SetTextColor(.82, .88, .91)
  f.besoin = B.Texte(e, 18, "LEFT") f.besoin:SetPoint("TOPLEFT", f.desc, "BOTTOMLEFT", 0, -22) f.besoin:SetWidth(390)
  local c = CreateFrame("Frame", nil, f.agir) c:SetSize(176, 52) c:SetPoint("LEFT") f.compte = c
  local function plus(n) nombre = math.max(1, nombre + n) detail() end
  B.Bouton(c, 46, 42, "-", function() plus(IsShiftKeyDown() and -5 or -1) end):SetPoint("LEFT")
  f.nb = B.Texte(c, 30, "CENTER", "Light") f.nb:SetPoint("LEFT", 50, 0) f.nb:SetWidth(70)
  B.Bouton(c, 46, 42, "+", function() plus(IsShiftKeyDown() and 5 or 1) end):SetPoint("LEFT", 124, 0)
  f.faire = B.Bouton(f.agir, 270, 56, "Fabriquer", function() fabrique(nombre) end, true) f.faire:SetPoint("LEFT", 190, 0)
  f.toutes = B.Bouton(f.agir, 160, 56, "Tout", function() fabrique(TS.GetCraftableCount(choisie) or 1) end) f.toutes:SetPoint("LEFT", 470, 0)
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
  -- Accueil : liste des métiers appris.
  f.accueil = f.Bloc(1500, 640, "TOPLEFT", 122, -270, { duree = .4 })
  f.vide = B.Texte(f.accueil, 24, "LEFT", "Light") f.vide:SetPoint("TOPLEFT", 6, 0) f.vide:SetWidth(620) f.vide:SetTextColor(.86, .9, .93)
  f.vide:SetText("Les métiers s'apprennent auprès des maîtres, dans les villes et certains villages. Un garde indique leur place.")
  for k = 1, 7 do
    local o = CreateFrame("Button", nil, f.accueil) 
    -- Les deux métiers principaux dominent, les autres suivent dessous.
    local grand = k <= 2
    local l, h = 742, grand and 156 or 108
    local cote, bord = grand and 80 or 60, 40 -- les images du jeu font 64 pixels : au-delà, elles deviennent floues
    local xt = 170
    o:SetSize(l, h)
    o:SetPoint("TOPLEFT", ((k - 1) % 2) * 770, grand and 0 or -184 - math.floor((k - 3) / 2) * 130)
    B.Lamelle(o, .07, .045, .035, .5) B.Survol(o, nil, .3)
    local lisere = CreateFrame("Frame", nil, o) lisere:SetSize(grand and 5 or 4, h) lisere:SetPoint("LEFT", 0, 0) B.Lamelle(lisere, G[1], G[2], G[3], grand and .9 or .5)
    o.c = B.Case(o, cote) o.c:SetPoint("CENTER", o, "LEFT", bord + 48, 0)
    o.t = B.Texte(o, grand and 50 or 30, "LEFT", "Light") o.t:SetPoint("TOPLEFT", xt, grand and -20 or -16)
    o.n = B.Texte(o, grand and 23 or 19, "RIGHT") o.n:SetPoint("TOPRIGHT", -64, grand and -36 or -24) o.n:SetTextColor(.82, .88, .91)
    o.j = B.BarreRonde(o, G, nil, 18) o.j:SetSize(l - xt - 60, grand and 6 or 4) o.j:SetPoint("BOTTOMLEFT", xt, grand and 36 or 26) o.j.fond:SetVertexColor(1, .9, .8, .14)
    o:HookScript("OnEnter", function() if o.d then ouvrable(o, o.d, nil, function() B.Allume(o, 0) end) end end)
    -- Sorts du métier : posés au-dessus du bouton sûr de la carte, chacun prend le sien sous la souris.
    o.autres = {}
    for i = 1, 2 do
      local a = CreateFrame("Button", nil, o) o.autres[i] = a
      local t = grand and 48 or 38
      a:SetSize(t, t) a:SetPoint("RIGHT", o, "TOPRIGHT", (grand and -186 or -160) - (i - 1) * (t + 10), grand and -50 or -34) a:SetFrameStrata("TOOLTIP") a:SetFrameLevel(50) a:Hide()
      a.c = B.Case(a, t) a.c:SetPoint("CENTER")
      local function prend() if a.d and not InCombatLockdown() then C_SpellBook.PickupSpellBookItem(a.d.i, Enum.SpellBookSpellBank.Player) end end
      local function bulle() GameTooltip:SetOwner(a, "ANCHOR_RIGHT") GameTooltip:SetSpellByID(a.d.id) GameTooltip:Show() end
      local function leve(_, v) a.c:SetScale(1 + .1 * v) end
      a:SetScript("OnEnter", function()
        if not a.d then return end
        if InCombatLockdown() then bulle() return end
        local id = a.d.id
        local posee = B.Prise(a, { type1 = "spell", spell = id, juste = function() return a.d and a.d.id == id end, glisse = prend,
          entre = function() B.Ressort(a, "m_z", 1, leve, 420, 22) bulle() B.RoueSurvol({ genre = "spell", id = id, icone = a.d.icone, prend = prend, bulle = bulle }) end,
          sort = function() a:EnableMouse(true) B.Ressort(a, "m_z", 0, leve) B.RoueSurvol(nil) GameTooltip:Hide() end,
          clic = function() if SpellIsTargeting() then B.LachePrise() f.temoin:Hide() OpenAllBags() end end })
        if posee then a:EnableMouse(false) end
      end)
      a:SetScript("OnLeave", function() if InCombatLockdown() then GameTooltip:Hide() end end)
    end
    f.cartes[k] = o
  end
  B.Relais(f, { cadre = function() return ProfessionsFrame end, tsm = "CRAFTING", ferme = function() TS.CloseTradeSkill() if ProfessionsFrame and ProfessionsFrame:IsShown() and not InCombatLockdown() then HideUIPanel(ProfessionsFrame) end end })
  local function fini() f.cuit = false end
  -- Nom de l'objet reçu : la recette affichée a pu changer pendant la fabrication.
  local function gagne(x)
    if not x then return f.nom:GetText() or "" end
    local id, lien = B.Connu(x.itemID) and x.itemID, B.Connu(x.hyperlink) and x.hyperlink
    return id and C_Item.GetItemNameByID(id) or lien and lien:match("%[(.-)%]") or "objet"
  end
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
      fini() demoule(true) f.serie = true
      B.Tween(f.soleil, "m_o", 1, 0, .7, function(_, v) f.soleil:SetAlpha(.3 + .35 * v) end)
      f.gagne.t:SetText("+" .. (x and B.Connu(x.quantity) and x.quantity or 1) .. " " .. (gagne(x)))
      B.Tween(f.gagne, "m_o", 0, 1, .95, function(_, v) f.gagne:SetPoint("CENTER", 0, 92 + 34 * B.Sortie(v * 2)) f.gagne:SetAlpha(math.min(1, v * 9, (1 - v) * 4)) end, 0, function(q) return q end)
      B.Tween(f.onde, "m_o", 0, 1, .24, function(_, v) f.onde:SetSize(170 + 130 * v, 170 + 130 * v) f.onde:SetAlpha(1 - v * v) end)
      B.Tween(f.objet, "m_i", 0, 1, .6, function(_, v) f.objet:SetScale(1.16 - .16 * v) end)
      if x and x.itemID then B.Vol(C_Item.GetItemIconByID(x.itemID), f.objet, .1, 1.8) end
      revient(.1)
    elseif f.cuit then fini() demoule() f.serie = true revient() end
  end))
end)
