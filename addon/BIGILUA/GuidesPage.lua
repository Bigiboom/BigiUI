local _, B = ...
-- Page « Guides » : catégories à gauche, liste au milieu, fiche à droite (étapes, ou achats pour un métier).
local CATS = {
  { "vous", "Pour vous" }, { "pex", "Niveaux" }, { "metier", "Métiers" }, { "classe", "Classe" }, { "donjon", "Donjons" }, { "reputation", "Réputations" }, { "collection", "Collections" },
  { "exploration", "Exploration" }, { "aoe", "Chasse" }, { "evenement", "Évènements" }, { "divers", "Divers" },
}
local CIBLES = { 75, 150, 225, 300 }
B.ModuleFenetre("page des guides", function()
  local G, T = B.Guides, B.GLACE
  if B.Eteint("guides") then return end
  local f, cat, choisi, etape, filtre, vue, cats = nil, "vous", nil, nil, "", 1, {}
  local maj
  local function rangee(c)
    local sous = {}
    if c.f == nil and c.dos then sous[#sous + 1] = c.dos elseif c.z then sous[#sous + 1] = c.z end
    if c.d then sous[#sous + 1] = "avec donjons" end
    if c.h and c.h >= .1 and c.c ~= "metier" then sous[#sous + 1] = (("environ %.1f h"):format(c.h):gsub("%.", ",")) end
    sous[#sous + 1] = c.s
    return { c = c, nom = (c.t:gsub("%s*%(niv%. [%d%-]+%)", "")), sous = table.concat(sous, " · ") }
  end
  local function donnees()
    local l = {}
    if filtre ~= "" then
      for _, c in ipairs(G.Liste()) do if B.Pli(c.t .. " " .. (c.z or "") .. " " .. (c.dos or "")):find(filtre, 1, true) then l[#l + 1] = rangee(c) end end
      return l
    end
    if cat == "vous" then
      local p = G.Plan()
      if p and G.Fiche(p.id) then l[#l + 1] = { titre = "En cours" } l[#l + 1] = rangee(G.Fiche(p.id)) end
      local s = G.Suggestions()
      if #s > 0 then l[#l + 1] = { titre = "Niveau " .. UnitLevel("player") } for _, c in ipairs(s) do if not (p and p.id == c.id) then l[#l + 1] = rangee(c) end end end
      local m = G.Metiers()
      if #m > 0 then l[#l + 1] = { titre = "Vos métiers" } for _, c in ipairs(m) do if not (p and p.id == c.id) then l[#l + 1] = rangee(c) end end end
      return l
    end
    for _, c in ipairs(G.Liste()) do if c.c == cat then l[#l + 1] = rangee(c) end end
    table.sort(l, function(a, b)
      local x, y = a.c.a or 99, b.c.a or 99
      if cat == "pex" or cat == "aoe" or cat == "donjon" then if x ~= y then return x < y end if (a.c.d or false) ~= (b.c.d or false) then return not a.c.d end end
      if a.nom ~= b.nom then return a.nom < b.nom end
      return a.c.id < b.c.id
    end)
    return l
  end
  local function remplit(neuf)
    local l = donnees()
    f.liste.Donne(l, neuf)
    f.rien:SetShown(#l == 0) f.rien:SetText(filtre ~= "" and "Aucun guide à ce nom." or "Aucun guide ici pour ce personnage.")
    -- Montée en niveau : la liste s'ouvre à la hauteur du personnage.
    if neuf and cat == "pex" and filtre == "" then
      local niveau = UnitLevel("player")
      for i, x in ipairs(l) do if (x.c.b or 0) >= niveau then f.liste.but = math.max(0, (i - 2) * 53) f.liste.y = f.liste.but break end end
    end
    return l
  end
  local function fiche(neuf)
    local c = choisi and G.Fiche(choisi)
    local p = c and G.Ouvre(choisi)
    local appli = G.Appli()
    f.Montre(f.fiche, p ~= nil) f.actions:SetShown(p ~= nil and not appli) f.appli:SetShown(p ~= nil and appli ~= nil)
    if appli then f.appli:SetText("Guide suivi dans BigiTools : " .. appli .. ". Il se change dans l'application, puis /reload. Pour suivre un guide d'ici : décocher « Flèche et consignes » dans les options de BigiTools.") end
    if not p then return end
    local suivi = G.Actif() and G.Plan().id == choisi
    f.nom:SetText((c.t:gsub("%s*%(niv%. [%d%-]+%)", "")))
    local s, n = {}, G.Tranche(c)
    if c.sk then s[#s + 1] = "Compétence 1-300" elseif n and c.c ~= "metier" then s[#s + 1] = "Niveau " .. n end
    s[#s + 1] = #p.steps .. (#p.steps > 1 and " étapes" or " étape")
    if suivi then
      local faites = 0
      for _, x in ipairs(p.steps) do if G.Faite(x) then faites = faites + 1 end end
      s[#s + 1] = math.floor(faites / math.max(1, #p.steps) * 100 + .5) .. " % faits"
    end
    s[#s + 1] = "guide " .. c.s
    f.ligne:SetText(table.concat(s, "   ·   "))
    local achats, rang = G.Achats(p, G.Cible(choisi))
    if not achats then vue = 1 end
    f.vues:SetShown(achats ~= nil) f.cible:SetShown(achats ~= nil)
    if achats then
      if f.vues.choisi ~= vue then f.vues.Va(vue, true) end
      local k = 4 for i, v in ipairs(CIBLES) do if v == G.Cible(choisi) then k = i end end
      if f.cible.choisi ~= k then f.cible.Va(k, true) end
      f.rang:SetText("Compétence actuelle : " .. rang)
    end
    f.rang:SetShown(achats ~= nil)
    f.etapes:SetPoint("TOPLEFT", 0, achats and -136 or -104)
    f.etapes:SetShown(vue == 1) f.achats:SetShown(vue == 2)
    if vue == 1 then
      local e, l, la = suivi and G.Etat(), {}, nil
      for i, x in ipairs(p.steps) do
        if not x.hid then
          local ici = e and e.i == x.i
          l[#l + 1] = { n = i, st = x, t = G.Texte(x), fait = suivi and not ici and G.Faite(x) or false, ici = ici }
          if ici then la = #l end
        end
      end
      f.etapes.Donne(l, neuf)
      if neuf and la then f.etapes.but = math.max(0, (la - 4) * 34) f.etapes.y = f.etapes.but end
    else
      f.achats.Donne(achats, neuf) f.complet:SetShown(#achats == 0)
    end
    if vue ~= 2 then f.complet:Hide() end
    f.suivre.t:SetText(suivi and "Arrêter ce guide" or G.Commence(choisi) and "Reprendre ce guide" or "Suivre ce guide")
    f.depuis:SetShown(vue == 1 and etape ~= nil)
    if f.zero.sur and f.zero.sur ~= choisi then f.zero.sur, f.zero.jeton = nil, nil f.zero.t:SetText("Reprendre à zéro") end
    f.zero:SetShown(G.Commence(choisi) or false)
  end
  function maj(_, neuf)
    if not G.Charge() then
      f.absent:Show() f.liste:Hide() f.sommaire:Hide() f.Montre(f.fiche, false) f.actions:Hide() f.appli:Hide() f.rien:Hide()
      return
    end
    f.absent:Hide() f.liste:Show() f.sommaire:Show()
    if #cats == 0 then
      local n = {} for _, c in ipairs(G.Liste()) do n[c.c] = (n[c.c] or 0) + 1 end
      for _, c in ipairs(CATS) do if c[1] == "vous" or n[c[1]] then cats[#cats + 1] = { cle = c[1], nom = c[2], n = n[c[1]] } end end
      f.sommaire.choisi = 1 f.sommaire.Donne(cats, true)
    end
    f.detail:SetText(#G.Liste() .. " pour ce personnage")
    local l = remplit(neuf)
    if not choisi then for _, x in ipairs(l) do if x.c then choisi = x.c.id break end end end
    fiche(neuf)
  end
  local function va(k) cat, filtre = cats[k].cle, "" f.champ:SetText("") f.sommaire.Va(k) local l = remplit(true) choisi, etape = nil, nil for _, x in ipairs(l) do if x.c then choisi = x.c.id break end end fiche(true) end
  -- Ouvre la page, sur un guide ou sur une catégorie.
  function B.PageGuides(id)
    if not G.Charge() then f.temoin:Show() return end
    local c = id and G.Fiche(id)
    if c then choisi, etape, vue = id, nil, 1 end
    if f.temoin:IsShown() then if c then maj(nil, true) else f.temoin:Hide() end return end
    f.temoin:Show()
    if not c and id then for k, x in ipairs(cats) do if x.cle == id then va(k) end end end
  end
  f = B.Fen({ cle = "guides", titre = "Guides", scene = "plein", maj = B.Garde("guides, page", maj), evs = { "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "BAG_UPDATE_DELAYED" } })
  G.Abonne(function() f.Rafraichit() end)

  local bs = f.Bloc(220, 640, "TOPLEFT", 112, -262, { duree = .3 })
  f.sommaire = B.Sommaire(bs, 220, 640, 44, 22, function(k) va(k) end) f.sommaire:SetPoint("TOPLEFT")
  local bl = f.Bloc(480, 760, "TOPLEFT", 320, -190, { duree = .3 })
  B.Nuit(bl, 870, 1120, -240, 200, .62)
  f.champ = B.Recherche(bl, 450, function(t) filtre = B.Pli(t) if f.liste then remplit(true) end end, "Rechercher un guide, une zone") f.champ:SetPoint("TOPLEFT", 14, 0)
  f.liste = B.Liste(bl, 480, 690, 50, function(r)
    r.lame = CreateFrame("Frame", nil, r) r.lame:SetPoint("LEFT", 2, 0) r.lame:SetSize(6, 36) B.Lamelle(r.lame, T[1], T[2], T[3], 1)
    r.g = B.Lumiere(r, "fuite", 400, 46, T, .22, "BACKGROUND") r.g:SetPoint("LEFT", 6, 0)
    B.Survol(r, nil, .13)
    r.t = B.Texte(r, 18, "LEFT") r.t:SetSize(350, 22) r.t:SetWordWrap(false)
    r.s = B.Texte(r, 14, "LEFT") r.s:SetSize(370, 18) r.s:SetWordWrap(false) r.s:SetTextColor(.66, .74, .79)
    r.n = B.Texte(r, 17, "RIGHT", "SemiBold") r.n:SetPoint("RIGHT", -20, 0)
    r.m_s = 0
    function r.Choix(_, v) local a = math.max(0, math.min(1, v)) r.lame:SetAlpha(a) r.g:SetAlpha(a * .24) if r.donnee and not r.donnee.titre then r.t:SetPoint("TOPLEFT", 14 + 14 * v, -5) r.s:SetPoint("TOPLEFT", 14 + 14 * v, -27) end end
    r:SetScript("OnClick", function() local d = r.donnee if not d or d.titre then return end PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) choisi, etape, vue = d.c.id, nil, 1 f.liste.sale = true fiche(true) end)
  end, function(r, d)
    r.t:ClearAllPoints()
    r.t:SetFont(d.titre and B.POLICE:gsub("Medium", "Light") or B.POLICE, (d.titre and 24 or 18) * B.CORPS, "") r.t:SetHeight(d.titre and 28 or 22)
    if d.titre then r.m_s = 0 r.Choix(nil, 0) r.t:SetPoint("LEFT", 4, -8) r.t:SetText(d.titre) r.t:SetTextColor(.82, .88, .91) r.s:SetText("") r.n:SetText("") return end
    local suivi = G.Actif() and G.Plan().id == d.c.id
    r.t:SetPoint("TOPLEFT", 14, -5) r.s:SetPoint("TOPLEFT", 14, -27)
    B.Ressort(r, "m_s", d.c.id == choisi and 1 or 0, r.Choix)
    r.t:SetText(d.nom) if suivi then r.t:SetTextColor(T[1], T[2], T[3]) else r.t:SetTextColor(1, 1, 1) end r.s:SetText(d.sous)
    r.n:SetText(d.c.c ~= "metier" and G.Tranche(d.c) or "")
    local niveau = UnitLevel("player")
    if d.c.a and niveau >= d.c.a - 1 and niveau <= (d.c.b or 60) then r.n:SetTextColor(.56, .88, .64) else r.n:SetTextColor(.72, .78, .8) end
  end, 1, 3, "droit")
  f.liste:SetPoint("TOPLEFT", 0, -52)
  f.rien = B.Texte(bl, 18, "LEFT") f.rien:SetPoint("TOPLEFT", 16, -64) f.rien:SetTextColor(.82, .88, .91) f.rien:Hide()
  f.absent = B.Texte(f, 24, "LEFT", "Light") f.absent:SetPoint("LEFT", 350, 60) f.absent:SetWidth(900) f.absent:SetSpacing(8) f.absent:SetTextColor(.82, .88, .91) f.absent:Hide()
  f.absent:SetText("Les guides n'ont pas pu être lus.\nLe dossier Guides de BigiUI est incomplet : réinstaller BigiUI, puis relancer le jeu.")

  -- Fiche : le même papier que celui des quêtes.
  f.fiche = f.Bloc(800, 760, "TOPLEFT", 826, -150, { dx = 40, delai = .08 })
  B.Nuit(f.fiche, 1060, 1060, -130, 130, .75)
  local papier = f.fiche:CreateTexture(nil, "BACKGROUND", nil, 0) papier:SetTexture(B.IMG .. "feuillet") papier:SetPoint("TOPLEFT", -44, 36) papier:SetSize(880, 720) papier:SetVertexColor(1, .955, .87)
  for _, x in ipairs({ -14, 806 }) do local o = B.Image(f.fiche, "rond", 22, "ARTWORK") o:SetPoint("CENTER", f.fiche, "TOPLEFT", x + 4, 8) o:SetVertexColor(0, 0, 0, .35) local c = B.Image(f.fiche, "rond", 18, "OVERLAY") c:SetPoint("CENTER", f.fiche, "TOPLEFT", x, 12) c:SetVertexColor(.62, .16, .13) local e = B.Lumiere(f.fiche, "point", 12, 12, { 1, .85, .7 }, .8, "OVERLAY", 2) e:SetPoint("CENTER", f.fiche, "TOPLEFT", x - 3, 15) end
  f.nom = B.Texte(f.fiche, 40, "LEFT", "Light") f.nom:SetPoint("TOPLEFT", 0, 0) f.nom:SetSize(780, 50) f.nom:SetWordWrap(false) B.Encre(f.nom)
  f.ligne = B.Texte(f.fiche, 17, "LEFT") f.ligne:SetPoint("TOPLEFT", 3, -54) B.Encre(f.ligne, .85)
  local trait = f.fiche:CreateTexture(nil, "ARTWORK") trait:SetTexture(B.IMG .. "fuite") trait:SetSize(780, 2) trait:SetVertexColor(.35, .22, .16, .8) trait:SetPoint("TOPLEFT", 0, -84)
  -- Métier : étapes ou achats, et jusqu'où monter.
  local function encre(s) for _, b in ipairs(s.boutons) do b.Teinte = function(_, v) B.Encre(b.t, .55 + .45 * v) end b.Teinte(nil, 0) b:SetScript("OnEnter", function() B.Anime(b, "m_t", 1, 16, b.Teinte) end) end s.Teinte({ .62, .16, .13 }) end
  f.vues = B.Segments(f.fiche, { "Étapes", "Achats" }, function(k) vue, etape = k, nil fiche(true) end, 18) f.vues:SetPoint("TOPLEFT", 2, -94) encre(f.vues)
  f.cible = B.Segments(f.fiche, { "75", "150", "225", "300" }, function(k) G.MetCible(choisi, CIBLES[k]) etape = nil fiche(true) end, 18) f.cible:SetPoint("TOPRIGHT", -20, -94) encre(f.cible)
  f.rang = B.Texte(f.fiche, 16, "RIGHT") f.rang:SetPoint("RIGHT", f.cible, "LEFT", -22, 0) B.Encre(f.rang, .85)
  f.etapes = B.Liste(f.fiche, 800, 510, 32, function(r)
    r.fond = B.Lumiere(r, "fuite", 700, 32, { .62, .16, .13 }, .2, "BACKGROUND") r.fond:SetPoint("LEFT", 0, 0) r.fond:SetBlendMode("BLEND") r.fond:SetAlpha(0)
    r.n = B.Texte(r, 15, "RIGHT") r.n:SetPoint("LEFT", 0, 0) r.n:SetWidth(40)
    r.k = B.Image(r, "check", 14) r.k:ClearAllPoints() r.k:SetPoint("RIGHT", r, "LEFT", 40, 0) r.k:SetVertexColor(.14, .4, .2)
    r.t = B.Texte(r, 17, "LEFT") r.t:SetPoint("LEFT", 56, 0) r.t:SetSize(700, 22) r.t:SetWordWrap(false)
    r:SetScript("OnClick", function() local d = r.donnee etape = etape ~= d.st.i and d.st.i or nil f.etapes.sale = true f.depuis:SetShown(etape ~= nil) end)
    r:SetScript("OnEnter", function()
      local d = r.donnee
      if not d then return end
      GameTooltip:SetOwner(r, "ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("TOPRIGHT", r, "TOPLEFT", -40, 4)
      GameTooltip:SetText("Étape " .. d.n .. (d.st.z and " · " .. d.st.z or ""), 1, 1, 1)
      for _, t in ipairs(G.Texte(d.st, true)) do GameTooltip:AddLine(t, .9, .94, .96, true) end
      for _, t in ipairs(d.st.n or {}) do GameTooltip:AddLine(t, B.OR[1], B.OR[2], B.OR[3], true) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end, function(r, d)
    r.n:SetShown(not d.fait) r.k:SetShown(d.fait) r.n:SetText(d.n) r.t:SetText(d.t)
    B.Encre(r.n, .7) B.Encre(r.t, d.fait and .5 or 1, d.ici and { .55, .12, .1 } or nil)
    r.fond:SetAlpha(d.st.i == etape and .34 or d.ici and .2 or 0)
  end, 1, 2, "droit")
  f.etapes:SetPoint("TOPLEFT", 0, -136)
  f.achats = B.Liste(f.fiche, 800, 510, 46, function(r)
    r.c = B.Case(r, 38) r.c:SetPoint("LEFT", 10, 0)
    r.t = B.Texte(r, 18, "LEFT") r.t:SetPoint("LEFT", 62, 0) r.t:SetSize(520, 24) r.t:SetWordWrap(false) B.Encre(r.t)
    r.n = B.Texte(r, 22, "RIGHT", "SemiBold") r.n:SetPoint("RIGHT", -40, 0) B.Encre(r.n)
    r:SetScript("OnEnter", function() if r.donnee then GameTooltip:SetOwner(r, "ANCHOR_RIGHT") GameTooltip:SetItemByID(r.donnee.id) GameTooltip:Show() end end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function() local _, lien = C_Item.GetItemInfo(r.donnee.id) if lien and IsModifiedClick("CHATLINK") and ChatFrameUtil and ChatFrameUtil.InsertLink then ChatFrameUtil.InsertLink(lien) end end)
  end, function(r, d)
    r.c.Met(C_Item.GetItemIconByID(d.id), C_Item.GetItemQualityByID(d.id)) r.t:SetText(d.nom) r.n:SetText("× " .. d.n)
  end, 1, 2, "droit")
  f.achats:SetPoint("TOPLEFT", 0, -136) f.achats:Hide()
  f.complet = B.Texte(f.fiche, 20, "LEFT") f.complet:SetPoint("TOPLEFT", 12, -150) f.complet:SetText("Rien à acheter : tout est déjà en sac ou en banque.") B.Encre(f.complet) f.complet:Hide()

  f.actions = CreateFrame("Frame", nil, f.fiche) f.actions:SetPoint("BOTTOMLEFT", 0, 6) f.actions:SetSize(800, 40)
  f.appli = B.Texte(f.fiche, 17, "LEFT") f.appli:SetPoint("BOTTOMLEFT", 3, 6) f.appli:SetSize(780, 44) f.appli:SetTextColor(.82, .88, .91) f.appli:Hide()
  f.suivre = B.Bouton(f.actions, 210, 40, "Suivre ce guide", function()
    if G.Actif() and G.Plan().id == choisi then G.Arrete() else G.Suit(choisi) G.Lis() end
    maj()
  end, true) f.suivre:SetPoint("LEFT")
  f.zero = B.Bouton(f.actions, 190, 40, "Reprendre à zéro", function()
    -- Les étapes validées à la main ne se retrouvent pas : second clic demandé.
    if f.zero.sur ~= choisi then
      local jeton = {} f.zero.sur, f.zero.jeton = choisi, jeton B.Arme() f.zero.t:SetText("Effacer l'avancée ?")
      C_Timer.After(3, function() if f.zero.jeton == jeton then f.zero.sur, f.zero.jeton = nil, nil f.zero.t:SetText("Reprendre à zéro") end end)
      return
    end
    if B.Double() then return end
    f.zero.sur, f.zero.jeton = nil, nil f.zero.t:SetText("Reprendre à zéro") G.Recommence(choisi) maj()
  end) f.zero:SetPoint("LEFT", 218, 0)
  f.depuis = B.Bouton(f.actions, 240, 40, "Commencer à cette étape", function() if etape then G.Aller(choisi, etape) etape = nil maj() end end) f.depuis:SetPoint("RIGHT", -10, 0)
end)
