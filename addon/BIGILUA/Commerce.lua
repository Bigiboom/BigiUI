local _, B = ...
-- Une fenêtre du jeu reste ouverte derrière, invisible : c'est elle qui autorise vendre, acheter et ramasser.
local function ligne(r, h)
  r.fond = r:CreateTexture(nil, "BACKGROUND", nil, 1)
  r.fond:SetTexture(B.IMG .. "fuite") r.fond:SetAllPoints() r.fond:SetVertexColor(.03, .045, .06, .8)
  B.Masque(r, false, r.fond)
  B.Survol(r, nil, .26)
  r.c = B.Case(r, h * 1.2, h) r.c:SetPoint("LEFT")
  r.t = B.Texte(r, 18, "LEFT") r.t:SetPoint("TOPLEFT", h * 1.2 + 12, -h / 2 + 21) r.t:SetSize(r.large - h * 1.2 - 40, 21) r.t:SetWordWrap(false)
  r.s = B.Texte(r, 17, "LEFT") r.s:SetPoint("TOPLEFT", h * 1.2 + 8, -h / 2 - 3) r.s:SetSize(r.large - h * 1.2 - 40, 18) r.s:SetWordWrap(false) r.s:SetTextColor(.82, .88, .91)
  local function zoom(_, v) r.c:SetScale(1 + .08 * v) end
  r:HookScript("OnEnter", function() B.Ressort(r, "m_i", 1, zoom, 420, 18) end)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:HookScript("OnLeave", function() B.Ressort(r, "m_i", 0, zoom) GameTooltip:Hide() ResetCursor() end)
end
-- Le personnage à qui l'on parle, debout à gauche.
local function hote(f)
  local b = f.Bloc(620, 830, "TOPLEFT", 0, -190, { dx = -110, duree = .75 })
  local s = B.Socle(b, 440, B.OR) s:SetPoint("BOTTOM", -10, 10)
  local h = B.Lumiere(b, "lueur", 900, 900, B.OR, .2, "BACKGROUND") h:SetPoint("CENTER", -10, 0)
  f.hote = B.Modele(b, 520, 750, "npc", 60) f.hote:SetPoint("BOTTOM", -10, 44) f.hote:SetFrameLevel(b:GetFrameLevel() + 3)
  f.socle = s
end
B.Ligne, B.Hote = ligne, hote
local function nomme(r, nom, q) r.t:SetText(nom or "") r.t:SetTextColor(B.Qualite(q)) end

