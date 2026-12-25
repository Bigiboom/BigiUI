local _, B = ...
-- Groupes : choisir une destination, voir les groupes qui se forment, proposer le sien.
local L = C_LFGList
local ROLES = { { "TANK", "Tank", "shield", { .42, .66, 1 } }, { "HEALER", "Soin", "sparkles", { .45, .95, .6 } }, { "DAMAGER", "Dégâts", "swords", { 1, .5, .42 } } }
local function muet() return C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() or false end

B.ModuleFenetre("groupes", function()
  local G = B.GLACE
  local cherchee -- catégorie de la dernière recherche : ses résultats ne s'affichent que là
  local f, cat, prises, cherche, message, roles = nil, nil, {}, false, "", { tank = false, healer = false, dps = true }
  local function categories()
    local l = {}
    for _, c in ipairs(L.GetAvailableCategories() or {}) do local i = L.GetLfgCategoryInfo(c) if i and i.name then l[#l + 1] = { id = c, nom = i.name } end end
    return l
  end
  local function activites()
    local l, moi = {}, UnitLevel("player")
    if not cat then return l end
    for _, a in ipairs(L.GetAvailableActivities(cat) or {}) do
      local i = L.GetActivityInfoTable(a)
      if i then
        local bas, haut = (i.minLevelSuggestion or 0) > 0 and i.minLevelSuggestion or i.minLevel or 0, i.maxLevelSuggestion or 0
        l[#l + 1] = { id = a, nom = i.shortName ~= "" and i.shortName or i.fullName, bas = bas, haut = haut, places = i.maxNumPlayers, bon = moi >= bas and (haut == 0 or moi <= haut + 2), ordre = i.orderIndex or 0 }
      end
    end
    -- Destinations accessibles au niveau du joueur en premier.
    table.sort(l, function(a, b) if a.bon ~= b.bon then return a.bon end if a.bas ~= b.bas then return a.bas < b.bas end return a.nom < b.nom end)
    return l
  end
  local function choix() local l = {} for a in pairs(prises) do l[#l + 1] = a end table.sort(l) return l end
  local function resultats()
    local l = {}
    if muet() or cherchee ~= cat then return l end
    local _, ids = L.GetFilteredSearchResults()
    for _, id in ipairs(ids or {}) do
      local r = L.GetSearchResultInfo(id)
      if r and not r.isDelisted and not r.hasSelf then
        local chef = L.GetSearchResultLeaderInfo(id) or {}
        local n = L.GetSearchResultMemberCounts(id) or {}
        local noms = {}
        for k, a in ipairs(r.activityIDs or {}) do do local i = L.GetActivityInfoTable(a) noms[k] = i and i.shortName ~= "" and i.shortName or i and i.fullName end end
        l[#l + 1] = { id = id, acts_ = r.activityIDs or {}, chef = r.leaderName, membres = r.numMembers or 1, texte_ = r.comment, titre_ = r.name, but = (noms[1] or "") .. (#(r.activityIDs or {}) > 1 and "  |cffa9b8c1+ " .. #r.activityIDs - 1 .. "|r" or ""), buts = table.concat(noms, "\n"), code = chef.classFilename, niv = chef.level, age = r.age or 0,
          TANK = n.TANK or 0, HEALER = n.HEALER or 0, DAMAGER = (n.DAMAGER or 0) + (n.NOROLE or 0), amis = (r.numBNetFriends or 0) + (r.numCharFriends or 0) + (r.numGuildMates or 0) }
      end
    end
    -- Destinations cochées en premier : la recherche du jeu peut en renvoyer d'autres.
    for _, d in ipairs(l) do d.voulu = next(prises) == nil or false for _, a in ipairs(d.acts_) do if prises[a] then d.voulu = true end end end
    table.sort(l, function(a, b) if a.voulu ~= b.voulu then return a.voulu end if a.amis ~= b.amis then return a.amis > b.amis end return a.age < b.age end)
    -- Séparateur entre les destinations cochées et les autres.
    for k, d in ipairs(l) do if not d.voulu then table.insert(l, k, { marche = k == 1 and "Aucun groupe pour cette sélection. Autres groupes :" or "Autres propositions" }) break end end
    return l
  end
  local function attente()
    local l = {}
    for i = 1, GetMaxBattlefieldID() do
      local etat, carte = GetBattlefieldStatus(i)
      if etat == "queued" then l[#l + 1] = "En file : " .. (carte or "") elseif etat == "confirm" then l[#l + 1] = "|cffe9bd77Champ de bataille prêt : " .. (carte or "") .. "|r" end
    end
    return table.concat(l, "   ")
  end
  local function maj(_, neuf)
    local cs = categories()
    if not cat and cs[1] then cat = cs[1].id end
    f.cats.Donne(cs)
    for k, c in ipairs(cs) do if c.id == cat then f.cats.Va(k) end end
    f.acts.Donne(activites(), neuf)
    local r = resultats()
    f.liste.Donne(r, neuf == true or neuf == "res")
    local n, noms = 0, {}
    local tous = 0 for _, d in ipairs(r) do if not d.marche then tous = tous + 1 end if d.voulu then n = n + 1 end end
    for a in pairs(prises) do local i = L.GetActivityInfoTable(a) noms[#noms + 1] = i and (i.shortName ~= "" and i.shortName or i.fullName) end
    f.res:SetText(#r == 0 and "" or (#noms == 0 and "Toutes les destinations" or #noms == 1 and noms[1] or #noms .. " destinations") .. " : " .. n .. (n > 1 and " groupes" or " groupe") .. (tous > n and "   |cffa9b8c1" .. "puis " .. tous - n .. (tous - n > 1 and " autres" or " autre") .. "|r" or ""))
    local n, inscrit = #choix(), L.HasActiveEntryInfo()
    f.detail:SetText(tous > 0 and tous .. (tous > 1 and " groupes" or " groupe") or "")
    f.nuit:SetAlpha(#r > 0 and .88 or .2)
    f.vide:SetText(#r > 0 and "" or #cs == 0 and "La recherche de groupe n'est pas accessible à ce personnage." or muet() and "Le jeu cache les groupes ici pour le moment." or cherche and cherchee == cat and "Recherche…" or message ~= "" and message or "Choisissez une ou plusieurs destinations,\npuis lancez la recherche.")
    f.lancer.t:SetText(n > 1 and "Chercher (" .. n .. ")" or n == 1 and "Chercher" or "Tout chercher")
    f.proposer.t:SetText(inscrit and "Retirer mon annonce" or "Proposer mon groupe")
    f.proposer.eteint = not inscrit and n == 0 f.proposer.Peint()
    f.lancer.eteint = #cs == 0 f.lancer.Peint()
    local x = L.HasActiveEntryInfo() and "|cff9fe8b0Annonce en ligne.|r" or ""
    f.etat:SetText(x .. (x ~= "" and "   " or "") .. attente())
    for k, b in ipairs(f.roles) do B.Anime(b, "m_r", roles[({ "tank", "healer", "dps" })[k]] and 1 or 0, 12, b.Teinte) end
  end
  local function envoieRoles()
    C_LFGListRoles.SetRoles({ tank = roles.tank, healer = roles.healer, dps = roles.dps })
    if IsInGroup() then UnitSetRole("player", roles.tank and "TANK" or roles.healer and "HEALER" or "DAMAGER") end
  end
  f = B.Fen({ cle = "groupes", titre = "Groupes", scene = "plein", maj = B.Garde("groupes", maj), evs = { "LFG_LIST_SEARCH_RESULT_UPDATED", "LFG_LIST_ACTIVE_ENTRY_UPDATE", "LFG_LIST_AVAILABILITY_UPDATE", "UPDATE_BATTLEFIELD_STATUS", "GROUP_ROSTER_UPDATE", "LFG_LIST_ROLE_UPDATE" },
    ouvre = function() L.RequestAvailableActivities() local r = C_LFGListRoles.GetRoles() if r then roles = { tank = r.tank, healer = r.healer, dps = r.dps } end end })
  -- Choix des rôles.
  local br = f.Bloc(420, 190, "TOPLEFT", 1380, -84, { dx = 60, delai = .08, coin = 0 })
  f.roles = {}
  for k, x in ipairs(ROLES) do
    local b = CreateFrame("Button", nil, br) b:SetSize(120, 150) b:SetPoint("LEFT", (k - 1) * 134, 0)
    b.cone = B.Lumiere(b, "cone", 150, 170, x[4], 1, "BACKGROUND") b.cone:SetPoint("BOTTOM", 0, 26)
    b.sol = B.Lumiere(b, "socle", 120, 30, x[4], 1, "BACKGROUND") b.sol:SetPoint("BOTTOM", 0, 20)
    b.i = B.Image(b, x[3], 46) b.i:SetPoint("CENTER", 0, 4)
    b.t = B.Texte(b, 18, "CENTER") b.t:SetPoint("BOTTOM") b.t:SetText(x[2])
    b.m_r = 0
    function b.Teinte(_, v) b.cone:SetAlpha(.06 + .5 * v) b.sol:SetAlpha(.12 + .8 * v) local g = .72 b.i:SetVertexColor(g + (x[4][1] - g) * v, g + (x[4][2] - g) * v, g + (x[4][3] - g) * v) b.i:SetSize(42 + 8 * v, 42 + 8 * v) b.t:SetTextColor(.74 + .26 * v, .8 + .2 * v, .84 + .16 * v) end
    b.Teinte(nil, 0)
    b:SetScript("OnClick", function() local c = ({ "tank", "healer", "dps" })[k] roles[c] = not roles[c] if not (roles.tank or roles.healer or roles.dps) then roles[c] = true end envoieRoles() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) maj() end)
    f.roles[k] = b
  end
  local bc = f.Bloc(370, 560, "TOPLEFT", 118, -262, { dx = -80, delai = .05 })
  f.cats = B.Sommaire(bc, 370, 560, 62, 32, function(_, d) cat = d.id prises = {} message = "" maj(nil, true) end) f.cats:SetPoint("TOPLEFT")
  local ba = f.Bloc(486, 620, "TOPLEFT", 480, -262, { duree = .3 })
  f.acts = B.Liste(ba, 486, 594, 44, function(r)
    r.fond = B.Lamelle(r, .04, .055, .075, .7) B.Survol(r, nil, .28)
    r.v = CreateFrame("Frame", nil, r) r.v:SetSize(14, 44) r.v:SetPoint("LEFT") B.Lamelle(r.v, G[1], G[2], G[3], 1)
    r.t = B.Texte(r, 19, "LEFT") r.t:SetPoint("LEFT", 26, 0) r.t:SetSize(r.large - 110, 22) r.t:SetWordWrap(false)
    r.n = B.Texte(r, 17, "RIGHT") r.n:SetPoint("RIGHT", -18, 0) r.n:SetTextColor(.82, .88, .91)
    r:SetScript("OnClick", function() local d = r.donnee if d then prises[d.id] = not prises[d.id] or nil PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) maj() end end)
  end, function(r, d)
    r.t:SetText(d.nom) r.n:SetText(d.bas > 0 and d.bas .. (d.haut > d.bas and " à " .. d.haut or "") or "")
    r.opacite = d.bon and 1 or .74
    r.v:SetAlpha(prises[d.id] and 1 or 0) if prises[d.id] then r.fond:SetVertexColor(G[1], G[2], G[3], .32) else r.fond:SetVertexColor(.04, .055, .075, .7) end
  end, 1, 6, "droit")
  f.acts:SetPoint("TOPLEFT")
  -- Liste des groupes : une pastille par place, de la couleur du rôle.
  local bl = f.Bloc(850, 620, "TOPLEFT", 960, -290, { duree = .3 })
  f.liste = B.Liste(bl, 850, 600, 88, function(r)
    r.titre_ = B.Texte(r, 26, "LEFT", "Light") r.titre_:SetPoint("BOTTOMLEFT", 26, 12) r.titre_:SetTextColor(.86, .91, .94)
    r.fond = B.Lamelle(r, .04, .055, .075, .7) B.Survol(r, nil, .28)
    r.t = B.Texte(r, 23, "LEFT", "Light") r.t:SetPoint("TOPLEFT", 40, -12) r.t:SetSize(r.large - 444, 28) r.t:SetWordWrap(false)
    r.c = B.Texte(r, 18, "LEFT") r.c:SetPoint("TOPLEFT", 34, -44) r.c:SetSize(122, 21) r.c:SetWordWrap(false)
    r.s = B.Texte(r, 16, "LEFT") r.s:SetPoint("TOPLEFT", 160, -45) r.s:SetSize(222, 40) r.s:SetWordWrap(true) r.s:SetMaxLines(2) r.s:SetJustifyV("TOP") r.s:SetTextColor(.82, .88, .91)
    r:HookScript("OnEnter", function() local d = r.donnee if d and not d.marche then GameTooltip:SetOwner(r, "ANCHOR_CURSOR") GameTooltip:SetText(d.buts, 1, 1, 1, 1, true) if d.texte_ and d.texte_ ~= "" then GameTooltip:AddLine(d.texte_, .8, .85, .88, true) end GameTooltip:Show() end end)
    r:HookScript("OnLeave", function() GameTooltip:Hide() end)
    r.p = {}
    for k = 1, 5 do local x = CreateFrame("Frame", nil, r) x:SetSize(36, 34) x:SetPoint("RIGHT", -388 + k * 32, 11) x.x = B.Lamelle(x, 1, 1, 1, 1) x.i = B.Image(x, "shield", 19) x.i:SetPoint("CENTER") r.p[k] = x end
    r.q = B.Texte(r, 16, "RIGHT") r.q:SetPoint("BOTTOMRIGHT", -230, 14) r.q:SetSize(252, 19) r.q:SetWordWrap(false)
    r.b = B.Bouton(r, 172, 40, "", function() local d = r.donnee if not d or not d.chef then return end if r.vise_ and r.vise_ ~= d.chef then r.vise_ = d.chef return end if d.membres == 1 and not IsInGroup() then C_PartyInfo.InviteUnit(d.chef) else f.temoin:Hide() ChatFrameUtil.SendTell(d.chef) end end, true) r.b:SetPoint("RIGHT", -20, 0)
    -- La liste a bougé sous la souris : le premier clic ne vise plus le même joueur, il est ignoré.
    r.b:HookScript("OnEnter", function() r.vise_ = r.donnee and r.donnee.chef end) r.b:HookScript("OnLeave", function() r.vise_ = nil end)
    r.nb = B.Texte(r, 26, "RIGHT", "Light") r.nb:SetPoint("RIGHT", -226, 0)
  end, function(r, d)
    r.titre_:SetText(d.marche or "") r.fond:SetShown(not d.marche) r:EnableMouse(not d.marche) r.b:SetShown(not d.marche)
    if d.marche then r.opacite = 1 for _, x in ipairs({ r.t, r.c, r.s, r.q, r.nb }) do x:SetText("") end for i = 1, 5 do r.p[i]:Hide() end return end
    r.opacite = d.voulu and 1 or .9
    r.t:SetText(d.but) r.c:SetText(d.chef or "") r.c:SetTextColor(B.Classe(d.code)) local mot = d.texte_ or "" r.s:SetText(mot) r.c:SetWidth(mot == "" and 348 or 122) -- sans commentaire, toute la place est au nom
    local grand = d.membres > 5 r.nb:SetText(grand and d.membres or "")
    local k = 0
    for _, x in ipairs(ROLES) do for _ = 1, d[x[1]] do k = k + 1 if r.p[k] then r.p[k].x:SetVertexColor(x[4][1], x[4][2], x[4][3], 1) r.p[k].i:SetTexture(B.IMG .. x[3]) r.p[k].i:SetVertexColor(.03, .04, .06, 1) end end end
    for i = 1, 5 do r.p[i]:SetShown(not grand) if i > k then r.p[i].x:SetVertexColor(.72, .82, .88, .34) r.p[i].i:SetVertexColor(1, 1, 1, 0) end end
    -- Rôles manquants, en doré si le rôle du joueur est recherché.
    local t, h, g = d.TANK == 0, d.HEALER == 0, 3 - d.DAMAGER
    local recherche = t and roles.tank or h and roles.healer or g > 0 and roles.dps
    local m = {} if t then m[1] = "1 tank" end if h then m[#m + 1] = "1 soin" end if g > 0 then m[#m + 1] = g .. " DPS" end
    r.q:SetText(grand and "" or #m == 0 and "Complet" or d.membres == 1 and "Joueur disponible" or "Cherche " .. table.concat(m, ", "))
    if recherche then r.q:SetTextColor(B.OR[1], B.OR[2], B.OR[3]) else r.q:SetTextColor(.78, .84, .88) end
    r.b.t:SetText(d.membres == 1 and not IsInGroup() and "Inviter ce joueur" or "Contacter")
  end, 1, 10, "droit")
  f.liste:SetPoint("TOPLEFT")
  f.nuit = B.Nuit(bl, 1040, 820, -90, 90, .88)
  f.res = B.Texte(bl, 19, "LEFT") f.res:SetPoint("TOPLEFT", 26, 30) f.res:SetSize(700, 24) f.res:SetWordWrap(false)
  f.vide = B.Texte(bl, 34, "CENTER", "Light") f.vide:SetPoint("CENTER", bl, "TOPLEFT", 318, -190) f.vide:SetWidth(480) f.vide:SetSpacing(8) f.vide:SetTextColor(.82, .88, .91)
  local bb = f.Bloc(1000, 48, "TOPLEFT", 484, -912, { dy = -24, delai = .2 })
  f.lancer = B.Bouton(bb, 220, 46, "Chercher", function()
    cherche, message, cherchee = true, "", cat
    local l = choix()
    L.Search(cat, 0, 0, nil, false, nil, #l > 0 and l or nil)
    B.Tween(f, "m_b", 0, 1, .9, function(_, v) f.balaie:SetPoint("CENTER", bl, "LEFT", 850 * v, 0) f.balaie:SetAlpha(math.sin(v * math.pi) * .5) end, 0, B.Douce)
    maj()
  end, true) f.lancer:SetPoint("LEFT")
  f.proposer = B.Bouton(bb, 240, 46, "Proposer mon groupe", function()
    if L.HasActiveEntryInfo() then L.RemoveListing() return end
    if IsInGroup() and not UnitIsGroupLeader("player") then message = "Seul le chef du groupe peut proposer le groupe." maj() return end
    envoieRoles()
    L.CreateListing({ activityIDs = choix(), newPlayerFriendly = false, generalPlaystyle = Enum.LFGEntryGeneralPlaystyle.None, voiceMode = Enum.LFGVoiceMode and Enum.LFGVoiceMode.None or 0 })
  end) f.proposer:SetPoint("LEFT", 232, 0)
  -- Entrées de l'heure, verrous et passages.
  if B.PageDonjons then
    local bj = f.Bloc(220, 48, "TOPLEFT", 118, -912, { dy = -24, delai = .2 })
    B.Bouton(bj, 220, 46, "Mes donjons", function() f.temoin:Hide() B.PageDonjons() end):SetPoint("LEFT")
  end
  f.etat = B.Texte(bb, 18, "LEFT") f.etat:SetPoint("LEFT", 496, 0)
  -- Indicateur de recherche en cours.
  f.balaie = B.Lumiere(bl, "rayon", 420, 800, G, 1, "OVERLAY", 5) f.balaie:SetAlpha(0)
  B.Origine(f, LFDMicroButton)
  local e = CreateFrame("Frame")
  e:RegisterEvent("LFG_LIST_SEARCH_RESULTS_RECEIVED") e:RegisterEvent("LFG_LIST_SEARCH_FAILED")
  e:SetScript("OnEvent", B.Garde("groupes", function(_, n)
    cherche = false
    if cherchee == cat then message = n == "LFG_LIST_SEARCH_FAILED" and "La recherche a échoué. Réessayez dans quelques secondes." or "Aucun groupe pour l'instant.\nVous pouvez proposer le vôtre." end
    if f.temoin:IsShown() then maj(nil, "res") end
  end))
end)
