local _, B = ...
-- Collections : modèle 3D au centre, liste à gauche.
B.ModuleFenetre("collections", function()
  local G = B.GLACE
  local f, filtre, choix = nil, "", {}
  local function montures()
    local l = {}
    for _, id in ipairs(C_MountJournal.GetMountIDs()) do
      local nom, sort, image, actif, utile, _, favori, _, _, cache, eue = C_MountJournal.GetMountInfoByID(id)
      if nom and eue and not cache then l[#l + 1] = { id = id, nom = nom, sort = sort, image = image, actif = actif, utile = utile, favori = favori } end
    end
    return l
  end
  local function mascottes()
    local l, ici = {}, C_PetJournal.GetSummonedPetGUID()
    for _, id in ipairs(C_PetJournal.GetOwnedPetIDs() or {}) do
      local _, perso, niv, _, _, forme, favori, nom, image, _, _, source, desc = C_PetJournal.GetPetInfoByPetID(id)
      if nom then l[#l + 1] = { id = id, nom = perso or nom, vrai = perso and nom, image = image, forme = forme, favori = favori, actif = ici == id, utile = true, desc = desc, source = source, niv = niv } end
    end
    return l
  end
  local function jouets()
    local l = {}
    for i = 1, C_ToyBox.GetNumFilteredToys() do
      local id = C_ToyBox.GetToyFromIndex(i)
      if id and id > 0 and PlayerHasToy(id) then
        local _, nom, image, favori, _, q = C_ToyBox.GetToyInfo(id)
        if nom then l[#l + 1] = { id = id, nom = nom, image = image, favori = favori, q = q, utile = true, jouet = true } end
      end
    end
    return l
  end
  local SOURCES = { montures, mascottes, jouets }
  local function expose(d, neuf)
    f.Montre(f.scene, d ~= nil) f.Montre(f.carton, d ~= nil)
    f.agir:SetShown(d ~= nil) if not d then f.agir.d = nil B.VerifiePrise() f.hasard:Hide() return end
    local desc, source, forme = d.desc, d.source, d.forme
    if f.segments.choisi == 1 then
      forme, desc, source = C_MountJournal.GetMountInfoExtraByID(d.id)
      if not forme then local t = C_MountJournal.GetMountAllCreatureDisplayInfoByID(d.id) forme = t and t[1] and t[1].creatureDisplayID end
    end
    f.nom:SetText(d.nom) f.vrai:SetText(d.vrai or d.niv and "Niveau " .. d.niv or "")
    f.desc:SetText((desc or "") .. ((source or "") ~= "" and "\n\n" .. source or ""))
    f.bete:SetShown(not d.jouet) f.boite:SetShown(d.jouet or false)
    if d.jouet then f.boite.c.Met(d.image, d.q) end
    f.agir.d = d B.VerifiePrise() f.hasard:SetShown(not d.jouet)
    f.agir.t:SetText(d.jouet and "Utiliser" or d.actif and (f.segments.choisi == 1 and "Descendre" or "Renvoyer") or f.segments.choisi == 1 and "Monter" or "Appeler")
    f.agir.eteint = not d.utile and not d.actif f.agir.Peint()
    if neuf then
      if forme and not d.jouet then f.bete.Image(forme) f.bete.Tourne() end
      f.socle.Nait()
      -- Transition entre deux modèles.
      B.Tween(f.scene, "m_i", 0, 1, .75, function(_, v)
        local s = math.sin(v * math.pi)
        f.jour:SetPoint("CENTER", f.scene, "CENTER", -420 + 840 * v, 0) f.jour:SetAlpha(s * .8)
        local a = math.max(0, math.min(1, v * 2 - .4)) f.bete:SetAlpha(a) f.boite:SetAlpha(a) f.boite:SetScale(.86 + .14 * v)
        f.nom:SetPoint("TOPLEFT", 60 * (1 - v), -34)
      end, 0, B.Douce)
    end
  end
  local function maj(_, neuf)
    local vue = f.segments.choisi
    local l, t = SOURCES[vue](), {}
    for _, d in ipairs(l) do if filtre == "" or B.Pli(d.nom):find(filtre, 1, true) then t[#t + 1] = d end end
    table.sort(t, function(a, b) if (a.favori or false) ~= (b.favori or false) then return a.favori or false end return a.nom < b.nom end)
    f.detail:SetText(#l == 0 and "" or #l .. ({ #l > 1 and " montures" or " monture", #l > 1 and " mascottes" or " mascotte", #l > 1 and " jouets" or " jouet" })[vue])
    local d
    for _, x in ipairs(t) do if x.id == choix[vue] then d = x end end
    local change = not d
    if not d then for _, x in ipairs(t) do if x.actif then d = x end end d = d or t[1] choix[vue] = d and d.id end
    f.liste.Donne(t, neuf)
    f.vide:SetText(#t > 0 and "" or filtre ~= "" and "Rien à ce nom." or ({ "Aucune monture pour l'instant.", "Aucune mascotte pour l'instant.", "Aucun jouet pour l'instant." })[vue])
    expose(d, neuf or change)
  end
  f = B.Fen({ cle = "collections", titre = "Collections", scene = "plein", maj = B.Garde("collections", maj), evs = { "NEW_MOUNT_ADDED", "COMPANION_UPDATE", "PET_JOURNAL_LIST_UPDATE", "TOYS_UPDATED", "MOUNT_JOURNAL_USABILITY_CHANGED", "PLAYER_MOUNT_DISPLAY_CHANGED" } })
  local bs = f.Bloc(700, 40, "TOPLEFT", 122, -182, { dx = -50, delai = .06 })
  f.segments = B.Segments(bs, { "Montures", "Mascottes", "Jouets" }, function() maj(nil, true) end, 19) f.segments:SetPoint("LEFT") f.segments.Va(1, true)
  local bl = f.Bloc(470, 680, "TOPLEFT", 118, -246, { duree = .3 })
  B.Recherche(bl, 400, function(t) filtre = B.Pli(t) maj() end):SetPoint("TOPLEFT", 4, 0)
  f.liste = B.Liste(bl, 470, 620, 54, function(r)
    B.Ligne(r, 54)
    r.o = B.Lumiere(r, "point", 26, 26, B.OR, 1, "OVERLAY") r.o:SetPoint("RIGHT", -10, 0)
    r:SetScript("OnClick", function() local d = r.donnee if d then choix[f.segments.choisi] = d.id f.liste.Donne(f.liste.donnees) expose(d, true) end end)
  end, function(r, d)
    r.c.Met(d.image, d.q) r.c.i:SetDesaturation(d.utile and 0 or .55) r.t:SetText(d.nom) r.t:ClearAllPoints() r.t:SetPoint("LEFT", 78, 0) r.s:SetText("")
    r.o:SetAlpha(d.favori and .9 or 0)
    local vif = d.id == choix[f.segments.choisi] local k = vif and 1 or .74 r.t:SetTextColor(k, k, k)
    if vif then r.fond:SetVertexColor(G[1], G[2], G[3], .7) else r.fond:SetVertexColor(.03, .045, .06, .8) end
  end, 1, 5, "droit")
  f.liste:SetPoint("TOPLEFT", 0, -50)
  f.vide = B.Texte(bl, 26, "LEFT", "Light") f.vide:SetPoint("TOPLEFT", 6, -76) f.vide:SetTextColor(.82, .88, .91)
  local s = f.Bloc(840, 860, "TOPLEFT", 600, -110, { duree = .8 })
  f.scene = s
  local g = B.Lumiere(s, "lueur", 1300, 1100, G, .18, "BACKGROUND") g:SetPoint("CENTER")
  f.socle = B.Socle(s, 600, G) f.socle.force = .8 f.socle:SetPoint("BOTTOM", 0, 10)
  f.bete = B.Bete(s, 820, 780, 74) f.bete:SetPoint("BOTTOM", 0, 0) f.bete:SetFrameLevel(s:GetFrameLevel() + 3) f.bete.repos = -.5
  local ombre = B.Image(s, "rond", 10, "BORDER") ombre:SetSize(300, 54) ombre:SetPoint("CENTER", f.socle, "CENTER", 0, 6) ombre:SetVertexColor(.01, .03, .02, .42)
  f.boite = CreateFrame("Frame", nil, s) f.boite:SetSize(150, 150) f.boite:SetPoint("CENTER", 0, -90) f.boite.c = B.Case(f.boite, 150) f.boite.c:SetPoint("CENTER")
  local j = CreateFrame("Frame", nil, s) j:SetAllPoints() j:SetFrameLevel(s:GetFrameLevel() + 9)
  f.jour = B.Lumiere(j, "rayon", 700, 1000, { 1, 1, 1 }, 1, "OVERLAY") f.jour:SetAlpha(0)
  local c = f.Bloc(430, 600, "TOPLEFT", 1420, -300, { dx = 60, delai = .1 })
  B.Nuit(c, 1100, 860, -380, 90, .5)
  f.carton = c
  f.nom = B.Texte(c, 42, "LEFT", "Light") f.nom:SetPoint("TOPLEFT", 0, -34) f.nom:SetWidth(430) f.nom:SetSpacing(6)
  f.vrai = B.Texte(c, 19, "LEFT") f.vrai:SetPoint("TOPLEFT", f.nom, "BOTTOMLEFT", 0, -8) f.vrai:SetTextColor(B.OR[1], B.OR[2], B.OR[3])
  f.desc = B.Texte(c, 19, "LEFT") f.desc:SetPoint("TOPLEFT", f.vrai, "BOTTOMLEFT", 0, -14) f.desc:SetWidth(410) f.desc:SetSpacing(6) f.desc:SetTextColor(.82, .88, .91)
  f.agir = B.Bouton(c, 240, 50, "Monter", function()
    local d = f.agir.d
    if not d then return end
    if f.segments.choisi == 1 then if d.actif then C_MountJournal.Dismiss() else C_MountJournal.SummonByID(d.id) f.temoin:Hide() end
    elseif f.segments.choisi == 2 then C_PetJournal.SummonPetByGUID(d.id) end
  end, true) f.agir:SetPoint("BOTTOMLEFT", 0, 60) f.agir:SetFrameLevel(f.agir:GetFrameLevel() + 20)
  -- Utiliser un jouet est réservé au jeu : le bouton sécurisé se pose dessus.
  f.agir:HookScript("OnEnter", function() local d = f.agir.d if d and d.jouet then B.Prise(f.agir, { type1 = "toy", toy = d.id, juste = function() local x = f.agir.d return f.agir:IsShown() and x and x.jouet and x.id == d.id end, sort = function() B.Anime(f.agir, "m_l", 0, 9, function() end) end }) end end)
  local h = B.Bouton(c, 180, 50, "Au hasard", function() if f.segments.choisi == 1 then C_MountJournal.SummonByID(0) f.temoin:Hide() elseif f.segments.choisi == 2 then C_PetJournal.SummonRandomPet(false) end end) h:SetPoint("BOTTOMLEFT", 252, 60) f.hasard = h
  B.Origine(f, CollectionsMicroButton)
end)