B.ModuleFenetre("marchand", function()
  local f, sur, nombre = nil, nil, 1
  local maj
  local function article(i)
    local o = C_MerchantFrame.GetItemInfo(i)
    if not o or not o.name then return end
    o.i, o.prix = i, {}
    local lien = GetMerchantItemLink(i)
    o.q, o.lien = lien and C_Item.GetItemQualityByID(lien), lien or ""
    if o.price > 0 then o.prix[1] = B.Argent(o.price) end
    if o.hasExtendedCost then for k = 1, GetMerchantItemCostInfo(i) do local t, n = GetMerchantItemCostItem(i, k) if t then o.prix[#o.prix + 1] = n .. " |T" .. t .. ":14|t" end end end
    return o
  end
  local function achats()
    local l = {}
    for i = 1, GetMerchantNumItems() do l[#l + 1] = article(i) end
    return l
  end
  local function rachats()
    local l = {}
    for i = GetNumBuybackItems(), 1, -1 do
      local nom, t, prix, nb = GetBuybackItemInfo(i)
      if nom then local lien = GetBuybackItemLink(i) l[#l + 1] = { i = i, rachat = true, name = nom, texture = t, stackCount = nb, prix = { B.Argent(prix) }, lien = lien, numAvailable = -1, isUsable = true, isPurchasable = true, q = lien and C_Item.GetItemQualityByID(lien) } end
    end
    return l
  end
  -- L'objet regardé, en grand : on voit ce qu'on achète.
  local function montre(o)
    if not o then return end
    local v = f.vitrine
    v.o = o
    v.c.Met(o.texture, o.q, o.stackCount)
    local etat, niv = B.Usage(o.lien)
    local non = etat == "jamais" and "Interdit à votre classe ou à votre race" or etat == "connu" and "Recette déjà apprise" or etat == "niveau" and "Niveau " .. niv .. " requis" or "Inutilisable par ce personnage"
    v.t:SetText(o.name) v.t:SetTextColor(B.Qualite(o.q))
    v.p:SetText(table.concat(o.prix, "  "))
    v.s:SetText(o.numAvailable == 0 and "Épuisé" or (not o.isUsable or etat) and non or o.numAvailable > 0 and "Il en reste " .. o.numAvailable or "")
    local r, g, b = B.Qualite(o.q)
    v.halo:SetVertexColor(r, g, b, .4)
    f.Montre(v, true)
    B.Tween(v, "m_i", 0, 1, .4, function(_, x) v.k:SetScale(.86 + .14 * x) v.k:SetAlpha(x) end)
    v.passe(.7)
  end
  -- Deux articles peuvent porter le même nom : la confirmation vaut pour une ligne, un prix et une quantité.
  local function signe(o) return table.concat({ o.i, o.name, o.lien or "", table.concat(o.prix, "/"), o.stackCount or 1, "" }, "|") end
  local refuse = 0 -- un double clic sur une ligne qui vient de changer n'achète pas le remplaçant
  local dernier -- ligne et article du dernier clic
  local rachete = 0 -- la liste des rachats glisse après chaque achat : un double clic viserait l'objet suivant
  local arme_ -- chaque demande de confirmation a son propre délai
  local function achete(o)
    if HandleModifiedItemClick(o.rachat and GetBuybackItemLink(o.i) or GetMerchantItemLink(o.i)) then return end
    if o.rachat then if GetTime() - rachete < .5 or GetBuybackItemInfo(o.i) ~= o.name then return end rachete = GetTime() BuybackItem(o.i) return end
    -- Le marchand a pu changer sa liste depuis l'affichage : jamais un autre article ni un autre prix que ceux montrés.
    local avant = dernier dernier = { t = GetTime(), i = o.i, s = signe(o) }
    if GetTime() - refuse < 1 or avant and avant.i == o.i and avant.s ~= dernier.s and GetTime() - avant.t < 1 then refuse = GetTime() return end
    local la = article(o.i)
    if not la or signe(la) ~= signe(o) then refuse = GetTime() sur = nil f.Rafraichit() return end
    -- Un objet contre des jetons, ou plus de cinq pièces d'or au total : un second clic confirme. Le prix affiché vaut pour un lot, un lot entamé compte entier.
    local n = nombre > 1 and not o.hasExtendedCost and math.min(nombre, GetMerchantItemMaxStack(o.i) or 1) or nil
    local total = (o.price or 0) * (n and math.ceil(n / math.max(1, o.stackCount or 1)) or 1)
    local cle = signe(o) .. (n or 0)
    if (o.hasExtendedCost or total >= 50000) and sur ~= cle then local jeton = {} sur, arme_ = cle, jeton B.Arme() maj() C_Timer.After(4, function() if arme_ == jeton and sur == cle then sur = nil f.Rafraichit() end end) return end
    if sur == cle and B.Double() then return end
    sur = nil
    B.Vol(o.texture, f.liste.vise and f.liste.vise.c, 0, 1.3)
    if n then BuyMerchantItem(o.i, n) else BuyMerchantItem(o.i) end
  end
  function maj(_, neuf)
    local rachat = f.segments.choisi == 2
    f.titre:SetText(UnitName("npc") or "Marchand")
    local l = rachat and rachats() or achats()
    f.liste.Donne(l, neuf)
    if #l == 0 and f.vitrine then f.vitrine.o = nil f.Montre(f.vitrine, false) end
    f.nombre:SetShown(not rachat) f.xt:SetShown(not rachat)
    -- L'argent est déjà affiché dans les sacs quand ils sont ouverts.
    f.or_:SetText(B.SacsOuverts and B.SacsOuverts() and "" or B.Argent(GetMoney()))
    local repare = CanMerchantRepair()
    f.reparer:SetShown(repare or false)
    if repare then
      local cout, possible = GetRepairAllCost()
      f.reparer.t:SetText(cout > 0 and "Réparer   " .. B.Argent(cout) or "Tout est réparé")
      f.reparer.eteint = not possible or cout == 0 or cout > GetMoney() f.reparer.Peint()
    end
    local gris = C_MerchantFrame.IsSellAllJunkEnabled() and C_MerchantFrame.GetNumJunkItems() or 0
    f.gris.t:SetText(gris > 0 and "Vendre le gris (" .. gris .. ")" or "Rien de gris à vendre")
    f.gris.eteint = gris == 0 f.gris.Peint()
  end
  f = B.Fen({ cle = "marchand", titre = "Marchand", scene = "cote", ferme = function() sur = nil f.Quitte() end, maj = B.Garde("marchand", maj),
    ouvre = function() f.hote.Montre() f.hote.Tourne() f.socle.Nait() f.vitrine.vu, f.vitrine.but = 0, false end,
    evs = { "MERCHANT_UPDATE", "PLAYER_MONEY", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "UPDATE_INVENTORY_DURABILITY" } })
  hote(f)
  -- Liste des articles, prix alignés à droite.
  local ar = f.Bloc(860, 760, "TOPLEFT", 476, -166, { duree = .3 })
  B.Ombre(ar, .9) f.ardoise = ar
  ar.i = ar:CreateTexture(nil, "BACKGROUND", nil, 0) ar.i:SetTexture(B.IMG .. "ardoise") ar.i:SetAllPoints()
  local bs = f.Bloc(700, 40, "TOPLEFT", 516, -200, { delai = .08 }) bs:SetFrameLevel(bs:GetFrameLevel() + 20)
  f.segments = B.Segments(bs, { "Acheter", "Racheter" }, function() f.vitrine.o = nil f.Montre(f.vitrine, false) GameTooltip:Hide() maj(nil, true) end) f.segments:SetPoint("LEFT") f.segments.Va(1, true)
  local quantites = { 1, 5, 10, 20 }
  f.xt = B.Texte(bs, 18, "LEFT") f.xt:SetPoint("LEFT", 262, 0) f.xt:SetText("Par clic") f.xt:SetTextColor(.78, .85, .89)
  f.nombre = B.Segments(bs, { "1", "5", "10", "20" }, function(i) nombre = quantites[i] if sur then sur = nil f.Rafraichit() end end) f.nombre:SetPoint("LEFT", 338, 0) f.nombre.Va(1, true)
  local bl = f.Bloc(560, 594, "TOPLEFT", 512, -262, { duree = .3 }) bl:SetFrameLevel(bl:GetFrameLevel() + 20)
  f.liste = B.Liste(bl, 540, 594, 54, function(r)
    ligne(r, 54)
    r.fond:SetVertexColor(1, 1, 1, .03)
    r.t:SetSize(300, 22) r.t:ClearAllPoints() r.t:SetPoint("LEFT", 82, 0) r.s:ClearAllPoints() r.s:SetJustifyH("RIGHT") r.s:SetPoint("RIGHT", -12, 0) r.s:SetSize(150, 22)
    -- Trait entre le nom et le prix.
    r.craie = r:CreateTexture(nil, "BACKGROUND", nil, 2) r.craie:SetColorTexture(.8, .86, .86, .22) r.craie:SetHeight(1) r.craie:SetPoint("BOTTOMLEFT", 82, 5) r.craie:SetPoint("BOTTOMRIGHT", -12, 5)
    r:SetScript("OnClick", function() if r.donnee then achete(r.donnee) end end)
    function r.presente(o) if not o then return end f.liste.vise = r montre(o)
      r.vu = signe(o) .. o.numAvailable
      -- Sous l'article présenté : la bulle ne cache ni la liste, ni le marchand.
      GameTooltip:SetOwner(r, "ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("TOPLEFT", f.ardoise, "TOPLEFT", 592, -400)
      if o.rachat then GameTooltip:SetBuybackItem(o.i) else GameTooltip:SetMerchantItem(o.i) end GameTooltip:Show() end
    r:HookScript("OnEnter", function() r.presente(r.donnee) end)
  end, function(r, o)
    r.c.Met(o.texture, o.q, o.stackCount) B.MarqueObjet(r.c, B.Usage(o.lien))
    nomme(r, o.name, o.q)
    r.s:SetText(sur and not o.rachat and sur:gsub("%d+$", "") == signe(o) and "|cffe9bd77Encore un clic|r" or table.concat(o.prix, "  ") .. (o.numAvailable > 0 and "  |cffa9b8c1reste " .. o.numAvailable .. "|r" or ""))
    -- Le nom prend toute la place laissée par le prix.
    r.t:SetWidth(math.max(230, 540 - 82 - 12 - 14 - math.min(150, r.s:GetUnboundedStringWidth())))
    r.opacite = (o.numAvailable == 0 or not o.isPurchasable) and .6 or 1
    if not o.isUsable then r.c.i:SetVertexColor(1, .35, .3) end
    -- L'article acheté laisse sa ligne au suivant : la présentation suit la souris.
    if GameTooltip:GetOwner() == r and r:IsMouseOver() and r.vu ~= signe(o) .. o.numAvailable then r.presente(o) end
  end, 1, 6, "droit")
  f.liste:SetPoint("TOPLEFT")
  local v = f.Bloc(230, 420, "TOPLEFT", 1080, -290, { delai = .12 })
  f.vitrine = v
  v.halo = B.Lumiere(v, "lueur", 340, 340, B.OR, .4, "BACKGROUND") v.halo:SetPoint("CENTER", v, "TOP", 0, -100)
  v.k = CreateFrame("Frame", nil, v) v.k:SetSize(150, 150) v.k:SetPoint("TOP", 0, -10)
  v.c = B.Case(v.k, 150) v.c:SetPoint("CENTER")
  v.passe = B.Reflet(v.k, 150, 150, B.Masque(v.k, true))
  v.t = B.Texte(v, 25, "CENTER", "Light") v.t:SetPoint("TOP", 0, -178) v.t:SetWidth(230)
  v.p = B.Texte(v, 20, "CENTER", "SemiBold") v.p:SetPoint("TOP", v.t, "BOTTOM", 0, -10)
  v.s = B.Texte(v, 18, "CENTER") v.s:SetPoint("TOP", v.p, "BOTTOM", 0, -8) v.s:SetTextColor(1, .6, .55)
  local bb = f.Bloc(760, 44, "TOPLEFT", 484, -944, { dy = -24, delai = .2 }) bb:SetFrameLevel(bb:GetFrameLevel() + 20)
  f.reparer = B.Bouton(bb, 230, 42, "Réparer", function() RepairAllItems() PlaySound(SOUNDKIT.ITEM_REPAIR) f.Rafraichit() end, true) f.reparer:SetPoint("LEFT")
  f.gris = B.Bouton(bb, 210, 42, "Vendre le gris", function() C_MerchantFrame.SellAllJunkItems() end) f.gris:SetPoint("LEFT", 238, 0)
  f.or_ = B.Texte(bb, 21, "LEFT", "SemiBold") f.or_:SetPoint("LEFT", 474, 0)
  B.Relais(f, { cadre = function() return MerchantFrame end, tsm = "VENDORING", ferme = CloseMerchant })
  local e = CreateFrame("Frame")
  -- Le jeu peut filtrer les articles selon la classe, et son menu de filtre n'est pas repris ici : tout est demandé.
  local function tousArticles()
    if not SetMerchantFilter or not LE_LOOT_FILTER_ALL or GetMerchantFilter and GetMerchantFilter() == LE_LOOT_FILTER_ALL then return end
    SetMerchantFilter(LE_LOOT_FILTER_ALL) if f:IsShown() then f.Rafraichit() end
  end
  e:RegisterEvent("MERCHANT_SHOW") e:RegisterEvent("MERCHANT_CLOSED")
  e:SetScript("OnEvent", B.Garde("marchand", function(_, n) if n == "MERCHANT_SHOW" then nombre = 1 f.nombre.Va(1, true) f.segments.Va(1, true) tousArticles() f.Ouvre() C_Timer.After(.1, tousArticles) else f.Finit() end end))
end)

-- Butin : liste à droite, lueur proportionnelle à la rareté, animation vers le sac au ramassage.
B.ModuleFenetre("butin", function()
  local f, dernier
  local HB = 58
  local function contenu()
    local l = {}
    for i = 1, GetNumLootItems() do
      if GetLootSlotType(i) ~= 0 then
        local t, nom, nb, _, q, bloque, quete = GetLootSlotInfo(i)
        l[#l + 1] = { i = i, texture = t, nom = nom and nom:gsub("\n", " "), nb = nb, q = q, quete = quete, bloque = bloque }
      end
    end
    return l
  end
  local function maj(_, neuf)
    local l = contenu()
    if #l == 0 and not neuf then f.temoin:Hide() return end
    f.liste.Donne(l, neuf)
    if neuf then
      for k, r in ipairs(f.liste.rangs) do
        local d = l[k]
        r.jet:SetAlpha(0)
        if d and (d.q or 1) > 1 then
          local a, b, c = B.Qualite(d.q)
          r.jet:SetVertexColor(a, b, c)
          B.Tween(r, "m_j", 0, 1, 1.1, function(_, v) r.jet:SetSize(90, 40 + 110 * d.q * B.Sortie(v)) r.jet:SetAlpha(math.sin(math.min(1, v * 1.02) * math.pi) ^ .7) end, .1 + k * .06, B.Douce)
        end
      end
    end
  end
  f = B.Fen({ cle = "butin", titre = "Butin", l = 420, h = 440, point = "RIGHT", x = -250, y = -60, maj = B.Garde("butin", maj), evs = { "LOOT_SLOT_CLEARED", "LOOT_SLOT_CHANGED" }, ferme = function() CloseLoot() end })
  local fond = f:CreateTexture(nil, "BACKGROUND") fond:SetTexture(B.IMG .. "lueur") fond:SetPoint("CENTER", f, "TOP", 0, -170) fond:SetSize(1000, 900) fond:SetVertexColor(.01, .016, .025, .95)
  f.liste = B.Liste(f, 420, 380, HB, function(r)
    ligne(r, HB)
    r.nuit = B.Lamelle(r, .04, .06, .08, .8)
    r.jet = B.Lumiere(r, "cone", 90, 60, B.OR, 1, "OVERLAY", 4) r.jet:SetPoint("BOTTOM", r.c, "BOTTOM", 0, 2) r.jet:SetAlpha(0)
    r:SetScript("OnClick", function() local d = r.donnee if d and not HandleModifiedItemClick(GetLootSlotLink(d.i)) then dernier = GetTime() B.Vol(d.texture, r.c)
      -- Maître du butin : le menu du jeu lit l'objet choisi sur sa propre fenêtre.
      if LootFrame then LootFrame.selectedLootFrame, LootFrame.selectedSlot, LootFrame.selectedItemLink, LootFrame.selectedQuality, LootFrame.selectedItemName, LootFrame.selectedTexture = r, d.i, GetLootSlotLink(d.i), d.q, d.nom, d.texture end
      -- Un autre objet choisi : l'attribution en cours se ferme, sinon elle donnerait celui-ci sous le nom du précédent.
      if MasterLooterFrame then MasterLooterFrame:Hide() end
      StaticPopup_Hide("CONFIRM_LOOT_DISTRIBUTION") LootSlot(d.i) end end)
    r:HookScript("OnEnter", function() if r.donnee and GetLootSlotLink(r.donnee.i) then GameTooltip:SetOwner(r, "ANCHOR_RIGHT") GameTooltip:SetLootItem(r.donnee.i) GameTooltip:Show() end end)
  end, function(r, d)
    r.c.Met(d.texture, d.q, d.nb) B.MarqueObjet(r.c, B.Usage(GetLootSlotLink(d.i))) nomme(r, d.nom, d.q)
    -- L'objet pris laisse sa ligne au suivant : l'info-bulle le suit.
    if GameTooltip:GetOwner() == r and r:IsMouseOver() then if GetLootSlotLink(d.i) then GameTooltip:SetLootItem(d.i) GameTooltip:Show() else GameTooltip:Hide() end end
    r.s:SetText(d.quete and "|cffe9bd77Objet de quête|r" or d.bloque and "Réservé au groupe" or "") r.opacite = d.bloque and .5 or 1
    r.t:ClearAllPoints() if d.quete or d.bloque then r.t:SetPoint("TOPLEFT", HB * 1.2 + 12, -HB / 2 + 21) else r.t:SetPoint("LEFT", HB * 1.2 + 10, 0) end
  end, 1, 6, "droit")
  f.liste:SetPoint("TOPLEFT", 0, -56)
  B.Fantome(LootFrame)
  -- Attribution par le maître du butin : fenêtre du jeu, enfant de celle qui vient d'être cachée.
  local attribue = MasterLooterFrame
  if attribue then attribue:SetParent(UIParent) attribue:SetFrameStrata("DIALOG") end
  local e, ouvert, cadavre = CreateFrame("Frame"), false, 0
  e:RegisterEvent("LOOT_OPENED") e:RegisterEvent("LOOT_CLOSED")
  e:SetScript("OnEvent", B.Garde("butin", function(_, n, auto)
    ouvert = n == "LOOT_OPENED" cadavre = cadavre + 1
    if not ouvert then f.temoin:Hide() if attribue then attribue:Hide() end
    elseif auto then
      -- Ramassage automatique : pas de fenêtre, les objets filent du centre de l'écran vers le sac. Elle ne s'ouvre que s'il reste quelque chose.
      for k, d in ipairs(contenu()) do if k <= 6 then B.Vol(d.texture, nil, (k - 1) * .09) end end
      local celui = cadavre
      C_Timer.After(.6, B.Garde("reste du butin", function() if ouvert and celui == cadavre and GetNumLootItems() > 0 then f.temoin:Show() end end))
    else f.temoin:Show() end
  end))
end)

-- Prix relevés chez les maîtres de classe, pour tous les personnages. Le grimoire les affiche. La réputation peut les faire varier un peu.
local function couts() local d = BIGILUA_DB if type(d.couts) ~= "table" then d.couts = {} end return d.couts end
function B.CoutSort(nom, niveau) local c = nom and niveau and couts()[nom .. "|" .. niveau] return type(c) == "number" and c or nil end
local function retient(nom, niveau, cout)
  if not (IsTradeskillTrainer and IsTradeskillTrainer()) and (niveau or 0) > 0 and (cout or 0) > 0 then couts()[nom .. "|" .. niveau] = cout end
end

B.ModuleFenetre("maître", function()
  local f, suite, sur, demande, attente = nil, false, nil, nil, nil
  local function services()
    local l, prix, possibles, metiers = {}, 0, 0, 0
    for i = 1, GetNumTrainerServices() do
      local nom, etat, t, niveau = GetTrainerServiceInfo(i)
      if nom and etat ~= "used" and etat ~= "header" then
        local cout, metier = GetTrainerServiceCost(i)
        if not metier then retient(nom, niveau, cout) end
        l[#l + 1] = { i = i, nom = nom, t = t, niveau = niveau or 0, cout = cout or 0, metier = metier, ok = etat == "available" }
        if etat == "available" then if metier then metiers = metiers + 1 else prix, possibles = prix + (cout or 0), possibles + 1 end end
      end
    end
    table.sort(l, function(a, b) if a.ok ~= b.ok then return a.ok end if a.niveau ~= b.niveau then return a.niveau < b.niveau end return a.i < b.i end)
    return l, prix, possibles, metiers
  end
  local function maj(_, neuf)
    f.titre:SetText(UnitName("npc") or "Maître")
    local l, prix, n, metiers = services()
    f.liste.Donne(l, neuf)
    f.vide:SetShown(#l == 0)
    f.or_:SetText(B.Argent(GetMoney()))
    f.tout.t:SetText(n == 0 and (metiers > 0 and "Choisir un métier dans la liste" or "Rien à apprendre ici") or n == 1 and "Apprendre   " .. B.Argent(prix) or "Tout apprendre (" .. n .. ")   " .. B.Argent(prix))
    local moins = math.huge for _, s in ipairs(l) do if s.ok and not s.metier then moins = math.min(moins, s.cout) end end
    f.tout.eteint = n == 0 or moins > GetMoney() f.tout.Peint()
    -- « Tout apprendre » : un sort à la fois, au rythme des réponses du serveur. Un nouveau métier se choisit à la main.
    if suite then
      local o = nil
      for _, s in ipairs(l) do if s.ok and not s.metier and s.cout <= GetMoney() then o = s break end end
      -- Deux évènements peuvent arriver pour un même achat : on n'achète jamais deux fois le même sort.
      local cle = o and table.concat({ o.i, o.nom, o.niveau, o.cout, n }, "|")
      if not o then suite = false
      elseif demande ~= cle then
        local jeton = {}
        demande, attente = cle, jeton
        -- Achat resté sans réponse : la suite est abandonnée, un clic ultérieur ne la relance pas.
        C_Timer.After(3, function() if attente == jeton then suite = false end end)
        BuyTrainerService(o.i)
      end
    end
  end
  f = B.Fen({ cle = "maitre", titre = "Maître", scene = "cote", ferme = function() suite, sur = false, nil CloseTrainer() end, maj = B.Garde("maître", maj), evs = { "TRAINER_UPDATE", "TRAINER_SERVICE_INFO_NAME_UPDATE", "PLAYER_MONEY" },
    ouvre = function() f.hote.Montre() f.hote.Tourne() f.socle.Nait() end })
  hote(f)
  local bl = f.Bloc(640, 680, "TOPLEFT", 480, -216, { duree = .3 }) bl:SetFrameLevel(bl:GetFrameLevel() + 20)
  f.liste = B.Liste(bl, 640, 680, 58, function(r)
    ligne(r, 58)
    r:SetScript("OnClick", function()
      local o = r.donnee
      if not o or not o.ok or o.cout > GetMoney() then return end
      if o.metier and sur ~= o.nom then sur = o.nom B.Arme() maj() return end
      if o.metier and B.Double() then return end
      -- Le sort acheté quitte la liste, le suivant monte sous la souris : le second clic d'un double clic l'achèterait.
      if GetTime() - (f.achat or 0) < .6 then return end
      f.achat = GetTime()
      sur, suite = nil, false BuyTrainerService(o.i)
    end)
    r:HookScript("OnEnter", function() if r.donnee then GameTooltip:SetOwner(r, "ANCHOR_RIGHT") GameTooltip:SetTrainerService(r.donnee.i) GameTooltip:Show() end end)
  end, function(r, o)
    -- Le sort appris laisse sa ligne au suivant : l'info-bulle le suit.
    if GameTooltip:GetOwner() == r and r:IsMouseOver() then GameTooltip:SetTrainerService(o.i) GameTooltip:Show() end
    r.c.Met(o.t) r.c.i:SetDesaturated(not o.ok) r.t:SetText(o.nom) r.opacite = o.ok and 1 or .5
    r.s:SetText(sur == o.nom and "|cffe9bd77Nouveau métier : cliquez à nouveau pour confirmer|r" or (o.cout > 0 and (o.cout > GetMoney() and "|cfff16d76" or "|cffb4c4d0") .. B.Argent(o.cout) .. "|r" or "Gratuit") .. (o.ok and "" or o.niveau > UnitLevel("player") and "   |cfff16d76niveau " .. o.niveau .. "|r" or "   |cfff16d76prérequis manquant|r"))
  end, 1, 6, "droit")
  f.liste:SetPoint("TOPLEFT")
  f.vide = B.Texte(f, 26, "LEFT", "Light") f.vide:SetPoint("TOPLEFT", 640, -400) f.vide:SetText("Tout est déjà appris ici.") f.vide:SetTextColor(.82, .88, .91)
  local bb = f.Bloc(760, 44, "TOPLEFT", 484, -916, { dy = -24, delai = .2 }) bb:SetFrameLevel(bb:GetFrameLevel() + 20)
  f.tout = B.Bouton(bb, 320, 42, "Tout apprendre", function() if not suite then suite, demande = true, nil maj() end end, true) f.tout:SetPoint("LEFT")
  f.or_ = B.Texte(bb, 21, "LEFT", "SemiBold") f.or_:SetPoint("LEFT", 346, 0)
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "TRAINER_SHOW", "TRAINER_CLOSED", "ADDON_LOADED" }) do e:RegisterEvent(n) end
  e:SetScript("OnEvent", B.Garde("maître", function(_, n)
    if ClassTrainerFrame and not f.efface then f.efface = true B.Fantome(ClassTrainerFrame) end
    if n == "TRAINER_SHOW" then f.temoin:Show() elseif n == "TRAINER_CLOSED" then f.temoin:Hide() end
  end))
end)

-- Vente du gris et réparation automatiques, au choix du joueur et désactivées au départ. Elles marchent aussi avec la fenêtre du jeu.
B.modules[#B.modules + 1] = { "marchand automatique", function()
  local ouvert, attend
  local function dit(s) if B.Avis then B.Avis(s) elseif DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(s) end end
  local function repare()
    attend = false
    if not ouvert or not B.db.repareAuto or not CanMerchantRepair() then return end
    local cout, possible = GetRepairAllCost()
    if not possible or cout <= 0 then return end
    if cout > GetMoney() then return true end
    RepairAllItems() PlaySound(SOUNDKIT.ITEM_REPAIR) dit("Réparé pour " .. B.Argent(cout))
  end
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_MONEY" }) do e:RegisterEvent(n) end
  e:SetScript("OnEvent", B.Garde("marchand automatique", function(_, n)
    if n == "MERCHANT_CLOSED" then ouvert, attend = false, false return end
    -- L'or de la vente arrive après elle : la réparation est retentée à ce moment.
    if n == "PLAYER_MONEY" then if attend then attend = repare() or false end return end
    ouvert = true
    local gris = B.db.venteAuto and C_MerchantFrame.IsSellAllJunkEnabled() and C_MerchantFrame.GetNumJunkItems() or 0
    if gris > 0 then C_MerchantFrame.SellAllJunkItems() dit(gris .. (gris > 1 and " objets gris vendus" or " objet gris vendu")) end
    attend = repare() or false
    if attend then C_Timer.After(3, function() if ouvert and attend then attend = false dit("Pas assez d'or pour tout réparer") end end) end
  end))
end }
