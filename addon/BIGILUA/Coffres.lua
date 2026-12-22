local _, B = ...
-- Courrier et banque. Les sacs restent ouverts à droite : tout passe de l'un à l'autre.
local function jours(n) if not n then return "" end if n < 1 then return "|cffff8a80< 1 j|r" end return math.floor(n) .. " j" end

-- Rangée de noms sous un champ. Les derniers destinataires restent dans la sauvegarde locale de l'addon.
function B.Destinataires(p, champ, l)
  local s = CreateFrame("Frame", nil, p) s:SetSize(l, 30)
  local moi, royaume = UnitName("player"), GetRealmName and GetRealmName() or ""
  B.db.persos, B.db.destinataires = B.db.persos or {}, B.db.destinataires or {}
  B.db.persos[moi .. "|" .. royaume] = select(2, UnitClass("player"))
  local bs, liste = {}, {}
  local function tous()
    local t, vus = {}, { [moi] = true }
    local function a(nom, code) if nom and B.Connu(nom) then nom = Ambiguate(nom, "none") if not vus[nom] then vus[nom] = true t[#t + 1] = { nom, code } end end end
    for _, n in ipairs(B.db.destinataires) do a(n[1], n[2]) end
    for k, c in pairs(B.db.persos) do local n, q = k:match("^(.-)|(.*)$") if q == royaume then a(n, c) end end
    for i = 1, C_FriendList.GetNumFriends() do local x = C_FriendList.GetFriendInfoByIndex(i) if x and x.connected then a(x.name) end end
    local id = C_Club.GetGuildClubId()
    if id and not (C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then for _, m in ipairs(C_Club.GetClubMembers(id) or {}) do local x = C_Club.GetMemberInfo(id, m) if x and x.presence == Enum.ClubMemberPresence.Online then local c = x.classID and C_CreatureInfo.GetClassInfo(x.classID) a(x.name, c and c.classFile) end end end
    return t
  end
  local source = {}
  local function pose()
    local q, x, n = strtrim(champ:GetText() or ""):lower(), 0, 0
    liste = {}
    for _, d in ipairs(source) do
      if d[1]:lower() ~= q and d[1]:lower():sub(1, #q) == q then
        local b = bs[n + 1]
        if not b then
          b = CreateFrame("Button", nil, s) b:SetHeight(28) b.f = B.Lamelle(b, .6, .75, .85, .16) B.Survol(b, nil, .3)
          b.t = B.Texte(b, 16, "CENTER") b.t:SetPoint("CENTER")
          b:SetScript("OnClick", function() champ:SetText(b.d[1]) s.apres() end)
          bs[n + 1] = b
        end
        b.t:SetText(d[1])
        local large = (b.t:GetStringWidth() or 60) + 30
        if x + large > l then break end
        n = n + 1 liste[n] = d
        b.d = d b.t:SetTextColor(B.Classe(d[2])) b:SetWidth(large) b:SetPoint("LEFT", x, 0) b:Show()
        x = x + large + 4
      end
    end
    for i = n + 1, #bs do bs[i]:Hide() end
  end
  function s.Maj() source = tous() pose() end
  function s.Premier() local q = strtrim(champ:GetText() or "") if q ~= "" and liste[1] and #q < #liste[1][1] then champ:SetText(liste[1][1]) end end
  function s.Retient(nom)
    local l2 = { { nom } }
    for _, d in ipairs(B.db.destinataires) do if d[1]:lower() == nom:lower() then l2[1][2] = d[2] elseif #l2 < 8 then l2[#l2 + 1] = d end end
    for _, d in ipairs(source) do if d[1]:lower() == nom:lower() then l2[1][2] = d[2] or l2[1][2] end end
    B.db.destinataires = l2
  end
  s.apres = function() end
  champ:HookScript("OnTextChanged", pose)
  return s
end

B.ModuleFenetre("courrier", function()
  local G = B.GLACE
  local f, choisi, tout, sautes, sur = nil, nil, nil, {}, nil
  local total_, pris_, fini_ = 0, 0, nil
  local NB, ENVOI = ATTACHMENTS_MAX_RECEIVE or 16, ATTACHMENTS_MAX_SEND or 12
  local function lettres()
    local l = {}
    for i = 1, (GetInboxNumItems()) do
      local icone, timbre, de, objet, or_, cr, reste, nb, lu, retour, texte, repond, mj = GetInboxHeaderInfo(i)
      l[i] = { i = i, icone = icone or timbre, de = de or "Inconnu", objet = objet or "", argent = or_ or 0, cr = cr or 0, reste = reste, nb = nb or 0, lu = lu, retour = retour, ecrit = texte, repond = repond, mj = mj }
    end
    return l
  end
  local function montre(i, neuf)
    local d = i and lettres()[i]
    f.Montre(f.page, d ~= nil)
    if not d then return end
    f.page.i = i
    f.objet:SetText(d.objet) f.de:SetText(d.de .. (d.retour and "   |cff6b5a50retournée|r" or "")) f.reste:SetText(jours(d.reste))
    -- Lire le texte marque la lettre comme lue : seulement quand on l'ouvre.
    if neuf then
      local corps = GetInboxText(i)
      f.corps:SetText(corps or "") f.zone.Hauteur((f.corps:GetStringHeight() or 0) + 10) f.zone.Haut()
      -- La lettre se déplie : une lame de lumière descend et découvre la page.
      B.Tween(f.pli, "m_o", 0, 1, .7, function(_, v) f.pli:SetHeight(math.max(1, 652 * v)) f.gestes:SetAlpha(math.min(1, .3 + v * 2)) f.fil:SetAlpha(math.sin(math.min(1, v) * math.pi)) end)
    end
    local n, reste_ = 0, 0
    -- Pendant qu'on vide une lettre, chaque objet garde sa place : la rangée ne se resserre pas sous la souris.
    local cle = i .. d.de .. d.objet
    local meme = not neuf and f.lettre == cle f.lettre = cle
    for k = 1, NB do if HasInboxItem(i, k) then reste_ = reste_ + 1 end end
    for k = 1, NB do
      local c = f.pieces[k]
      local tenait = meme and reste_ > 0 and c:IsShown()
      c:Hide()
      if not HasInboxItem(i, k) then if tenait then c.image = nil c.c.Met(nil) c:SetAlpha(.4) c:Show() n = n + 1 end
      else
        c:SetAlpha(1)
        local nom, _, image, nb, q = GetInboxItem(i, k)
        c.k = k c.c.Met(image, q, nb) c.nom, c.image = nom, image
        c:SetPoint("TOPLEFT", (n % 8) * 72, -math.floor(n / 8) * 64) c:Show()
        n = n + 1
      end
    end
    f.somme:SetText(d.cr > 0 and "|cffff8a80À payer|r   " .. B.Argent(d.cr) or d.argent > 0 and B.Argent(d.argent) or "")
    f.prendre:SetShown(n > 0 or d.argent > 0)
    f.prendre.t:SetText(sur == i and "Confirmer : payer" or d.cr > 0 and "Payer et prendre" or "Tout prendre")
    f.prendre.eteint = d.cr > GetMoney() f.prendre.Peint()
    f.repondre.eteint = not d.repond f.repondre.Peint()
    f.jeter.t:SetText(sur == -i and "Confirmer" or InboxItemCanDelete(i) and "Supprimer" or "Renvoyer")
  end
  local function envoi()
    for k = 1, ENVOI do
      local c = f.joint[k]
      if HasSendMailItem(k) then local _, _, image, nb, q = GetSendMailItem(k) c.c.Met(image, q, nb) c.plein_ = true else c.c.Met(nil) c.plein_ = false end
    end
    f.port:SetText("Port   " .. B.Argent(GetSendMailPrice()))
  end
  local function maj(_, neuf)
    local ecrire = f.segments.choisi == 2
    local l = lettres()
    f.Montre(f.boite, not ecrire) f.Montre(f.plume, ecrire)
    f.boite:SetShown(not ecrire) f.plume:SetShown(ecrire)
    SetSendMailShowing(ecrire)
    f.detail:SetText(#l == 0 and "vide" or #l .. (#l > 1 and " lettres" or " lettre"))
    f.vide:SetShown(#l == 0 and not ecrire)
    f.liste.Donne(l, neuf)
    f.page:SetShown(not ecrire)
    if choisi and not l[choisi] then choisi = nil end
    montre(not ecrire and choisi or nil)
    if ecrire then envoi() if neuf then f.noms.Maj() if (f.a:GetText() or "") == "" then f.a:SetFocus() end end end
    local a, objets, or_, sommes = 0, 0, 0, 0
    for _, d in ipairs(l) do if d.cr == 0 and not d.mj and (d.argent > 0 or d.nb > 0) then a, objets, or_, sommes = a + 1, objets + d.nb, or_ + d.argent, sommes + (d.argent > 0 and 1 or 0) end end
    -- L'avancement ne compte que ce que le serveur a vraiment confirmé.
    if tout then total_ = math.max(total_, objets + sommes) pris_ = total_ - objets - sommes end
    f.Montre(f.haut, not ecrire) f.haut:SetShown(not ecrire)
    local places = C_Container.CalculateTotalNumberOfFreeBagSlots()
    f.gain:SetText(tout and pris_ .. " sur " .. total_ .. (total_ > 1 and " récupérés" or " récupéré") or fini_ and fini_ or a > 0 and (objets > 0 and objets .. (objets > 1 and " objets" or " objet") or "") .. (or_ > 0 and (objets > 0 and "   " or "") .. B.Argent(or_) or "") .. (objets > places and "   |cffff8a80" .. places .. " places dans tes sacs|r" or "") or "")
    f.tout.t:SetText(tout and "Arrêter" or a > 0 and "Tout ramasser" or "Rien à ramasser")
    f.tout.eteint = not tout and a == 0 f.tout.Peint()
  end
  -- Tout ramasser : une prise à la fois, au rythme du serveur. Les contre-remboursements et les lettres de MJ ne sont jamais touchés.
  local function arrete() if tout then tout:Cancel() tout = nil fini_ = pris_ > 0 and (pris_ > 1 and pris_ .. " récupérés" or "1 récupéré") or nil C_Timer.After(1.6, function() fini_ = nil f.Rafraichit() end) if C_Mail.SetOpeningAll then C_Mail.SetOpeningAll(false) end f.Rafraichit() end end
  local function pas()
    if not f.session or C_Container.CalculateTotalNumberOfFreeBagSlots() == 0 then arrete() return end
    if C_Mail.IsCommandPending() then return end
    for i, d in ipairs(lettres()) do
      if d.cr == 0 and not d.mj then
        if d.argent > 0 then TakeInboxMoney(i) return end
        for k = NB, 1, -1 do
          if HasInboxItem(i, k) then
            local _, id, image = GetInboxItem(i, k)
            if not sautes[id or 0] then local de = f.page.i == i and f.pieces[k]:IsShown() and f.pieces[k] if not de then for _, r in ipairs(f.liste.rangs) do if r:IsShown() and r.donnee and r.donnee.i == i then de = r.c or r end end end B.Vol(image, de or f.liste.rangs[1]) TakeInboxItem(i, k) return end
          end
        end
      end
    end
    arrete()
  end
  local function prend(i)
    local d = lettres()[i]
    if not d then return end
    if d.cr > 0 and sur ~= i then sur = i montre(i) C_Timer.After(4, function() sur = nil f.Rafraichit() end) return end
    sur = nil
    for k = 1, NB do if HasInboxItem(i, k) then local _, _, image = GetInboxItem(i, k) B.Vol(image, f.pieces[k], (k - 1) * .05) end end
    if d.cr > 0 then for k = 1, NB do if HasInboxItem(i, k) then TakeInboxItem(i, k) return end end else AutoLootMailItem(i) end
  end
  f = B.Fen({ cle = "courrier", titre = "Courrier", scene = "cote", maj = B.Garde("courrier", maj), evs = { "MAIL_INBOX_UPDATE", "MAIL_SEND_INFO_UPDATE", "PLAYER_MONEY", "BAG_UPDATE_DELAYED" },
    ouvre = function() choisi, sur, sautes = nil, nil, {} f.segments.Va(1, true) f.page.vu, f.page.but = 0, false end,
    ferme = function() arrete() if not f.cede then SetSendMailShowing(false) end f.Quitte() end })
  local bs = f.Bloc(400, 40, "TOPLEFT", 122, -182, { dx = -50, delai = .06 })
  f.segments = B.Segments(bs, { "Reçu", "Écrire" }, function() maj(nil, true) end, 19) f.segments:SetPoint("LEFT") f.segments.Va(1, true)
  f.boite = f.Bloc(470, 640, "TOPLEFT", 118, -246, { duree = .3, prof = -5 })
  f.liste = B.Liste(f.boite, 470, 640, 60, function(r)
    B.Ligne(r, 60)
    r.pli = B.Lumiere(r, "point", 26, 26, G, 1, "OVERLAY") r.pli:SetPoint("TOPRIGHT", -8, -8)
    r.s:SetSize(r.large - 172, 18)
    r.j = B.Texte(r, 15, "RIGHT") r.j:SetPoint("BOTTOMRIGHT", -16, 10) r.j:SetTextColor(.78, .85, .89)
    r:SetScript("OnClick", function(_, b) if not r.donnee then return end choisi = r.donnee.i sur = nil if b == "RightButton" then prend(choisi) else montre(choisi, true) f.liste.Donne(lettres()) end end)
  end, function(r, d)
    r.c.Met(d.icone, nil, d.nb) r.t:SetText(d.de) r.s:SetText(d.objet) r.j:SetText(jours(d.reste))
    if d.lu and d.i ~= choisi then r.s:SetTextColor(.64, .7, .74) else r.s:SetTextColor(.82, .88, .91) end
    local k = (d.lu and d.i ~= choisi) and .82 or 1 r.t:SetTextColor(k, k, k)
    r.pli:SetAlpha(d.lu and 0 or 1)
    if d.i == choisi then r.fond:SetVertexColor(G[1], G[2], G[3], .34) else r.fond:SetVertexColor(.03, .045, .06, .8) end
  end, 1, 6, "droit")
  f.liste:SetPoint("TOPLEFT")
  f.vide = B.Texte(f, 30, "LEFT", "Light") f.vide:SetPoint("TOPLEFT", 122, -290) f.vide:SetText("Aucune lettre.") f.vide:SetTextColor(.82, .88, .91)
  local p = f.Bloc(660, 660, "TOPLEFT", 630, -230, { dx = 40, delai = .1, prof = -9 })
  f.page = p
  -- Une vraie lettre : une feuille pliée en trois, l'encre dessus.
  B.Nuit(p, 860, 860, -100, 100, .8)
  f.pli = CreateFrame("Frame", nil, p) f.pli:SetPoint("TOPLEFT") f.pli:SetSize(660, 652) f.pli:SetClipsChildren(true)
  f.fil = B.Lumiere(p, "trait", 700, 14, G, 1, "OVERLAY") f.fil:SetPoint("CENTER", f.pli, "BOTTOM") f.fil:SetAlpha(0)
  local papier = f.pli:CreateTexture(nil, "BACKGROUND") papier:SetTexture(B.IMG .. "feuillet") papier:SetPoint("TOPLEFT") papier:SetSize(660, 580)
  f.objet = B.Texte(f.pli, 36, "LEFT", "Light") B.Encre(f.objet) f.objet:SetPoint("TOPLEFT", 36, -24) f.objet:SetSize(590, 44) f.objet:SetWordWrap(false)
  f.de = B.Texte(f.pli, 19, "LEFT") f.de:SetPoint("TOPLEFT", 37, -72) B.Encre(f.de, 1, { .5, .16, .12 })
  f.reste = B.Texte(f.pli, 17, "RIGHT") f.reste:SetPoint("TOPRIGHT", -36, -74) B.Encre(f.reste, .85)
  f.zone = B.Zone(f.pli, 584, 290) f.zone:SetPoint("TOPLEFT", 37, -112)
  f.corps = B.Texte(f.zone.c, 19, "LEFT") f.corps:SetPoint("TOPLEFT") f.corps:SetWidth(576) f.corps:SetSpacing(6) B.Encre(f.corps)
  local bp = CreateFrame("Frame", nil, f.pli) bp:SetPoint("TOPLEFT", 36, -424) bp:SetSize(590, 140)
  f.pieces = {}
  local function piece(par, l)
    local c = CreateFrame("Button", nil, par) c:SetSize(l, l * .94)
    c.c = B.Case(c, l) c.c:SetPoint("CENTER")
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c:SetScript("OnEnter", function() B.Ressort(c.c, "m_z", 1, function(_, v) c.c:SetScale(1 + .12 * v) end, 420, 20) if c.bulle then c.bulle() end end)
    c:SetScript("OnLeave", function() B.Ressort(c.c, "m_z", 0, function(_, v) c.c:SetScale(1 + .12 * v) end) GameTooltip:Hide() end)
    return c
  end
  for k = 1, NB do
    local c = piece(bp, 60)
    c.bulle = function() GameTooltip:SetOwner(c, "ANCHOR_RIGHT") GameTooltip:SetInboxItem(p.i, c.k) GameTooltip:Show() end
    c:SetScript("OnClick", function() local d = lettres()[p.i] if d and d.cr > 0 then prend(p.i) elseif d and c.image then B.Vol(c.image, c) TakeInboxItem(p.i, c.k) end end)
    f.pieces[k] = c
  end
  -- Les gestes ne sont pas pris dans le pli : lisibles et cliquables tout de suite.
  f.gestes = CreateFrame("Frame", nil, p) f.gestes:SetAllPoints(p)
  f.somme = B.Texte(f.gestes, 21, "LEFT", "SemiBold") f.somme:SetPoint("TOPRIGHT", p, "TOPRIGHT", -12, -612) f.somme:SetJustifyH("RIGHT")
  f.prendre = B.Bouton(f.gestes, 200, 42, "Tout prendre", function() prend(p.i) end, true) f.prendre:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -602)
  f.repondre = B.Bouton(f.gestes, 140, 42, "Répondre", function() local d = lettres()[p.i] if not d then return end f.segments.Va(2) f.a:SetText(d.de) f.suj:SetText("RE : " .. d.objet) f.mot:SetFocus() end) f.repondre:SetPoint("TOPLEFT", p, "TOPLEFT", 212, -602)
  f.jeter = B.Bouton(f.gestes, 140, 42, "Supprimer", function()
    local i = p.i local d = lettres()[i]
    if not d then return end
    -- Une lettre qui contient encore quelque chose demande un second clic.
    if (d.nb > 0 or d.argent > 0) and sur ~= -i then sur = -i montre(i) C_Timer.After(4, function() sur = nil f.Rafraichit() end) return end
    sur, choisi = nil, nil
    if InboxItemCanDelete(i) then DeleteInboxItem(i) else ReturnInboxItem(i) end
  end) f.jeter:SetPoint("TOPLEFT", p, "TOPLEFT", 364, -602)
  -- Le geste le plus courant est en haut, juste à côté du titre.
  f.haut = f.Bloc(900, 60, "TOPLEFT", 630, -108, { dx = 40, delai = .05 })
  f.tout = B.Bouton(f.haut, 280, 56, "Tout ramasser", function()
    if tout then arrete() return end
    sautes, total_, pris_, fini_ = {}, 0, 0, nil if C_Mail.SetOpeningAll then C_Mail.SetOpeningAll(true) end
    tout = C_Timer.NewTicker(.18, B.Garde("tout ramasser", pas)) maj()
  end, true) f.tout:SetPoint("LEFT") f.tout.t:SetFont(B.POLICE, 21, "")
  f.gain = B.Texte(f.haut, 20, "LEFT") f.gain:SetPoint("LEFT", f.tout, "RIGHT", 26, 0)
  -- Écrire
  local w = f.Bloc(1130, 660, "TOPLEFT", 122, -250, { dx = -40, duree = .4, prof = -5 })
  f.plume = w
  f.a = B.Champ(w, 520, "Destinataire", 77) f.a:SetPoint("TOPLEFT") f.a:SetFont(B.POLICE, 24, "") f.a:SetHeight(40)
  -- Destinataires à un clic : derniers utilisés, tes personnages, amis et guilde connectés. Ce qu'on tape les filtre, Entrée prend le premier.
  local noms = B.Destinataires(w, f.a, 520) noms:SetPoint("TOPLEFT", 0, -48)
  f.noms = noms
  f.suj = B.Champ(w, 520, "Objet", 64) f.suj:SetPoint("TOPLEFT", 0, -92) f.suj:SetHeight(34)
  f.mot = B.Champ(w, 520, "Ta lettre", 500, 300) f.mot:SetPoint("TOPLEFT", 0, -148)
  noms.apres = function() f.suj:SetFocus() end
  local suivant = { [f.a] = f.suj, [f.suj] = f.mot, [f.mot] = f.a }
  for a, b in pairs(suivant) do a:SetScript("OnTabPressed", function() b:SetFocus() end) end
  f.a:SetScript("OnEnterPressed", function() noms.Premier() f.suj:SetFocus() end) f.suj:SetScript("OnEnterPressed", function() f.mot:SetFocus() end)
  local tj = B.Texte(w, 19, "LEFT") tj:SetPoint("TOPLEFT", 610, -8) tj:SetText("Pièces jointes") tj:SetTextColor(G[1], G[2], G[3])
  local ta = B.Texte(w, 16, "LEFT") ta:SetPoint("TOPLEFT", 610, -34) ta:SetText("Clic droit dans un sac, ou glisse un objet ici.") ta:SetTextColor(.78, .85, .89)
  f.joint = {}
  for k = 1, ENVOI do
    local c = piece(w, 66)
    c:SetPoint("TOPLEFT", 610 + ((k - 1) % 6) * 76, -70 - math.floor((k - 1) / 6) * 76)
    c:SetScript("OnClick", function(_, b) ClickSendMailItemButton(k, b == "RightButton") f.Rafraichit() end)
    c:SetScript("OnReceiveDrag", function() ClickSendMailItemButton(k) f.Rafraichit() end)
    c.bulle = function() if HasSendMailItem(k) then GameTooltip:SetOwner(c, "ANCHOR_RIGHT") GameTooltip:SetSendMailItem(k) GameTooltip:Show() end end
    f.joint[k] = c
  end
  f.sorte = B.Segments(w, { "Offrir de l'or", "Contre remboursement" }, function() end, 18) f.sorte:SetPoint("TOPLEFT", 610, -250) f.sorte.Va(1, true)
  f.pieces_ = {}
  for k, n in ipairs({ "or", "argent", "cuivre" }) do local e = B.Champ(w, 100, n, k == 1 and 5 or 2) e:SetNumeric(true) e:SetPoint("TOPLEFT", 610 + (k - 1) * 120, -304) f.pieces_[k] = e end
  f.port = B.Texte(w, 18, "LEFT") f.port:SetPoint("TOPLEFT", 610, -362)
  f.avis = B.Texte(w, 18, "LEFT") f.avis:SetPoint("TOPLEFT", 236, -504) f.avis:SetTextColor(1, .6, .55)
  local function vide() f.a:SetText("") f.suj:SetText("") f.mot:SetText("") for _, e in ipairs(f.pieces_) do e:SetText("") end f.avis:SetText("") end
  f.envoyer = B.Bouton(w, 210, 46, "Envoyer", function()
    local a, s = strtrim(f.a:GetText() or ""), strtrim(f.suj:GetText() or "")
    local n = (tonumber(f.pieces_[1]:GetText()) or 0) * 10000 + (tonumber(f.pieces_[2]:GetText()) or 0) * 100 + (tonumber(f.pieces_[3]:GetText()) or 0)
    local cr, joint = f.sorte.choisi == 2 and n > 0, false
    for k = 1, ENVOI do if HasSendMailItem(k) then joint = true if s == "" then s = GetSendMailItem(k) or "" end end end
    if s == "" and n > 0 then s = "Or" end
    if a == "" then f.avis:SetText("Il manque le destinataire.") f.a:SetFocus() return end
    if s == "" then f.avis:SetText("Il manque l'objet.") f.suj:SetFocus() return end
    if cr and not joint then f.avis:SetText("Un contre-remboursement demande une pièce jointe.") return end
    if not cr and n + GetSendMailPrice() > GetMoney() then f.avis:SetText("Tu n'as pas assez d'or.") return end
    f.avis:SetText("")
    SetSendMailCOD(0) SetSendMailMoney(0)
    if cr then SetSendMailCOD(n) elseif n > 0 then SetSendMailMoney(n) end
    noms.Retient(a)
    SendMail(a, s, f.mot:GetText() or "")
  end, true) f.envoyer:SetPoint("TOPLEFT", 0, -488)
  -- La lettre part : une lame de lumière l'emporte vers le haut.
  local jet = B.Lumiere(w, "rayon", 500, 900, G, 1, "OVERLAY", 5) jet:SetAlpha(0)
  local function parti() B.Tween(w, "m_p", 0, 1, .8, function(_, v) jet:SetPoint("CENTER", w, "TOPLEFT", -100 + 1100 * v, -300 + 200 * v) jet:SetAlpha(math.sin(v * math.pi) * .8) end, 0, B.Douce) end
  B.Relais(f, { cadre = function() return MailFrame end, tsm = "MAILING", ferme = CloseMail })
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "MAIL_OPEN_ALL_CANCELED" }) do e:RegisterEvent(n) end
  e:SetScript("OnEvent", B.Garde("courrier", function(_, n, id)
    if n == "MAIL_SHOW" then CheckInbox() f.Ouvre() OpenAllBags()
    elseif n == "MAIL_CLOSED" then f.Finit()
    elseif n == "MAIL_SEND_SUCCESS" then
      parti() vide() f.avis:SetText("|cff9fe8b0Lettre envoyée.|r") f.Rafraichit()
      -- La fenêtre du jeu, invisible, reprend le clavier après un envoi : on le lui retire.
      C_Timer.After(0, function() if SendMailNameEditBox then SendMailNameEditBox:ClearFocus() end end)
    elseif n == "MAIL_FAILED" then if id then sautes[id] = true end if f.segments.choisi == 2 then f.avis:SetText("La lettre n'est pas partie.") end
    else arrete() end
  end))
end)

-- Banque : le banquier, et son coffre qui s'ouvre en deux.
B.ModuleFenetre("banque", function()
  local f, quoi, filtre, cases, bandes, fermee = nil, Enum.BankType.Character, "", {}, {}, true
  local FAMILLES, COL, PAS = { "Équipement", "Consommables", "Quête", "Matériaux", "Divers", "Gris" }, 12, 58
  local function famille(o)
    if o.quality == 0 then return 6 end
    local _, _, _, _, _, c = C_Item.GetItemInfoInstant(o.itemID)
    return (c == 2 or c == 4) and 1 or c == 0 and 2 or c == 12 and 3 or (c == 3 or c == 5 or c == 7 or c == 9) and 4 or 5
  end
  local function case(n)
    local b = cases[n]
    if b then return b end
    b = CreateFrame("Button", nil, f.zone.c)
    b:SetSize(58, 58)
    b.c = B.Case(b, 50) b.c:SetPoint("CENTER") b.c.fond:SetVertexColor(.09, .14, .17, .95) b.c.g:SetTexture(nil) b.c.calme = .34
    b.trait = B.Bord(b.c, 8, 1, .93, .8, 1) b.trait:SetAlpha(0)
    b.halo = B.Lumiere(b, "lueur", 110, 110, B.OR, 1, "BACKGROUND") b.halo:SetPoint("CENTER") b.halo:SetAlpha(0)
    b.l = B.Texte(b.c, 17, "CENTER", "SemiBold") b.l:SetPoint("CENTER") b.l:SetTextColor(.82, .88, .91)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp") b:RegisterForDrag("LeftButton")
    local function leve(_, v) b.c:SetScale(1 + .13 * v) b.halo:SetAlpha(.5 * math.max(0, v)) b.trait:SetAlpha(math.max(0, math.min(1, v))) b.c.Eveil(v) end
    b:SetScript("OnEnter", function() B.Ressort(b.c, "m_z", 1, leve, 420, 20) B.Jumeaux(b.o and b.o.itemID) if b.o then B.BulleAGauche(b, f.ecrin) GameTooltip:SetBagItem(b.sac, b.i) GameTooltip:Show() end end)
    b:SetScript("OnLeave", function() B.Ressort(b.c, "m_z", 0, leve, 300, 26) B.Jumeaux() GameTooltip:Hide() end)
    local function saisit() C_Container.PickupContainerItem(b.sac, b.i) end
    b:SetScript("OnClick", function(_, s)
      if b.o and HandleModifiedItemClick(C_Container.GetContainerItemLink(b.sac, b.i)) then return end
      if s == "RightButton" then if b.o then B.Vol(b.o.iconFileID, b.c) C_Container.UseContainerItem(b.sac, b.i) end else saisit() end
    end)
    b:SetScript("OnDragStart", saisit) b:SetScript("OnReceiveDrag", saisit)
    b:SetScript("OnMouseWheel", function(_, s) f.zone:GetScript("OnMouseWheel")(f.zone, s) end)
    cases[n] = b
    return b
  end
  B.Jumeau(function(id) for _, b in ipairs(cases) do if b:IsShown() and not b:IsMouseOver() then local v = id and b.o and b.o.itemID == id b.halo:SetAlpha(v and .8 or 0) b.trait:SetAlpha(v and 1 or 0) b.c.Eveil(v and 1 or 0) end end end)
  local avant
  local function maj(_, neuf)
    local vus = {}
    f.titre:SetText(quoi == Enum.BankType.Account and "Banque du compte" or "Banque")
    local rangees, libres, total, vide = {}, 0, 0, nil
    for i = 1, #FAMILLES do rangees[i] = {} end
    for _, s in ipairs(C_Bank.FetchPurchasedBankTabIDs(quoi) or {}) do
      for i = 1, C_Container.GetContainerNumSlots(s) do
        local o = C_Container.GetContainerItemInfo(s, i)
        total = total + 1
        if o then local r = rangees[famille(o)] r[#r + 1] = { s, i, o } else libres = libres + 1 vide = vide or { s, i } end
      end
    end
    -- Coffre bien rempli : les cases se resserrent pour que tout tienne sous les yeux, puis la page défile.
    local ech = 1
    for _, e in ipairs({ 1, .92, .85, .78 }) do
      ech, PAS, COL = e, 58 * e, math.floor(700 / (58 * e))
      local tient = vide and PAS or 0
      for _, r in ipairs(rangees) do if #r > 0 then tient = tient + 46 + math.ceil(#r / COL) * PAS end end
      if tient <= 610 then break end
    end
    local y, n, rang = 0, 0, 0
    local function pose(x, k, haut, l)
      n = n + 1
      local b = case(n)
      b.sac, b.i, b.o = x[1], x[2], x[3]
      local px, py = ((k - 1) % COL) * PAS, -haut - math.floor((k - 1) / COL) * PAS
      b:SetScale(ech) b:SetPoint("TOPLEFT", px / ech, py / ech) b:Show()
      -- Ce qui vient d'arriver s'allume à sa place.
      local cle, id = x[1] * 1000 + x[2], x[3] and x[3].itemID or 0
      vus[cle] = id
      if not neuf and avant and id ~= 0 and avant[cle] ~= nil and avant[cle] ~= id then B.Tween(b, "m_n", 1, 0, .5, function(_, v) b.halo:SetAlpha(v) end) end
      if x[3] then b.c.Met(x[3].iconFileID, x[3].quality, x[3].stackCount) b.c.eteint = x[3].isLocked b.c.Eveil(b:IsMouseOver() and 1 or 0) b.l:SetText("") else b.c.Met(nil) b.l:SetText(libres .. "\nlibres") end
      local v = (filtre == "" or x[3] and (x[3].itemName or ""):lower():find(filtre, 1, true)) and 1 or .13
      -- À l'ouverture, les objets apparaissent depuis la fente du coffre, vers les bords.
      if neuf then local d = math.abs((k - 1) % COL - (COL - 1) / 2) b:SetAlpha(0) B.Tween(b, "m_e", 0, 1, .2, function(_, e) b:SetAlpha(e * v) b.c:SetPoint("CENTER", ((COL - 1) / 2 - (k - 1) % COL) * 14 * (1 - e), 0) end,  d * .012) else b:SetAlpha(v) end
    end
    for i, r in ipairs(rangees) do
      local t = bandes[i]
      if not t then t = B.Texte(f.zone.c, 17, "LEFT") bandes[i] = t end
      t:SetShown(#r > 0)
      if #r > 0 then
        table.sort(r, function(a, b) local p, q = a[3].quality or 1, b[3].quality or 1 if p ~= q then return p > q end p, q = a[3].itemName or "", b[3].itemName or "" if p ~= q then return p < q end return a[1] * 1000 + a[2] < b[1] * 1000 + b[2] end)
        t:SetPoint("TOPLEFT", 4, -y) t:SetText(FAMILLES[i] .. "   |cff8fa0aa" .. #r .. "|r")
        y = y + 28
        for k, x in ipairs(r) do pose(x, k, y, rang) end
        y = y + math.ceil(#r / COL) * PAS + 18
        rang = rang + 1
      end
    end
    if vide then pose({ vide[1], vide[2] }, 1, y, rang) y = y + PAS end
    for k = n + 1, #cases do cases[k]:Hide() end
    avant = vus
    f.zone.Hauteur(y)
    f.vide:SetShown(total == 0) f.vide:SetText(C_Bank.CanViewBank(quoi) and "Aucun emplacement ici pour l'instant." or "Cette banque n'est pas accessible ici.")
    f.place:SetText(libres .. (libres > 1 and " places libres sur " or " place libre sur ") .. total) f.jauge:SetMinMaxValues(0, math.max(1, total)) B.Tween(f.jauge, "m_v", neuf and 0 or f.jauge.m_v or 0, total - libres, .7, function(_, v) f.jauge:SetValue(v) end)
    local suite = C_Bank.FetchNextPurchasableBankTabData(quoi)
    f.achat:SetText(suite and "Emplacement suivant : " .. B.Argent(suite.tabCost) or "") f.acheter:SetShown(suite ~= nil)
    local dep = C_Bank.DoesBankTypeSupportAutoDeposit(quoi) f.depot:SetShown(dep or false)
    f.or_:SetText(C_Bank.DoesBankTypeSupportMoneyTransfer(quoi) and "En banque   " .. B.Argent(C_Bank.FetchDepositedMoney(quoi)) or "")
    -- Le clic droit du jeu vise toujours la banque du personnage.
    f.aide:SetShown(quoi == Enum.BankType.Account)
  end
  f = B.Fen({ cle = "banque", titre = "Banque", scene = "cote", maj = B.Garde("banque", maj), evs = { "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "PLAYERBANKSLOTS_CHANGED", "BANK_TABS_CHANGED", "PLAYER_MONEY", "ACCOUNT_MONEY", "GET_ITEM_INFO_RECEIVED" },
    ouvre = function() f.hote.Montre() f.hote.Tourne() f.socle.Nait() f.Coffre() end, ferme = function() f.Quitte() end })
  B.Hote(f)
  -- Un écrin de velours cerclé de laiton : les objets se posent dedans.
  local ec = f.Bloc(780, 776, "TOPLEFT", 560, -138, { duree = .3, prof = -5 })
  B.Ombre(ec, .9) f.ecrin = ec
  ec.i = ec:CreateTexture(nil, "BACKGROUND", nil, 0) ec.i:SetTexture(B.IMG .. "ecrin") ec.i:SetAllPoints()
  local v = f.Bloc(720, 760, "TOPLEFT", 592, -170, { duree = .3, prof = -5 })
  f.types = B.Segments(v, { "Personnage", "Compte" }, function(i) quoi = i == 2 and Enum.BankType.Account or Enum.BankType.Character f.Coffre() maj(nil, true) f.zone.Haut() end, 19) f.types:SetPoint("TOPLEFT", 4, 0) f.types.Va(1, true)
  B.Recherche(v, 230, function(t) filtre = t f.Rafraichit() end):SetPoint("TOPLEFT", 460, 0)
  f.jauge = B.BarreRonde(v, B.OR, nil, 30) f.jauge:SetSize(200, 8) f.jauge:SetPoint("TOPLEFT", 4, -54)
  f.place = B.Texte(v, 17, "LEFT") f.place:SetPoint("LEFT", f.jauge, "RIGHT", 14, 0) f.place:SetTextColor(.82, .88, .91)
  f.or_ = B.Texte(v, 18, "RIGHT") f.or_:SetPoint("TOPRIGHT", -30, -48)
  f.aide = B.Texte(f, 16, "LEFT") f.aide:SetPoint("TOPLEFT", 1080, -896) f.aide:SetText("Pour déposer ici : glisse l'objet sur la case +.") f.aide:SetTextColor(.82, .88, .91) f.aide:Hide()
  f.zone = B.Zone(v, 710, 610) f.zone:SetPoint("TOPLEFT", 0, -84)
  f.vide = B.Texte(v, 26, "LEFT", "Light") f.vide:SetPoint("TOPLEFT", 6, -120) f.vide:SetTextColor(.82, .88, .91)
  local bas = f.Bloc(720, 44, "TOPLEFT", 594, -936, { dy = -24, delai = .2 })
  f.depot = B.Bouton(bas, 230, 42, "Déposer les matériaux", function() C_Bank.AutoDepositItemsIntoBank(quoi) end, true) f.depot:SetPoint("LEFT")
  local trier = B.Bouton(bas, 110, 42, "Ranger", function() if quoi == Enum.BankType.Account then C_Container.SortAccountBankBags() else C_Container.SortBankBags() end end) trier:SetPoint("LEFT", 242, 0)
  f.achat = B.Texte(bas, 17, "RIGHT") f.achat:SetPoint("RIGHT", -150, 0) f.achat:SetTextColor(.82, .88, .91)
  -- Acheter un emplacement est réservé au jeu : on passe par sa fenêtre.
  f.acheter = B.Bouton(bas, 120, 42, "Acheter", function() f.versJeu:GetScript("OnClick")(f.versJeu) end) f.acheter:SetPoint("RIGHT", -16, 0)
  -- Les deux battants : une fente de lumière au centre, qui s'écarte et s'éteint.
  local fente = { B.Lumiere(v, "rayon", 520, 1000, B.OR, 1, "OVERLAY", 5), B.Lumiere(v, "rayon", 520, 1000, B.OR, 1, "OVERLAY", 5) }
  for _, t in ipairs(fente) do t:SetAlpha(0) end
  function f.Coffre()
    if not B.db.anims then return end
    B.Tween(v, "m_c", 0, 1, .95, function(_, x) for k, t in ipairs(fente) do t:SetPoint("CENTER", v, "CENTER", (k == 1 and -1 or 1) * 430 * x, 0) t:SetAlpha(.75 * (1 - x) ^ 1.4) end end, .06)
  end
  B.Relais(f, { cadre = function() return BankFrame end, ferme = function() C_Bank.CloseBankFrame() end })
  local e = CreateFrame("Frame")
  e:RegisterEvent("BANKFRAME_OPENED") e:RegisterEvent("BANKFRAME_CLOSED")
  e:SetScript("OnEvent", B.Garde("banque", function(_, n)
    if n == "BANKFRAME_OPENED" then
      quoi = C_Bank.CanViewBank(Enum.BankType.Character) and Enum.BankType.Character or Enum.BankType.Account
      f.types.Va(quoi == Enum.BankType.Account and 2 or 1, true) f.Ouvre() OpenAllBags()
    else f.Finit() end
  end))
end)
