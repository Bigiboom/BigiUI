local _, B = ...
-- Messages privés : une fenêtre par conversation, ou des onglets que l'on détache. Le message reçu ouvre sa fenêtre sans prendre le clavier.
-- Pendant un combat de boss, le jeu protège les messages : ils restent alors dans la discussion normale.
local JOURS, MAX, VUS = 730, 3000, 60
local L0, H0 = 460, 380
local function muet() return C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() or false end
local function libre() return not muet() and not InCombatLockdown() end
local function heure(t) return date("%H:%M", t) end
local function jour(t) local d = date("%d/%m", t) if d == date("%d/%m", time()) then return "Aujourd'hui" elseif d == date("%d/%m", time() - 86400) then return "Hier" end return d end
local function net(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")) end
-- Les adresses deviennent cliquables ; les liens du jeu le sont déjà.
local function liens(s) if s:find("|H", 1, true) then return s end return (s:gsub("(https?://%S+)", "|cff9fd8ff|HBIGILUAurl:%1|h%1|h|r"):gsub("^(www%.%S+)", "|cff9fd8ff|HBIGILUAurl:%1|h%1|h|r"):gsub("(%s)(www%.%S+)", "%1|cff9fd8ff|HBIGILUAurl:%2|h%2|h|r")) end

B.modules[#B.modules + 1] = { "messages", function()
  if not B.db.messagerie then return end
  -- Un autre messager déjà installé garde la main : deux fenêtres par message seraient pires que rien.
  local retrait = C_AddOns.IsAddOnLoaded("WIM")
  local base = type(B.db.messages) == "table" and B.db.messages or {} B.db.messages = base
  for k, c in pairs(base) do
    local l, limite = {}, time() - JOURS * 86400
    local lu = type(c) == "table" and type(c.nom) == "string" and type(c.l) == "table" and c.l or {} -- sauvegarde abîmée : cette conversation seule est perdue
    for i = math.max(1, #lu - MAX + 1), #lu do local m = lu[i] if type(m) == "table" and type(m.t) == "number" and type(m.s) == "string" and m.t >= limite then l[#l + 1] = m end end
    if #l == 0 then base[k] = nil else c.l = l end
  end
  -- « p » : personnage qui a eu l'échange. « k » : sa clé complète, construite comme celle de BigiTools, qui range les messages par personnage.
  local perso = B.NomComplet()
  local prenom, serveur = UnitFullName("player")
  local clePerso = (prenom or perso) .. "-" .. (serveur or GetRealmName() or "?")
  B.db.royaume = GetRealmName and GetRealmName() or ""
  local M = { fenetres = {} }
  local comptes, dernierRecu, dernierEcrit, poses = {}, nil, nil, {}
  local pastilles
  -- WoW Forever n'a pas de nom de serveur : il est vide, et un tiret seul rendrait le joueur introuvable.
  local function complet(nom)
    nom = nom:gsub("%-+$", "")
    if nom:find("-", 1, true) then return nom end
    local r = GetNormalizedRealmName()
    return r and r ~= "" and nom .. "-" .. r or nom
  end
  -- Jusqu'à la 0.9.1, des conversations ont été rangées sous « Nom- » : on les remet sous le vrai nom.
  local abimees = {}
  for k, c in pairs(base) do if not c.bnet and k:find("%-$") then abimees[#abimees + 1] = k end end
  for _, k in ipairs(abimees) do
    local c = base[k]
    base[k] = nil
    c.nom = complet(c.nom)
    local cle = c.nom:lower()
    local d = base[cle]
    if d then for _, x in ipairs(d.l) do c.l[#c.l + 1] = x end table.sort(c.l, function(a, b) return a.t < b.t end) c.vu = (c.vu or 0) + (d.vu or 0) end
    base[cle] = c
  end
  local function conv(cle, nom, bnet)
    local c = base[cle]
    if not c then c = { nom = nom, bnet = bnet, l = {} } base[cle] = c end
    c.vu = c.vu or 0
    return c
  end
  local function duJoueur(nom) nom = complet(nom) return nom:lower(), nom end
  -- Historique de WIM : repris une fois, puis seulement ce qui est plus récent. Ses archives sont des tables Lua en texte, lues sans accès au jeu.
  local function reprendWIM()
    local depuis, dernier, nb = B.db.wimRepris or 0, B.db.wimRepris or 0, 0
    local function prend(qui, l, p)
      if type(l) ~= "table" or type(qui) ~= "string" or qui == "" or qui == "?" then return end
      local tag = qui:find("#", 1, true)
      local cle, nom = "bn:" .. qui, qui:gsub("#.*", "")
      if not tag then cle, nom = duJoueur(qui) end
      local deja, c = {}, base[cle]
      if c then for _, x in ipairs(c.l) do deja[x.t .. x.s] = true end end
      local ajout = 0
      for _, x in ipairs(l) do
        if type(x) == "table" and x.type == 1 and type(x.msg) == "string" and type(x.time) == "number" and x.time > depuis and not deja[x.time .. x.msg] then
          c = c or conv(cle, nom, tag and true or nil)
          c.l[#c.l + 1] = { t = x.time, m = not x.inbound and 1 or nil, s = x.msg, p = p }
          ajout, dernier = ajout + 1, math.max(dernier, x.time)
        end
      end
      if ajout > 0 then
        nb = nb + ajout
        if type(l.info) == "table" and type(l.info.class) == "string" then c.code = c.code or l.info.class end
        table.sort(c.l, function(a, b) return a.t < b.t end)
      end
    end
    for _, persos in pairs(type(WIM3_History) == "table" and WIM3_History or {}) do for p, convs in pairs(persos) do for qui, l in pairs(convs) do prend(qui, l, p) end end end
    for _, persos in pairs(type(WIM3_HistoryArchive) == "table" and WIM3_HistoryArchive or {}) do
      for p, a in pairs(persos) do
        for qui, texte in pairs(type(a) == "table" and type(a.convos) == "table" and a.convos or {}) do
          local f = type(texte) == "string" and loadstring(texte)
          if f then setfenv(f, {}) local ok, l = pcall(f) if ok then prend(qui, l, p) end end
        end
      end
    end
    if nb > 0 then B.db.wimRepris = dernier B.Note("messages repris de WIM", nb) end
    if not retrait then WIM3_History, WIM3_HistoryArchive = nil, nil end
  end
  local function reprise() if type(WIM3_History) == "table" or type(WIM3_HistoryArchive) == "table" then B.Garde("reprise de WIM", reprendWIM)() end end
  reprise()
  -- La copie laissée par l'installateur peut arriver juste après nous : une seconde lecture la rattrape.
  C_Timer.After(3, reprise)
  if retrait then B.Note("messages", "WIM est actif, la messagerie BIGILUA reste en retrait") return end
  B.Messages = M
  local function duCompte(id)
    local a = C_BattleNet.GetAccountInfoByID(id)
    if not a then return end
    local tag = B.Connu(a.battleTag) and a.battleTag or "Ami Battle.net"
    -- BattleTag non fourni : une conversation par compte, pour ne jamais répondre à quelqu'un d'autre.
    local cle = "bn:" .. (B.Connu(a.battleTag) and tag or tag .. " " .. tostring(id))
    comptes[cle] = id
    return cle, tag:gsub("#.*", ""), a
  end
  local function titre(c) return c.bnet and c.nom or Ambiguate(c.nom, "none") end
  M.Titre, M.Net, M.Liens, M.Jour = titre, net, liens, jour
  function M.Fil(cle) return base[cle] end
  local function nonLus() local n = 0 for _, c in pairs(base) do n = n + (c.vu or 0) end return n end
  M.NonLus = nonLus

  -- Envoi : le jeu limite à 255 signes. Un long message part en plusieurs morceaux, coupés entre deux mots.
  local function morceaux(s)
    local l = {}
    while #s > 255 do
      local k = 255
      while k > 180 and s:sub(k, k) ~= " " do k = k - 1 end
      if k == 180 then k = 255 while k > 1 and s:byte(k + 1) and s:byte(k + 1) >= 128 and s:byte(k + 1) < 192 do k = k - 1 end end
      l[#l + 1] = strtrim(s:sub(1, k)) s = s:sub(k + 1)
    end
    l[#l + 1] = s
    return l
  end
  local function envoie(cle, s)
    local c = base[cle]
    for _, m in ipairs(s:find("|H", 1, true) and { s } or morceaux(s)) do
      if c.bnet then
        local id = comptes[cle]
        if not id then for i = 1, (BNGetNumFriends()) do local a = C_BattleNet.GetFriendAccountInfo(i) if a and "bn:" .. tostring(a.battleTag) == cle then id = a.bnetAccountID end end end
        if not id then return false end
        C_BattleNet.SendWhisper(id, m)
      else C_ChatInfo.SendChatMessage(m, "WHISPER", nil, c.nom) end
    end
    return true
  end

  -- Fenêtre ------------------------------------------------------------------
  local r = B.Racine("BIGILUAMessages", "tailleMessages", "messages")
  B.Poignee("messages", "Messages privés", r, "BOTTOMLEFT", 40, 330, L0, H0)
  local function detache(cle, depuis) end
  local function fenetreDe(cle) for _, w in ipairs(M.fenetres) do for i, k in ipairs(w.convs) do if k == cle then return w, i end end end end
  local function pastille(o, taille) -- compteur de non-lus
    local p = CreateFrame("Frame", nil, o) p:SetSize(taille, taille)
    p.r = B.Image(p, "rond", taille, "ARTWORK") p.r:SetPoint("CENTER") p.r:SetVertexColor(1, .42, .36)
    p.t = B.Texte(p, taille * .62, "CENTER", "SemiBold") p.t:SetPoint("CENTER", 0, 0) p.t:SetShadowColor(0, 0, 0, 0)
    function p.Met(n) p:SetShown(n > 0) p.t:SetText(n > 99 and 99 or n) end
    p.Met(0)
    return p
  end
  local function cree()
    local w = CreateFrame("Frame", nil, r)
    local n = #M.fenetres + 1
    w.convs, w.saisies = {}, {}
    w:SetFrameStrata("DIALOG") w:SetFrameLevel(20 + n * 30) w:SetToplevel(true) w:EnableMouse(true) w:SetClampedToScreen(true) w:Hide()
    local tm = B.db.messagesTaille or { L0, H0 }
    w:SetSize(tm[1], tm[2])
    local place = n == 1 and B.db.messagesPlace
    w:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", place and place[1] or 40 + (n - 1) * 60, place and place[2] or 330 + (n - 1) * 44)
    -- Échap ferme la fenêtre, même quand on n'écrit pas.
    local nom = "BIGILUAMessage" .. n
    _G[nom] = w UISpecialFrames[#UISpecialFrames + 1] = nom
    w.corps = CreateFrame("Frame", nil, w) w.corps:SetAllPoints()
    local om = w.corps:CreateTexture(nil, "BACKGROUND", nil, -8) om:SetTexture(B.IMG .. "nuit") om:SetPoint("TOPLEFT", -46, 36) om:SetPoint("BOTTOMRIGHT", 46, -56) om:SetVertexColor(0, 0, 0, .8)
    w.fond = B.Carte(w.corps, 14, .03, .045, .062, .95)
    -- Décor lié à la classe du correspondant.
    w.lieu = w.corps:CreateTexture(nil, "BACKGROUND", nil, 2) w.lieu:SetAllPoints()
    local m = w.corps:CreateMaskTexture() B.ImageMasque(m, B.ImagePiece("page"), "CLAMP", "CLAMP") m:SetAllPoints() B.Decoupe(w.lieu, m)
    w.lum = B.Lumiere(w.corps, "lueur", 460, 260, B.GLACE, .3, "BACKGROUND", 3) w.lum:SetPoint("CENTER", w.corps, "TOPLEFT", 120, -30)
    B.Bord(w.corps, 14, 1, 1, 1, .1)
    -- Signal d'arrivée sur le bord gauche.
    w.signal = w.corps:CreateTexture(nil, "OVERLAY", nil, 5) w.signal:SetPoint("TOPLEFT", 0, -14) w.signal:SetPoint("BOTTOMLEFT", 0, 14) w.signal:SetWidth(4) w.signal:SetAlpha(0)
    w.eclat_ = B.Lumiere(w.corps, "lueur", 260, 420, B.GLACE, 1, "BACKGROUND", 4) w.eclat_:SetPoint("CENTER", w.corps, "BOTTOMLEFT", 30, 150) w.eclat_:SetAlpha(0)
    w.fil = B.Lumiere(w.corps, "trait", L0, 14, B.GLACE, 1, "OVERLAY", 4) w.fil:SetAlpha(0)
    w.qui_ = B.Texte(w.corps, 30, "LEFT", "Light") w.qui_:SetPoint("TOPLEFT", 24, -14) w.qui_:SetHeight(36) w.qui_:SetWordWrap(false)
    w.infos = B.Texte(w.corps, 16, "LEFT") w.infos:SetPoint("TOPLEFT", 25, -50) w.infos:SetPoint("RIGHT", w.corps, "RIGHT", -24, 0) w.infos:SetWordWrap(false) w.infos:SetTextColor(.82, .88, .91)
    local x = CreateFrame("Button", nil, w.corps) x:SetSize(34, 34) x:SetPoint("TOPRIGHT", -12, -12) x.i = B.Image(x, "x", 18) x.i:SetPoint("CENTER") x.i:SetAlpha(.6)
    x:SetScript("OnEnter", function() x.i:SetAlpha(1) end) x:SetScript("OnLeave", function() x.i:SetAlpha(.6) end) x:SetScript("OnClick", function() w.Ferme() end)
    -- Le haut de la fenêtre la déplace.
    local t = CreateFrame("Button", nil, w.corps) t:SetPoint("TOPLEFT") t:SetPoint("TOPRIGHT", -50, 0) t:SetHeight(72) t:RegisterForDrag("LeftButton")
    local function suit(f) local x0, y0 = GetCursorPosition() local e = w:GetEffectiveScale() t:SetScript("OnUpdate", function() local a, b = GetCursorPosition() f((a - x0) / e, (b - y0) / e) end) end
    t:SetScript("OnDragStart", function()
      local x0, y0 = (w:GetLeft() or 0) - (r:GetLeft() or 0), (w:GetBottom() or 0) - (r:GetBottom() or 0)
      suit(function(a, b) w:ClearAllPoints() w:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", x0 + a, y0 + b) if n == 1 then B.db.messagesPlace = { x0 + a, y0 + b } end end)
    end)
    t:SetScript("OnDragStop", function() t:SetScript("OnUpdate", nil) end)
    -- Le coin bas droit règle la taille.
    local c = CreateFrame("Button", nil, w.corps) c:SetSize(26, 26) c:SetPoint("BOTTOMRIGHT") c:RegisterForDrag("LeftButton")
    for i = 1, 2 do local l = c:CreateLine(nil, "OVERLAY") l:SetThickness(1.5) l:SetColorTexture(1, 1, 1, .35) l:SetStartPoint("BOTTOMRIGHT", c, -6 - i * 6, 6) l:SetEndPoint("BOTTOMRIGHT", c, -6, 6 + i * 6) end
    c:SetScript("OnDragStart", function()
      local l, h, bas = w:GetWidth(), w:GetHeight(), (w:GetBottom() or 0) - (r:GetBottom() or 0)
      local g = (w:GetLeft() or 0) - (r:GetLeft() or 0)
      suit(function(a, b) local nl, nh = math.max(360, math.min(820, l + a)), math.max(280, math.min(760, h - b)) w:SetSize(nl, nh) w:ClearAllPoints() w:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", g, bas + h - nh) B.db.messagesTaille = { nl, nh } if n == 1 then B.db.messagesPlace = { g, bas + h - nh } end w.Compose() end)
    end)
    c:SetScript("OnDragStop", function() t:SetScript("OnUpdate", nil) end)
    -- Le fil
    w.fils_ = CreateFrame("Frame", nil, w.corps) w.fils_:SetClipsChildren(true) w.fils_:EnableMouseWheel(true) w.fils_:SetPoint("TOPLEFT", 14, -78) w.fils_:SetPoint("BOTTOMRIGHT", -14, 86)
    w.fils_:SetHyperlinksEnabled(true)
    w.y, w.haut_, w.bulles = 0, 0, {}
    local function bulle(i)
      local b = w.bulles[i]
      if b then return b end
      b = CreateFrame("Frame", nil, w.fils_)
      b:SetHyperlinksEnabled(true)
      b.fond = B.Carte(b, 8, 1, 1, 1, 1)
      b.t = B.Texte(b, 18, "LEFT") B.Lettres(b.t, 18 * B.CORPS, B.CONTOUR) b.t:SetPoint("TOPLEFT", 14, -8) b.t:SetSpacing(3) b.t:SetShadowColor(0, 0, 0, 0)
      b.h_ = B.Texte(w.fils_, 14, "LEFT") b.h_:SetTextColor(.7, .77, .82)
      b:SetScript("OnHyperlinkClick", function(_, lien, texte, bouton)
        if lien:find("^BIGILUAurl:") then w.Copie(lien:sub(12)) return end
        SetItemRef(lien, texte, bouton)
      end)
      b:SetScript("OnHyperlinkEnter", function(_, lien) if lien:find("^item:") or lien:find("^spell:") or lien:find("^quest:") then GameTooltip:SetOwner(b, "ANCHOR_CURSOR") GameTooltip:SetHyperlink(lien) GameTooltip:Show() end end)
      b:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
      w.bulles[i] = b
      return b
    end
    local function pose()
      local h = w.fils_:GetHeight()
      for i = 1, w.nb or 0 do
        local b = w.bulles[i]
        local y = b.y_ + w.y
        local vu = y + b.haute > -30 and y < h + 30
        b:SetShown(vu) b.h_:SetShown(vu and b.avecHeure)
        if vu then
          local e = b.e_ or 1
          b:ClearAllPoints() b:SetPoint(b.moi and "BOTTOMRIGHT" or "BOTTOMLEFT", b.moi and 60 * (1 - e) or -60 * (1 - e), y) b:SetAlpha(math.max(0, math.min(1, e)) * math.max(.12, math.min(1, (h - y) / 50)))
          b.h_:ClearAllPoints() b.h_:SetPoint(b.moi and "BOTTOMRIGHT" or "BOTTOMLEFT", w.fils_, b.moi and "BOTTOMRIGHT" or "BOTTOMLEFT", b.moi and -4 or 4, y + b.haute + 4)
          -- L'heure s'efface avant de toucher l'en-tête : jamais une ligne coupée en deux.
          b.h_:SetAlpha(math.max(0, math.min(1, (h - y - b.haute - 20) / 14)))
        end
      end
    end
    -- « neuf » : le dernier message vient d'arriver, il entre avec de l'élan et pousse les autres.
    function w.Compose(neuf)
      local cl = w.convs[w.actif or 1]
      local d = cl and base[cl]
      if not d then return end
      local large = w:GetWidth() - 28
      if w.vuCle ~= cl then w.vuCle, w.vus = cl, VUS end
      local depart, y, k = math.max(1, #d.l - w.vus + 1), 0, 0
      w.encore = depart > 1
      for i = #d.l, depart, -1 do
        k = k + 1
        local b, x, av = bulle(k), d.l[i], d.l[i - 1]
        b.moi = x.m == 1
        b.t:SetWidth(large * .78 - 28) b.t:SetText(liens(x.s))
        local lt = math.min(large * .78 - 28, b.t:GetUnboundedStringWidth() + 2)
        b.haute = (b.t:GetStringHeight() or 20) + 17
        b:SetSize(math.max(34, lt + 34), b.haute)
        if x.i then b.fond:SetVertexColor(1, 1, 1, 0) b.t:SetTextColor(.914, .741, .467) elseif b.moi then b.fond:SetVertexColor(w.c[1], w.c[2], w.c[3], .94) b.t:SetTextColor(.02, .05, .07) else b.fond:SetVertexColor(.15, .19, .24, .94) b.t:SetTextColor(.95, .97, .98) end
        b.avecHeure = not av or av.m ~= x.m or x.t - av.t > 300
        b.h_:SetText((not av or jour(av.t) ~= jour(x.t)) and jour(x.t) .. "  " .. heure(x.t) or heure(x.t))
        b.y_ = y b.e_ = 1
        y = y + b.haute + (b.avecHeure and 34 or 5)
      end
      for i = k + 1, #w.bulles do w.bulles[i]:Hide() w.bulles[i].h_:Hide() end
      w.nb, w.haut_ = k, y
      w.vide:SetShown(k == 0)
      if neuf and k > 0 then
        local b = w.bulles[1]
        b.e_ = 0
        if not b.moi then w.Alerte() end
        B.Ressort(b, "e_", 1, pose, 260, 20)
        w.y, w.but_ = -b.haute - 10, 0
        B.Anime(w, "y", 0, 13, pose)
      end
      pose()
    end
    w.fils_:SetScript("OnMouseWheel", function(_, s) w.but_ = math.max(-math.max(0, w.haut_ - w.fils_:GetHeight()), math.min(0, (w.but_ or 0) - s * 70)) B.Anime(w, "y", w.but_, 14, pose)
      -- Arrivé en haut : les messages plus anciens se chargent.
      if s > 0 and w.encore and w.but_ <= -math.max(0, w.haut_ - w.fils_:GetHeight()) + 1 then w.vus = w.vus + VUS w.Compose() end
    end)
    w.vide = B.Texte(w.fils_, 22, "LEFT", "Light") w.vide:SetPoint("BOTTOMLEFT", 12, 14) w.vide:SetText("Aucun message.") w.vide:SetTextColor(.82, .88, .91)
    -- L'écriture
    local e = B.Champ(w.corps, 100, "Écrire…", 1000) w.e = e
    e:ClearAllPoints() e:SetPoint("BOTTOMLEFT", 22, 42) e:SetPoint("BOTTOMRIGHT", -22, 42) e:SetHeight(34) B.Lettres(e, 18) e:SetAltArrowKeyMode(false)
    local compte = B.Texte(w.corps, 14, "RIGHT") compte:SetPoint("BOTTOMRIGHT", -34, 16) compte:SetTextColor(.82, .88, .91)
    -- Le compte et le geste rangé à droite partagent la même place.
    local function dit(s) compte:SetText(s) for _, b in ipairs(w.gestes or {}) do if b.loin_ then b:SetShown(s == "") end end end
    e:HookScript("OnTextChanged", function() local k = #(e:GetText() or "") dit(k > 200 and (k > 255 and math.ceil(k / 255) .. " messages" or tostring(255 - k)) or "") end)
    e:SetScript("OnEnterPressed", B.Garde("envoyer un message", function()
      local s, cl = strtrim(e:GetText() or ""), w.convs[w.actif]
      if s == "" then e:ClearFocus() return end
      if muet() then M.Systeme(cl, "Le jeu bloque les messages ici pour le moment.") return end
      if #s > 255 and s:find("|H", 1, true) then M.Systeme(cl, "Message trop long avec un lien : à raccourcir ou à envoyer en deux fois.") return end
      if not envoie(cl, s) then M.Systeme(cl, "Cet ami n'est plus connecté.") return end
      dernierEcrit = cl
      local h = w.saisies[cl] or {} w.saisies[cl] = h h[#h + 1] = s w.rappel = nil
      e:SetText("")
    end))
    e:SetScript("OnEscapePressed", function() e:ClearFocus() w.Ferme() end)
    -- Flèche haut : le dernier message envoyé revient.
    e:SetScript("OnArrowPressed", function(_, k)
      local h = w.saisies[w.convs[w.actif]]
      if not h or k ~= "UP" and k ~= "DOWN" then return end
      w.rappel = math.max(1, math.min(#h + 1, (w.rappel or #h + 1) + (k == "UP" and -1 or 1)))
      e:SetText(h[w.rappel] or "")
    end)
    e:SetScript("OnTabPressed", function() if #w.convs > 1 then w.Va(w.actif % #w.convs + 1) e:SetFocus() end end)
    -- Une adresse à copier : le jeu interdit de le faire à la place du joueur.
    local cp = B.Champ(w.corps, 100, "") cp:SetPoint("BOTTOMLEFT", 22, 42) cp:SetPoint("BOTTOMRIGHT", -22, 42) cp:SetHeight(34) cp:Hide()
    function w.Copie(s) e:Hide() cp:Show() cp:SetText(s) cp:SetFocus() cp:HighlightText() dit("Ctrl + C pour copier") end
    local function fini() cp:Hide() e:Show() dit("") end
    cp:SetScript("OnEditFocusLost", fini) cp:SetScript("OnEscapePressed", function() cp:ClearFocus() end) cp:SetScript("OnEnterPressed", function() cp:ClearFocus() end)
    -- Actions rapides.
    w.gestes = {}
    for i = 1, 5 do
      local b = CreateFrame("Button", nil, w.corps) b:SetHeight(24) b.t = B.Texte(b, 15, "LEFT") b.t:SetPoint("LEFT") b.t:SetTextColor(.82, .88, .91)
      b:SetScript("OnEnter", function() b.t:SetTextColor(1, 1, 1) end) b:SetScript("OnLeave", function() b.t:SetTextColor(.82, .88, .91) end)
      b:SetScript("OnClick", function() if b.agit then b.agit() end end)
      w.gestes[i] = b
    end
    -- Les onglets, dès la deuxième conversation. Glisser un onglet le détache.
    w.onglets = {}
    local function onglet(i)
      local b = w.onglets[i]
      if b then return b end
      b = CreateFrame("Button", nil, w.corps) b:SetHeight(34) b:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp") b:RegisterForDrag("LeftButton")
      b.f = B.Lamelle(b, .03, .045, .062, .94) b.v = CreateFrame("Frame", nil, b) b.v:SetPoint("BOTTOMLEFT", 4, 0) b.v:SetPoint("BOTTOMRIGHT", -8, 0) b.v:SetHeight(3) b.v.x = B.Lamelle(b.v, 1, 1, 1, 1)
      b.t = B.Texte(b, 16, "LEFT") b.t:SetPoint("LEFT", 16, 0) b.t:SetWordWrap(false)
      b.n = pastille(b, 20) b.n:SetPoint("RIGHT", -12, 0)
      B.Survol(b, nil, .2)
      b:SetScript("OnClick", function(_, k) if k == "LeftButton" then w.Va(i) else w.Retire(i) end end)
      b:SetScript("OnDragStart", function() M.Detache(w, i) end)
      w.onglets[i] = b
      return b
    end
    function w.Onglets()
      local nb = #w.convs
      local l = math.min(170, (w:GetWidth() - 20) / math.max(1, nb))
      for i, k in ipairs(w.convs) do
        local b, d = onglet(i), base[k]
        b:SetShown(nb > 1) b:SetWidth(l) b:SetPoint("BOTTOMLEFT", w.corps, "TOPLEFT", 12 + (i - 1) * (l - 4), 2)
        local rr, g, bb = B.Classe(d.code)
        b.t:SetWidth(l - 50) b.t:SetText(titre(d)) b.t:SetTextColor(rr, g, bb) b.v.x:SetVertexColor(rr, g, bb) b.v:SetAlpha(i == w.actif and 1 or 0) b.t:SetAlpha(i == w.actif and 1 or .75)
        b.n.Met(i == w.actif and 0 or d.vu or 0)
      end
      for i = nb + 1, #w.onglets do w.onglets[i]:Hide() end
    end
    function w.Va(i)
      w.actif = math.max(1, math.min(#w.convs, i))
      local cle = w.convs[w.actif]
      local d = cle and base[cle]
      if not d then w.Ferme() return end
      if w.cle and w.cle ~= cle then w.brouillons = w.brouillons or {} w.brouillons[w.cle] = e:GetText() e:SetText(w.brouillons[cle] or "") w.rappel = nil end
      w.cle, d.vu = cle, 0
      local img, teinte, ac = B.Ambiance(d.code)
      w.c = ac
      w.lieu:SetTexture([[Interface\AddOns\BIGILUA\Decors\]] .. img) w.lieu:SetVertexColor(.2 * teinte[1], .2 * teinte[2], .2 * teinte[3])
      local f = math.min(.6, w:GetWidth() / w:GetHeight() / (16 / 9) * .8) w.lieu:SetTexCoord(.66 - f / 2, .66 + f / 2, .12, .92)
      w.lum:SetVertexColor(ac[1], ac[2], ac[3]) w.signal:SetColorTexture(ac[1], ac[2], ac[3], 1) w.eclat_:SetVertexColor(ac[1], ac[2], ac[3])
      w.qui_:SetWidth(w:GetWidth() - 80) w.qui_:SetText(titre(d)) w.qui_:SetTextColor(B.Classe(d.code))
      local s, ami = M.Etat(cle, d)
      w.infos:SetText(s)
      local g = {}
      if not d.bnet then
        g[1] = { "Inviter", function() C_PartyInfo.InviteUnit(d.nom) end }
        if not ami then g[#g + 1] = { "Ajouter en ami", function() B.AjouteAmi(d.nom) end } end
      end
      g[#g + 1] = { "Copier", function() local l = {} for i = math.max(1, #d.l - 30), #d.l do local x = d.l[i] l[#l + 1] = "[" .. heure(x.t) .. "] " .. (x.m == 1 and "Moi" or titre(d)) .. " : " .. net(x.s) end w.Copie(table.concat(l, "  ")) end }
      if M.Historique then g[#g + 1] = { "Historique", function() M.Historique(cle) end } end
      -- Ignorer se tient à l'écart des gestes courants.
      if not d.bnet then
        g[#g + 1] = { w.sur_ == cle and "Confirmer" or "Ignorer", function() if w.sur_ ~= cle then w.sur_ = cle B.Arme() w.Va(w.actif) C_Timer.After(3, function() if w.sur_ == cle then w.sur_ = nil end if w.cle == cle and w:IsShown() then w.Va(w.actif) end end) elseif not B.Double() then w.sur_ = nil C_FriendList.AddIgnore(d.nom) w.Retire(w.actif) end end }
        g[#g].loin = true
      end
      local px = 24
      for k, b in ipairs(w.gestes) do b.loin_ = g[k] and g[k].loin b:SetShown(g[k] ~= nil and not (b.loin_ and (compte:GetText() or "") ~= "")) if g[k] then b.agit = g[k][2] b.t:SetText(g[k][1]) local lt = (b.t:GetStringWidth() or 60) + 4 if g[k].loin then px = math.max(px, w:GetWidth() - lt - 34) end b:SetWidth(lt) b:SetPoint("BOTTOMLEFT", px, 12) px = px + lt + 18 end end
      w.but_, w.y = 0, 0
      w.Onglets() w.Compose() M.Signale()
    end
    function w.Retire(i)
      local cle = table.remove(w.convs, i)
      -- L'onglet actif reste le même quand un autre se ferme : ce qui est écrit ne change jamais de destinataire.
      if w.actif and i < w.actif then w.actif = w.actif - 1 end
      if #w.convs == 0 then w.actif, w.cle = nil, nil e:SetText("") w.Ferme() else w.Va(math.min(w.actif or 1, #w.convs)) end
      if w.brouillons then w.brouillons[cle] = nil end
    end
    -- Animation du signal : déplacement court sans rebond, puis fondu.
    function w.Alerte()
      B.Tween(w, "m_c", 1, 0, .17, function(_, v) w.corps:ClearAllPoints() w.corps:SetPoint("TOPLEFT", 8 * v, 0) w.corps:SetPoint("BOTTOMRIGHT", 8 * v, 0) end)
      B.Tween(w, "m_s", 1, 0, 1.4, function(_, v) w.signal:SetAlpha(math.min(1, v * 1.5)) w.eclat_:SetAlpha(.7 * v) end, 0, function(x) return x end)
    end
    function w.Montre()
      if w:IsShown() and w.but ~= 0 then return end
      w.but = 1 w:Show()
      -- Ouverture depuis le bas.
      B.Ressort(w, "m_w", 1, function(_, v) w.corps:SetAlpha(math.max(0, math.min(1, v * 1.4))) w.corps:SetScale(.97 + .03 * v) end, 300, 22)
    end
    function w.Ferme() w.but = 0 t:SetScript("OnUpdate", nil) e:ClearFocus() B.Tween(w, "m_w", w.m_w or 1, 0, .16, function(_, v) w.corps:SetAlpha(math.max(0, v)) w.corps:SetScale(.97 + .03 * v) end, 0, nil, function() if w.but == 0 then w:Hide() end end) M.Signale() end
    w:SetScript("OnHide", function() t:SetScript("OnUpdate", nil) if w.but ~= 0 then w.but, w.m_w = 0, 0 M.Signale() end end)
    M.fenetres[n] = w
    return w
  end
  function M.Etat(cle, d)
    if d.bnet then
      local id = comptes[cle]
      local a = id and C_BattleNet.GetAccountInfoByID(id)
      local j = a and a.gameAccountInfo
      if j and j.isOnline then return j.characterName and j.characterName .. (j.areaName and "   " .. j.areaName or "") or j.richPresence or "En ligne", true end
      return "Ami Battle.net", true
    end
    local a = C_FriendList.GetFriendInfo(d.nom) or C_FriendList.GetFriendInfo(titre(d))
    if a then return a.connected and "Niveau " .. (a.level or "?") .. "   " .. (a.area or "") or "Hors ligne", true end
    return (d.race and d.race .. "   " or "") .. (d.classe or ""), false
  end
  -- Ouvre une conversation. « ecrire » : le clavier suit.
  function M.Ouvre(cle, ecrire, texteDeja)
    local w, i = fenetreDe(cle)
    if not w then
      w = nil
      for _, x in ipairs(M.fenetres) do if #x.convs == 0 then w = x break end end
      if M.fenetres[1] and #M.fenetres[1].convs > 0 then w = M.fenetres[1] end
      w = w or cree()
      w.convs[#w.convs + 1] = cle
      i = #w.convs
    end
    if ecrire or not w:IsShown() or w.but == 0 or #w.convs == 1 then w.Va(i) else w.Onglets() end
    w.Montre()
    if not ecrire then w.Alerte() end
    if ecrire then
      w:Raise()
      -- Une image plus tard : sinon la touche qui a ouvert la fenêtre s'écrirait dedans.
      C_Timer.After(0, function() w.e:SetFocus() if texteDeja and texteDeja ~= "" then w.e:SetText(texteDeja) end end)
    end
    return w
  end
  function M.Detache(w, i)
    local cle = w.convs[i]
    local ecrit = i == w.actif and w.e:GetText() or w.brouillons and w.brouillons[cle] or ""
    w.Retire(i)
    local libre_
    for k, x in ipairs(M.fenetres) do if k > 1 and #x.convs == 0 then libre_ = x end end
    local n = libre_ or cree()
    n.convs = { cle }
    local x, y = B.Souris(r)
    n:ClearAllPoints() n:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", x - 60, y - n:GetHeight() + 20)
    n.Va(1) n.e:SetText(ecrit) n.Montre()
  end
  function M.Ecris(nom, texteDeja) local cle, n = duJoueur(nom) conv(cle, n) M.Ouvre(cle, true, texteDeja) end
  function M.EcrisCompte(id, texteDeja) local cle, n = duCompte(id) if not cle then return false end conv(cle, n, true) M.Ouvre(cle, true, texteDeja) return true end
  local function ajoute(cle, x)
    local c = base[cle]
    c.l[#c.l + 1] = x
    if #c.l > MAX then table.remove(c.l, 1) end
    local w, i = fenetreDe(cle)
    if w and i == w.actif then w.Compose(true) end if M.HistoriqueSuit then M.HistoriqueSuit() end
    return w, i
  end
  function M.Systeme(cle, s) ajoute(cle, { t = time(), s = s, i = 1 }) end
  -- Conversations, de la plus récente à la plus ancienne, pour l'écran Social.
  local textes = {}
  function M.Liste()
    local l = {}
    for k, c in pairs(base) do
      local d = c.l[#c.l]
      if d then
        local memo = textes[k]
        if not memo or memo[1] ~= #c.l or memo[3] ~= d.t then local tout = {} for i, x in ipairs(c.l) do tout[i] = x.s end memo = { #c.l, net(table.concat(tout, " ")):lower(), d.t } textes[k] = memo end
        l[#l + 1] = { cle = "m" .. k, conv = k, nom = titre(c), sous = (d.m == 1 and "Vous : " or "") .. net(d.s), niv = jour(d.t) == "Aujourd'hui" and heure(d.t) or jour(d.t), code = c.code, en = true, t = d.t, vu = c.vu or 0, cherche = memo[2] }
      end
    end
    table.sort(l, function(a, b) return a.t > b.t end)
    return l
  end
  function M.Oublie(cle) local w, i = fenetreDe(cle) if w then w.Retire(i) end base[cle] = nil M.Signale() end

  -- Pastilles : un message attend, sa fenêtre est fermée. Une par personne, au bord gauche.
  pastilles = {}
  local colonne = CreateFrame("Frame", nil, r) colonne:SetPoint("BOTTOMLEFT", 22, 330) colonne:SetSize(60, 300) colonne:SetFrameStrata("DIALOG")
  function M.Signale()
    local l = {}
    for k, c in pairs(base) do if (c.vu or 0) > 0 then local w, i = fenetreDe(k) if not w or not w:IsShown() or w.but == 0 then l[#l + 1] = { k, c } end end end
    table.sort(l, function(a, b) return a[2].l[#a[2].l].t > b[2].l[#b[2].l].t end)
    for i, d in ipairs(l) do
      local p = pastilles[i]
      if not p then
        p = CreateFrame("Button", nil, colonne) p:SetSize(52, 52) p:RegisterForClicks("LeftButtonUp", "RightButtonUp") p:SetPoint("BOTTOMLEFT", 0, (i - 1) * 64)
        p.c = CreateFrame("Frame", nil, p) p.c:SetSize(52, 52) p.c:SetPoint("CENTER")
        p.g = B.Lumiere(p.c, "lueur", 130, 130, B.GLACE, .5, "BACKGROUND") p.g:SetPoint("CENTER")
        local nuit = B.Image(p.c, "rond", 50, "BORDER") nuit:SetPoint("CENTER") nuit:SetVertexColor(.03, .045, .062, .96)
        p.o = B.Image(p.c, "orbite", 54, "ARTWORK") p.o:SetPoint("CENTER")
        p.t = B.Texte(p.c, 26, "CENTER", "Light") p.t:SetPoint("CENTER")
        p.n = pastille(p.c, 20) p.n:SetPoint("CENTER", 18, 18)
        p.qui_ = B.Texte(p.c, 18, "LEFT") p.qui_:SetPoint("LEFT", p.c, "RIGHT", 12, 0) p.qui_:SetAlpha(0)
        local function loupe(_, v) p.c:SetScale(1 + .14 * v) p.qui_:SetAlpha(math.max(0, math.min(1, v))) end
        p:SetScript("OnEnter", function() B.Ressort(p, "m_z", 1, loupe) end) p:SetScript("OnLeave", function() B.Ressort(p, "m_z", 0, loupe) end)
        p:SetScript("OnClick", function(_, b) if b == "RightButton" then base[p.cle].vu = 0 M.Signale() else M.Ouvre(p.cle, true) end end)
        pastilles[i] = p
      end
      if p.cle ~= d[1] or not p:IsShown() then B.Ressort(p, "m_e", 1, function(_, v) p.c:SetPoint("CENTER", -90 * (1 - v), 0) end, 240, 18) p.m_e = 0 end
      local rr, g, b = B.Classe(d[2].code)
      p.cle = d[1] p.g:SetVertexColor(rr, g, b) p.o:SetVertexColor(rr, g, b) p.t:SetTextColor(rr, g, b) p.qui_:SetTextColor(rr, g, b)
      p.t:SetText(titre(d[2]):match("^[%z\1-\127\194-\244][\128-\191]*") or "?") p.qui_:SetText(titre(d[2])) p.n.Met(d[2].vu)
      p:Show()
    end
    for i = #l + 1, #pastilles do pastilles[i]:Hide() end
    if B.MenuCompte then B.MenuCompte("users", nonLus()) end
  end

  -- Vrai si cette conversation est à l'écran, ou va s'y ouvrir : sinon un message envoyé reste aussi dans la discussion.
  local function ouverte_(cle) local w = fenetreDe(cle) return w and w:IsShown() and w.but ~= 0 or false end
  local function ouvrable() return not InCombatLockdown() or B.db.messagesCombat or false end
  -- Réception ----------------------------------------------------------------
  local dernierSon = 0
  local function recoit(cle, texte, code, race, nomClasse, moi)
    local c = base[cle]
    c.code, c.race, c.classe = code or c.code, race or c.race, nomClasse or c.classe
    local w, i = ajoute(cle, { t = time(), m = moi and 1 or nil, s = texte, p = perso, k = clePerso })
    if moi then dernierEcrit = cle if not ouverte_(cle) and ouvrable() then M.Ouvre(cle) end return end
    dernierRecu = cle
    if GetTime() - dernierSon > 2 then dernierSon = GetTime() PlaySound(SOUNDKIT.TELL_MESSAGE) end
    if FlashClientIcon then FlashClientIcon() end
    local ouverte = w and w:IsShown() and w.but ~= 0
    if ouverte and i == w.actif then return end
    c.vu = (c.vu or 0) + 1
    if ouverte then w.Onglets()
    -- Une page ouverte n'est pas recouverte : le message attend dans sa pastille, comme en combat.
    elseif not B.Occupe() and ouvrable() then M.Ouvre(cle) end
    M.Signale()
  end
  -- Les messages d'un maître de jeu restent dans la discussion du jeu.
  local function mien(texte, nom, drapeau) return B.Connu(texte) and B.Connu(nom) and not muet() and not (B.Connu(drapeau) and (drapeau == "GM" or drapeau == "DEV")) end
  local ev = CreateFrame("Frame")
  for _, n in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER_PLAYER_OFFLINE", "CHAT_MSG_AFK", "CHAT_MSG_DND", "CHAT_MSG_SYSTEM", "FRIENDLIST_UPDATE" }) do ev:RegisterEvent(n) end
  local absent = ERR_CHAT_PLAYER_NOT_FOUND_S and "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
  ev:SetScript("OnEvent", B.Garde("messages", function(_, n, texte, nom, _, _, _, drapeau, _, _, _, _, _, guid, compte)
    if n == "FRIENDLIST_UPDATE" then for _, w in ipairs(M.fenetres) do if w:IsShown() and w.cle and base[w.cle] then w.infos:SetText((M.Etat(w.cle, base[w.cle]))) end end return end
    if n == "CHAT_MSG_SYSTEM" then
      local q = B.Connu(texte) and absent and texte:match(absent)
      if q then local cle = duJoueur(q) if base[cle] and fenetreDe(cle) then M.Systeme(cle, "Ce joueur n'est pas connecté.") end end
      return
    end
    if not mien(texte, nom, drapeau) then return end
    if n == "CHAT_MSG_AFK" or n == "CHAT_MSG_DND" then local cle = duJoueur(nom) if base[cle] and fenetreDe(cle) then M.Systeme(cle, (n == "CHAT_MSG_AFK" and "Absent : " or "Occupé : ") .. texte) end return end
    if n:find("BN_") then
      if not B.Connu(compte) or not compte then return end
      local cle, court, a = duCompte(compte)
      if not cle then return end
      conv(cle, court, true)
      if n == "CHAT_MSG_BN_WHISPER_PLAYER_OFFLINE" then M.Systeme(cle, "Cet ami n'est pas connecté.") return end
      recoit(cle, texte, a.gameAccountInfo and a.gameAccountInfo.classFilename, nil, nil, n == "CHAT_MSG_BN_WHISPER_INFORM")
      return
    end
    local cle, long = duJoueur(nom)
    conv(cle, long)
    local nc, code, race
    if B.Connu(guid) and guid and guid ~= "" then nc, code, race = GetPlayerInfoByGUID(guid) end
    recoit(cle, texte, code, race, nc, n == "CHAT_MSG_WHISPER_INFORM")
  end))
  -- Ce qui arrive ici n'a pas à encombrer la discussion.
  local filtre = function(_, n, texte, nom, _, _, _, drapeau, _, _, _, _, _, _, compte)
    if not mien(texte, nom, drapeau) then return false end
    if n:find("BN_") and not (B.Connu(compte) and compte and duCompte(compte)) then return false end -- compte inconnu : le message reste dans la discussion
    if n:find("INFORM") and not ouvrable() then
      local cle if n:find("BN_") then cle = duCompte(compte) else cle = duJoueur(nom) end
      return cle ~= nil and ouverte_(cle)
    end
    return true
  end
  local pose_ = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
  for _, n in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM" }) do pose_(n, filtre) end

  -- Répondre (R), chuchoter depuis un menu, /ch : tout mène ici, sauf quand le jeu verrouille la discussion.
  local occupe = false
  local function rend(boite) occupe = true pcall(boite.ClearChat or boite.Deactivate, boite) occupe = false end
  local function entete(boite)
    if occupe or muet() or not boite.GetChatType then return end
    local g, a = boite:GetChatType(), boite:GetTellTarget()
    if g ~= "WHISPER" and g ~= "BN_WHISPER" or not B.Connu(a) or not a or a == "" then return end
    local deja = boite:GetText() or ""
    if not B.Connu(deja) or deja:sub(1, 1) == "/" then deja = "" end
    if g == "BN_WHISPER" then
      local id = BNet_GetBNetIDAccount and BNet_GetBNetIDAccount(a)
      if not id or not M.EcrisCompte(id, deja) then return end
    else M.Ecris(a, deja) end
    rend(boite)
  end
  for i = 1, NUM_CHAT_WINDOWS or 10 do local b = _G["ChatFrame" .. i .. "EditBox"] if b and b.UpdateHeader then hooksecurefunc(b, "UpdateHeader", B.Garde("chuchoter", entete)) end end
  local function reprend(quoi) return B.Garde("répondre", function() local cle = quoi() if not muet() and cle and base[cle] then M.Ouvre(cle, true) end end) end
  if ChatFrameUtil and ChatFrameUtil.ReplyTell then
    hooksecurefunc(ChatFrameUtil, "ReplyTell", reprend(function() return dernierRecu end))
    hooksecurefunc(ChatFrameUtil, "ReplyTell2", reprend(function() return dernierEcrit end))
    -- Maj + clic sur un objet : le lien va dans le message en cours.
    if ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", function(lien) for _, w in ipairs(M.fenetres) do if w:IsShown() and w.e:HasFocus() and lien then w.e:Insert(lien) end end end) end
  end
  M.Signale()
end }
