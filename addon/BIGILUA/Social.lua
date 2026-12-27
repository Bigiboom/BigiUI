local _, B = ...
-- Social : amis, guilde, recherche de joueurs, raid et ignorés dans un seul écran. Un point coloré par joueur connecté en haut de l'écran.
local function muet() return C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() or false end
local function classe(id) local c = id and C_CreatureInfo.GetClassInfo(id) return c and c.classFile end
-- Les amis n'ont qu'un nom de classe traduit : on retrouve son code.
local codes
local function code(nom)
  if not codes then codes = {} for _, t in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do for k, v in pairs(t) do codes[v] = k end end end
  return nom and codes[nom]
end
local function propre(nom) return type(nom) == "string" and Ambiguate(nom, "none") or nom end

B.ModuleFenetre("social", function()
  local G = B.GLACE
  local f, choisi, filtre, sur, dires, qui, attente = nil, nil, "", nil, {}, "", false
  local function amis()
    local l, en = {}, 0
    for i = 1, (BNGetNumFriends()) do
      local a = C_BattleNet.GetFriendAccountInfo(i)
      if a then
        local j = a.gameAccountInfo or {}
        local ici = j.isOnline and j.clientProgram == BNET_CLIENT_WOW and j.wowProjectID == WOW_PROJECT_ID
        -- Le nom Battle.net est protégé par le jeu : on l'affiche, on ne le lit pas.
        l[#l + 1] = { cle = "b" .. (a.bnetAccountID or i), nom = ici and j.characterName or a.battleTag or "Ami Battle.net", vrai = a.accountName, sous = ici and (j.areaName or "") or j.isOnline and (j.richPresence or "Dans un autre jeu") or "Hors ligne", niv = ici and j.characterLevel, code = ici and j.classFilename, en = j.isOnline or false, ici = ici, absent = a.isAFK or a.isDND, note = a.note, jeu = j.gameAccountID, compte = a.bnetAccountID, bnet = true, perso = ici and j.characterName }
      end
    end
    for i = 1, C_FriendList.GetNumFriends() or 0 do
      local a = C_FriendList.GetFriendInfoByIndex(i)
      if a and a.name then l[#l + 1] = { cle = "f" .. a.name, nom = a.name, sous = a.connected and (a.area or "") or "Hors ligne", niv = a.connected and a.level, code = code(a.className), en = a.connected, ici = a.connected, absent = a.afk or a.dnd, note = a.notes, perso = a.name, ami = true } end
    end
    return l
  end
  local function guilde()
    local l, id = {}, C_Club.GetGuildClubId()
    if not id or muet() then return l end
    local P = Enum.ClubMemberPresence
    for _, m in ipairs(C_Club.GetClubMembers(id) or {}) do
      local a = C_Club.GetMemberInfo(id, m)
      if a and B.Connu(a.name) then
        local en = a.presence == P.Online or a.presence == P.Away or a.presence == P.Busy or a.presence == P.OnlineMobile
        l[#l + 1] = { cle = "g" .. m, nom = propre(a.name), sous = en and (a.presence == P.OnlineMobile and "Sur l'application" or a.zone or "") or "Hors ligne", niv = a.level, code = classe(a.classID), en = en, ici = en and a.presence ~= P.OnlineMobile, absent = a.presence == P.Away or a.presence == P.Busy, note = a.memberNote, rang = a.guildRank, ordre = a.guildRankOrder, guid = a.guid, perso = a.name, moi = a.isSelf, membre = true, prof = a.profession1Name and a.profession1Name .. " " .. (a.profession1Rank or "") .. (a.profession2Name and ", " .. a.profession2Name .. " " .. (a.profession2Rank or "") or "") }
      end
    end
    return l
  end
  local function trouves()
    local l = {}
    for i = 1, (C_FriendList.GetNumWhoResults()) do
      local a = C_FriendList.GetWhoInfo(i)
      if a and B.Connu(a.fullName) then l[#l + 1] = { cle = "q" .. a.fullName, nom = propre(a.fullName), sous = (a.area or "") .. ((a.fullGuildName or "") ~= "" and "   <" .. a.fullGuildName .. ">" or ""), niv = a.level, code = a.filename, en = true, ici = true, perso = a.fullName } end
    end
    return l
  end
  local function raid()
    local l = {}
    for i = 1, GetNumGroupMembers() do
      if IsInRaid() then
        local nom, rang, groupe, niv, _, c, zone, en, mort = GetRaidRosterInfo(i)
        if nom and not B.Connu(nom) then nom = "Joueur " .. i zone = nil end
        if nom then l[#l + 1] = { cle = "r" .. (B.Connu(nom) and nom or i), nom = nom, sous = "Groupe " .. groupe .. "   " .. (mort and "Mort" or zone or ""), niv = niv, code = c, en = en, ici = en, perso = B.Connu((GetRaidRosterInfo(i))) and nom or nil, i = i, groupe = groupe, rang = rang == 2 and "Chef" or rang == 1 and "Assistant" or nil, raid = true } end
      end
    end
    return l
  end
  local function ignores()
    local l = {}
    for i = 1, C_FriendList.GetNumIgnores() or 0 do local n = C_FriendList.GetIgnoreName(i) if n then l[#l + 1] = { cle = "i" .. n, nom = n, sous = "Ignoré", en = false, ignore = true, perso = n } end end
    return l
  end
  local function messages() return B.Messages and B.Messages.Liste() or {} end
  local tri, sens_, enligne = nil, 1, false
  local TRIS = { nom = 1, niv = -1, sous = 1, rang = 1, info = 1 }
  local SOURCES = { amis, guilde, trouves, raid, ignores, messages }
  -- Un point par joueur connecté, nom au survol.
  local etoiles = {}
  local function ciel(l, neuf)
    local n = 0
    for _, d in ipairs(l) do
      if d.en and n < 90 then
        n = n + 1
        local e = etoiles[n]
        if not e then
          e = CreateFrame("Button", nil, f.ciel) e:SetSize(26, 26)
          e.g = B.Lumiere(e, "lueur", 70, 70, G, .5, "BACKGROUND") e.g:SetPoint("CENTER")
          e.p = B.Lumiere(e, "point", 22, 22, G, 1, "ARTWORK") e.p:SetPoint("CENTER")
          e:SetScript("OnEnter", function() B.Ressort(e, "m_z", 1, function(_, v) e.p:SetSize(22 + 20 * v, 22 + 20 * v) end) f.nomme:ClearAllPoints() f.nomme:SetPoint("BOTTOM", e, "TOP", 0, 4) f.nomme:SetText(e.d.nom) f.nomme:SetTextColor(B.Classe(e.d.code)) end)
          e:SetScript("OnLeave", function() B.Ressort(e, "m_z", 0, function(_, v) e.p:SetSize(22 + 20 * v, 22 + 20 * v) end) f.nomme:SetText("") end)
          e:SetScript("OnClick", function() f.Choisit(e.d) end)
          -- Position calculée depuis le rang, stable d'une mise à jour à l'autre.
          e.x_, e.y_ = 30 + (n * .7548777 % 1) * 1060, 18 + (n * .5698403 % 1) * 96
          etoiles[n] = e
        end
        e.d = d
        local r, g, b = B.Classe(d.code)
        e.p:SetVertexColor(r, g, b) e.g:SetVertexColor(r, g, b) e.g:SetAlpha((d.absent and .1 or .3) * (#l > 60 and .5 or 1)) e.p:SetAlpha((d.absent and .4 or .9) * (#l > 60 and .6 or 1))
        e:SetPoint("BOTTOMLEFT", e.x_, e.y_) e:Show()
        if neuf then local k = n e:SetAlpha(0) B.Tween(e, "m_e", 0, 1, .6, function(_, v) e:SetAlpha(v) e:SetPoint("BOTTOMLEFT", e.x_ , e.y_ - 40 * (1 - v)) end, .1 + k * .02) else e:SetAlpha(1) end
      end
    end
    for k = n + 1, #etoiles do etoiles[k]:Hide() end
  end
  local panneau
  function panneau()
    local d, vue = choisi, f.segments.choisi
    f.Montre(f.fiche, d ~= nil) f.Montre(f.salon, d == nil and vue == 2 and IsInGuild())
    f.fiche:SetShown(d ~= nil) f.salon:SetShown(d == nil and vue == 2 and IsInGuild())
    if not d then return end
    f.fnom:SetText(d.nom) f.fnom:SetTextColor(B.Classe(d.code))
    f.fvrai:SetText(d.vrai or d.rang or "")
    f.flieu:SetText((d.niv and "Niveau " .. d.niv .. "   " or "") .. (d.sous or ""))
    f.fnote:SetText((d.prof and d.prof .. "\n\n" or "") .. ((d.note or "") ~= "" and "« " .. d.note .. " »" or ""))
    local lib, act, rangs_ = {}, {}, {}
    local function a(t, g) lib[#lib + 1] = t act[#act + 1] = g end
    -- Nom caché par le jeu : aucune action qui en dépend.
    if not d.perso and not d.bnet and not d.membre then
    elseif not d.moi and not d.ignore then
      if d.en then a("Chuchoter", function() f.temoin:Hide() if d.bnet then ChatFrameUtil.SendBNetTell(d.vrai) else ChatFrameUtil.SendTell(d.perso) end end) end
      if d.ici then a("Inviter dans le groupe", function() if d.bnet and d.jeu then C_BattleNet.InviteFriend(d.jeu) else C_PartyInfo.InviteUnit(d.perso) end end) end
      if not d.ami and not d.bnet then a("Ajouter en ami", function() B.AjouteAmi(d.perso) end) end
      if not d.membre and d.ici and IsInGuild() and CanGuildInvite() then a("Inviter dans la guilde", function() C_GuildInfo.Invite(d.perso) end) end
      if d.ami then a(sur == d.cle and "Confirmer le retrait" or "Retirer de mes amis", function() if sur ~= d.cle then sur = d.cle B.Arme() panneau() return end if B.Double() then return end sur, choisi = nil, nil C_FriendList.RemoveFriend(d.perso) end) end
      if not d.bnet and not d.membre then a("Ignorer", function() C_FriendList.AddIgnore(d.perso) end) end
    elseif d.ignore then a("Ne plus ignorer", function() choisi = nil C_FriendList.DelIgnore(d.perso) f.Rafraichit() end) end
    if d.membre and not d.moi and d.guid and d.ordre then
      for _, x in ipairs({ { "Promouvoir", -1 }, { "Rétrograder", 1 } }) do
        local o = d.ordre + x[2]
        if o >= 1 and C_GuildInfo.IsGuildRankAssignmentAllowed(d.guid, o) then
          local cle = d.cle .. x[1]
          a(sur == cle and "Confirmer" or x[1], function()
            if sur ~= cle then sur = cle B.Arme() panneau() C_Timer.After(4, function() if sur == cle then sur = nil panneau() end end) return end
            if B.Double() then return end
            sur = nil C_GuildInfo.SetGuildRankOrder(d.guid, o) C_GuildInfo.GuildRoster() panneau()
          end) rangs_[#lib] = true
        end
      end
    end
    local y = 256
    for k, b in ipairs(f.actions) do
      -- Gestion des rangs, séparée des actions courantes.
      if rangs_[k] and not rangs_[k - 1] then y = y + 40 end
      b:SetPoint("TOPLEFT", 0, -y) y = y + 52
      b:SetShown(lib[k] ~= nil) b.agit = act[k] if lib[k] then b.t:SetText(lib[k]) end end
  end
  local function maj(_, neuf)
    local vue = f.segments.choisi
    local l = SOURCES[vue]()
    local en, la = 0
    for _, d in ipairs(l) do local m, o = d.prof and d.prof:gsub("\n", ", "), (d.note or "") d.info = m and (o ~= "" and m .. "   " .. o or m) or o if d.en then en = en + 1 end if choisi and choisi.cle == d.cle then choisi, la = d, true end end
    -- Parti du raid ou de la liste : sa fiche se ferme. Une liste vide peut n'être pas encore arrivée.
    if choisi and not la and (vue == 4 or #l > 0) then choisi = nil end
    local g = vue == 2 and GetGuildInfo("player")
    f.titre:SetText(vue == 2 and (g or "Guilde") or ({ "Amis", "", "Recherche", "Raid", "Ignorés", "Messages" })[vue])
    f.detail:SetText(vue == 6 and #l .. (#l > 1 and " conversations" or " conversation") or vue == 5 and #l or vue == 3 and (#l > 0 and #l .. " trouvés" or "") or #l > 0 and en .. " en ligne sur " .. #l or "")
    local t = {}
    for _, d in ipairs(l) do if filtre == "" or vue == 3 or B.Pli(d.nom .. " " .. (d.cherche or d.sous or "")):find(B.Pli(filtre), 1, true) then t[#t + 1] = d end end
    if enligne and vue <= 2 then local v = {} for _, d in ipairs(t) do if d.en then v[#v + 1] = d end end t = v end
    if vue ~= 3 and vue ~= 6 then table.sort(t, function(a, b) if a.en ~= b.en then return a.en or false end if (a.groupe or 0) ~= (b.groupe or 0) then return a.groupe < b.groupe end if tri then
      local p, q = a[tri], b[tri]
      if tri == "rang" then p, q = a.ordre or p, b.ordre or q end
      if p ~= q then if p == nil or p == "" then return false elseif q == nil or q == "" then return true elseif type(p) ~= type(q) then return type(p) == "number" end if sens_ > 0 then return p < q end return p > q end
    end if (a.niv or 0) ~= (b.niv or 0) then return (a.niv or 0) > (b.niv or 0) end return a.nom < b.nom end) end
    ciel(vue == 6 and {} or l, neuf)
    -- Le bouton dit ce qu'il va faire du nom écrit.
    f.lancer.t:SetText(({ "Ajouter", "Inviter", "Chercher", "Inviter", "Ignorer", "Écrire" })[vue]) f.lancer.eteint = vue ~= 3 and filtre == "" f.lancer.Peint()
    f.entete.Peint(vue) f.seuls:SetShown(vue <= 2) f.seuls.Peint()
    f.liste.Donne(t, neuf)
    if #t == 0 then f.entete:Hide() end
    f.vide:SetText(#t > 0 and "" or vue == 1 and "Personne pour l'instant. Ajoutez un ami avec le champ en haut." or vue == 2 and (muet() and "Le jeu cache la guilde ici pour le moment." or not IsInGuild() and "Ce personnage n'a pas de guilde." or "La liste arrive…") or vue == 3 and (attente and "Recherche en cours…" or "Saisissez un nom, une zone ou une classe, puis Entrée.") or vue == 4 and "Vous n'êtes pas dans un raid." or vue == 6 and (B.Messages and "Aucune conversation. Saisissez un nom en haut, puis Entrée." or "La messagerie BIGILUA est en retrait : WIM est actif, ou elle est coupée dans les réglages.") or "Aucun joueur ignoré.")
    if vue == 2 then
      local id = C_Club.GetGuildClubId()
      local c = id and C_Club.GetClubInfo(id)
      f.mot:SetText(f.jour or c and c.broadcast or "")
      f.dires:SetText(table.concat(dires, "\n"))
    end
    panneau()
  end
  f = B.Fen({ cle = "social", titre = "Social", scene = "plein", maj = B.Garde("social", maj), evs = { "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_LIST_SIZE_CHANGED", "IGNORELIST_UPDATE", "GROUP_ROSTER_UPDATE", "CLUB_MEMBER_PRESENCE_UPDATED", "CLUB_MEMBER_UPDATED", "GUILD_RANKS_UPDATE", "PLAYER_GUILD_UPDATE" },
    ouvre = function()
      choisi, sur = nil, nil
      C_FriendList.ShowFriends()
      if IsInGuild() then C_GuildInfo.GuildRoster() local id = C_Club.GetGuildClubId() if id then C_Club.FocusMembers(id) end end
    end,
    ferme = function() local id = C_Club.GetGuildClubId() if id then C_Club.UnfocusMembers(id) end end })
  function f.Choisit(d) if d.conv then B.Messages.Ouvre(d.conv, true) f.Rafraichit() return end if choisi and choisi.cle == d.cle then choisi = nil else choisi = d end sur = nil f.liste.Donne(f.liste.donnees) panneau() if choisi then B.Tween(f.fiche, "m_i", 0, 1, .4, function(_, v) f.fnom:SetPoint("TOPLEFT", 40 * (1 - v), -8) f.soleil:SetAlpha(.3 * v) end) local r, g, b = B.Classe(choisi.code) f.soleil:SetVertexColor(r, g, b) end end
  f.ciel = f.Bloc(1120, 130, "TOPLEFT", 640, -76, { duree = .4 })
  f.nomme = B.Texte(f, 18, "CENTER")
  local bs = f.Bloc(1100, 40, "TOPLEFT", 122, -186, { dx = -50, delai = .06 })
  f.segments = B.Segments(bs, { "Amis", "Guilde", "Chercher un joueur", "Raid", "Ignorés", "Messages" }, function() choisi, filtre = nil, "" f.chercher:SetText("") maj(nil, true) end, 19) f.segments:SetPoint("LEFT") f.segments.Va(1, true)
  -- Un seul champ : il filtre, ajoute un ami, ou lance la recherche du jeu.
  local bc = f.Bloc(560, 40, "TOPLEFT", 860, -190, { dx = 40, delai = .1 })
  f.chercher = B.Recherche(bc, 330, function(t) filtre = t if f.segments.choisi ~= 3 then f.liste.Donne({}) maj() end end, "Filtrer, ou écrire un nom") f.chercher:SetPoint("LEFT")
  -- Recherche finie, ou restée sans réponse (le serveur ignore celles trop rapprochées) : la fenêtre du jeu reprend son abonnement.
  local demande = 0
  function f.FinitQui() attente = false C_FriendList.SetWhoToUi(false) if LFGWhoListFrame then C_Timer.After(0, function() LFGWhoListFrame:RegisterEvent("WHO_LIST_UPDATE") end) end end
  local function lance()
    local t = strtrim(f.chercher:GetText() or "")
    local v = f.segments.choisi
    if v == 3 then
      -- Sans cela, le jeu ouvrirait sa propre fenêtre de résultats.
      if LFGWhoListFrame then LFGWhoListFrame:UnregisterEvent("WHO_LIST_UPDATE") end
      attente = true C_FriendList.SetWhoToUi(true) C_FriendList.SendWho(t, Enum.SocialWhoOrigin.Social) maj()
      demande = demande + 1 local la = demande
      C_Timer.After(6, function() if attente and la == demande then f.FinitQui() maj() end end)
    elseif v == 6 and t ~= "" then if B.Messages then B.Messages.Ecris(t) end f.chercher:SetText("")
    elseif t ~= "" then
      if v == 1 then B.AjouteAmi(t) elseif v == 5 then C_FriendList.AddIgnore(t) elseif v == 2 then C_GuildInfo.Invite(t) elseif v == 4 then C_PartyInfo.InviteUnit(t) end
      f.chercher:SetText("")
    end
    f.chercher:ClearFocus()
  end
  -- Entrée ouvre la fiche du joueur trouvé. Un nom absent de la liste s'ajoute en ami ou en ignoré par le même geste.
  -- Une invitation ne se reprend pas : guilde et raid passent toujours par le bouton.
  f.chercher:SetScript("OnEnterPressed", function()
    local v, t = f.segments.choisi, B.Pli(strtrim(f.chercher:GetText() or ""))
    if v ~= 3 and v ~= 6 and t ~= "" then
      local d
      for _, x in ipairs(f.liste.donnees or {}) do if x.cle then if B.Connu(x.nom) and B.Pli(x.nom) == t then d = x break end d = d or x end end
      if d then f.chercher:ClearFocus() if not (choisi and choisi.cle == d.cle) then f.Choisit(d) end return end
    end
    if v == 2 or v == 4 then f.chercher:ClearFocus() return end
    lance()
  end)
  f.lancer = B.Bouton(bc, 120, 36, "Valider", lance) f.lancer:SetPoint("LEFT", 346, 0)
  -- Fond assombri derrière les commandes et le tableau.
  B.Nuit(f, 1500, 940, 0, -130, .9)
  local bl = f.Bloc(1150, 690, "TOPLEFT", 118, -254, { duree = .3 })
  -- Un tableau : une ligne par joueur, des colonnes qui se lisent d'un trait et se trient d'un clic.
  local COLONNES = { { "nom", "Nom", 34, 250 }, { "niv", "Niveau", 296, 76 }, { "sous", "Lieu", 384, 230 }, { "rang", "Rang", 626, 126 }, { "info", "Métier et note", 764, 366 } }
  f.entete = CreateFrame("Frame", nil, bl) f.entete:SetSize(1150, 30) f.entete:SetPoint("TOPLEFT")
  for _, c in ipairs(COLONNES) do
    local b = CreateFrame("Button", nil, f.entete) b:SetSize(c[4], 28) b:SetPoint("LEFT", c[3], 0) c.b = b
    b.t = B.Texte(b, 16, "LEFT") b.t:SetPoint("LEFT") b.t:SetText(c[2])
    b.f = B.Image(b, "fleche", 14) b.f:SetPoint("LEFT", b.t, "RIGHT", 7, 0)
    b:SetScript("OnEnter", function() b.t:SetTextColor(1, 1, 1) end) b:SetScript("OnLeave", function() f.entete.Peint() end)
    b:SetScript("OnClick", function() if tri == c[1] then sens_ = -sens_ if sens_ == TRIS[tri] then tri = nil end else tri, sens_ = c[1], TRIS[c[1]] end f.liste.Donne({}) maj(nil, true) end)
  end
  -- Un seul geste pour ne voir que les joueurs connectés.
  f.seuls = CreateFrame("Button", nil, bs) f.seuls:SetSize(150, 34) f.seuls:SetPoint("LEFT", f.segments, "RIGHT", 22, 0) f.seuls:Hide()
  f.seuls.p = CreateFrame("Frame", nil, f.seuls) f.seuls.p:SetSize(38, 16) f.seuls.p:SetPoint("LEFT") f.seuls.p.x = B.Lamelle(f.seuls.p, 1, 1, 1, 1)
  -- Un interrupteur : à droite et vert, le tri est actif.
  f.seuls.k = CreateFrame("Frame", nil, f.seuls.p) f.seuls.k:SetSize(18, 16) f.seuls.k.x = B.Lamelle(f.seuls.k, 1, 1, 1, 1)
  f.seuls.t = B.Texte(f.seuls, 17, "LEFT") f.seuls.t:SetPoint("LEFT", 48, 0) f.seuls.t:SetText("En ligne")
  -- Le champ commence après l'interrupteur : la largeur des onglets dépend du rendu de la police.
  local debut = 122 + f.segments:GetWidth() + 22 + 48 + f.seuls.t:GetStringWidth() + 28 - 860
  f.seuls:SetWidth(52 + f.seuls.t:GetStringWidth())
  if debut > 0 then f.chercher:SetPoint("LEFT", debut, 0) f.chercher:SetWidth(330 - debut) end
  function f.seuls.Peint() f.seuls.k:ClearAllPoints() f.seuls.k:SetPoint(enligne and "RIGHT" or "LEFT") if enligne then f.seuls.p.x:SetVertexColor(.56, .88, .64, 1) f.seuls.t:SetTextColor(1, 1, 1) else f.seuls.p.x:SetVertexColor(.5, .6, .66, .55) f.seuls.t:SetTextColor(.82, .88, .91) end end
  f.seuls:SetScript("OnClick", function() enligne = not enligne PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) maj(nil, true) end)
  function f.entete.Peint(vue)
    if vue then f.entete:SetShown(vue ~= 6 and vue ~= 5) end
    for _, c in ipairs(COLONNES) do local v = (tri or "niv") == c[1] c.b.t:SetTextColor(v and G[1] or .72, v and G[2] or .79, v and G[3] or .83) c.b.f:SetShown(v) c.b.f:SetRotation(tri and sens_ > 0 and 3.1416 or 0) c.b.f:SetVertexColor(G[1], G[2], G[3]) end
  end
  f.liste = B.Liste(bl, 1150, 654, 46, function(r)
    r.fond = B.Lamelle(r, .035, .048, .066, .86) B.Survol(r, nil, .22)
    r.v = CreateFrame("Frame", nil, r) r.v:SetSize(14, 46) r.v:SetPoint("LEFT") r.v.x = B.Lamelle(r.v, 1, 1, 1, 1)
    r.g = B.Lumiere(r, "fuite", 200, 46, G, .3, "BACKGROUND", 2) r.g:SetPoint("LEFT") B.Masque(r, false, r.g)
    local function col(k, taille, gras) local c = COLONNES[k] local t = B.Texte(r, taille, "LEFT", gras) t:SetPoint("LEFT", c[3], 0) t:SetSize(c[4], 24) t:SetWordWrap(false) t:SetTextColor(.84, .89, .92) return t end
    r.t, r.n, r.s, r.q, r.o = col(1, 20), col(2, 20, "SemiBold"), col(3, 18), col(4, 17), col(5, 17)
    -- Survol lié entre la ligne et le point du joueur.
    local function etoile(v) for _, e in ipairs(etoiles) do if e:IsShown() and e.d == r.donnee then B.Ressort(e, "m_z", v, function(_, x) e.p:SetSize(22 + 34 * x, 22 + 34 * x) e.g:SetSize(70 + 70 * x, 70 + 70 * x) end) end end end
    r:HookScript("OnEnter", function() etoile(1) local x = r.o:IsTruncated() if B.Connu(x) and x then GameTooltip:SetOwner(r, "ANCHOR_CURSOR") GameTooltip:SetText(r.o:GetText(), 1, 1, 1, 1, true) GameTooltip:Show() end end) r:HookScript("OnLeave", function() etoile(0) GameTooltip:Hide() end)
    r:SetScript("OnClick", function() if r.donnee then f.Choisit(r.donnee) end end)
  end, function(r, d)
    local a, b, c = B.Classe(d.code)
    r.v.x:SetVertexColor(a, b, c, 1) r.v.x:SetAlpha(d.en and 1 or .3) r.g:SetVertexColor(a, b, c) r.g:SetAlpha(d.en and .26 or 0)
    -- Colonne voisine vide : le texte prend sa place au lieu d'être coupé.
    local C = COLONNES r.t:SetWidth(d.niv and C[1][4] or C[3][3] - C[1][3] - 10) r.s:SetWidth((d.rang or "") ~= "" and C[3][4] or C[5][3] - C[3][3] - 10)
    r.t:SetText(d.nom .. (d.absent and "   |cffe9bd77absent|r" or (d.vu or 0) > 0 and "   |cffff7a6b" .. d.vu .. " non lu" .. (d.vu > 1 and "s" or "") .. "|r" or "")) r.t:SetTextColor(a, b, c) r.s:SetText(d.sous) r.n:SetText(d.niv or "") r.q:SetText(d.rang or "") r.o:SetText(d.info or "")
    r.opacite = d.en and 1 or .45
    if choisi and choisi.cle == d.cle then r.fond:SetVertexColor(.2, .27, .36, .96) else r.fond:SetVertexColor(.035, .048, .066, .86) end
  end, 1, 4, "droit")
  f.liste:SetPoint("TOPLEFT", 0, -36)
  f.vide = B.Texte(bl, 26, "LEFT", "Light") f.vide:SetPoint("TOPLEFT", 6, -20) f.vide:SetTextColor(.82, .88, .91)
  -- La fiche d'un joueur
  f.fiche = f.Bloc(430, 700, "TOPLEFT", 1380, -260, { dx = 60 })
  B.Nuit(f.fiche, 640, 860, -80, 80, .9)
  f.soleil = B.Lumiere(f.fiche, "lueur", 900, 700, G, .3, "BACKGROUND") f.soleil:SetPoint("CENTER", f.fiche, "TOPLEFT", 150, -30)
  f.fnom = B.Texte(f.fiche, 40, "LEFT", "Light") f.fnom:SetPoint("TOPLEFT", 0, -8) f.fnom:SetSize(430, 48) f.fnom:SetWordWrap(false)
  f.fvrai = B.Texte(f.fiche, 19, "LEFT") f.fvrai:SetPoint("TOPLEFT", 2, -64) f.fvrai:SetTextColor(B.OR[1], B.OR[2], B.OR[3])
  f.flieu = B.Texte(f.fiche, 19, "LEFT") f.flieu:SetPoint("TOPLEFT", 2, -94) f.flieu:SetWidth(420) f.flieu:SetTextColor(.82, .88, .91)
  f.fnote = B.Texte(f.fiche, 18, "LEFT") f.fnote:SetPoint("TOPLEFT", 2, -140) f.fnote:SetWidth(410) f.fnote:SetTextColor(.82, .88, .91)
  f.actions = {}
  for k = 1, 7 do local b b = B.Bouton(f.fiche, 290, 44, "", function() if b.agit then b.agit() end end, k == 1) b:SetPoint("TOPLEFT", 0, -256 - (k - 1) * 52) f.actions[k] = b end
  -- Le salon de guilde
  f.salon = f.Bloc(440, 700, "TOPLEFT", 1380, -260, { dx = 60, delai = .1 })
  B.Nuit(f.salon, 640, 860, -80, 80, .9)
  local tm = B.Texte(f.salon, 19, "LEFT") tm:SetPoint("TOPLEFT") tm:SetText("Message du jour") tm:SetTextColor(B.OR[1], B.OR[2], B.OR[3])
  f.mot = B.Texte(f.salon, 24, "LEFT", "Light") f.mot:SetPoint("TOPLEFT", 0, -32) f.mot:SetSize(440, 130) f.mot:SetSpacing(4) f.mot:SetJustifyV("TOP")
  local td = B.Texte(f.salon, 19, "LEFT") td:SetPoint("TOPLEFT", 0, -186) td:SetText("Discussion") td:SetTextColor(G[1], G[2], G[3])
  local cd = CreateFrame("Frame", nil, f.salon) cd:SetPoint("TOPLEFT", 0, -218) cd:SetSize(440, 400) cd:SetClipsChildren(true)
  f.dires = B.Texte(cd, 18, "LEFT") f.dires:SetPoint("BOTTOMLEFT") f.dires:SetWidth(436) f.dires:SetSpacing(5)
  local parle = B.Recherche(f.salon, 430, function() end, "Écrire à la guilde") parle:SetPoint("TOPLEFT", 0, -634) parle:SetMaxLetters(255)
  parle:SetScript("OnEnterPressed", function(s) local t = strtrim(s:GetText() or "") if t ~= "" then C_ChatInfo.SendChatMessage(t, "GUILD") s:SetText("") else s:ClearFocus() end end)
  parle:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
  B.Origine(f, GuildMicroButton)
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "CHAT_MSG_GUILD", "GUILD_MOTD", "GUILD_ROSTER_UPDATE", "WHO_LIST_UPDATE" }) do e:RegisterEvent(n) end
  e:SetScript("OnEvent", B.Garde("social", function(_, n, x, y, ...)
    if n == "GUILD_MOTD" then if B.Connu(x) then f.jour = x end
    elseif n == "GUILD_ROSTER_UPDATE" then if x and f.temoin:IsShown() then C_GuildInfo.GuildRoster() end
    elseif n == "WHO_LIST_UPDATE" then f.FinitQui()
    -- Un message secret (combat de boss) n'est pas gardé.
    elseif B.Connu(x) and B.Connu(y) then
      local guid = select(10, ...)
      local c = B.Connu(guid) and guid and select(2, GetPlayerInfoByGUID(guid))
      local r, g, b = B.Classe(c)
      dires[#dires + 1] = ("|cff%02x%02x%02x%s|r  %s"):format(r * 255, g * 255, b * 255, propre(y), x)
      if #dires > 40 then table.remove(dires, 1) end
    end
    f.Rafraichit()
  end))
end)
