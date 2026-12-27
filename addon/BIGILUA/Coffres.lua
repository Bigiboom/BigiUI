local _, B = ...
-- Courrier et banque. Les sacs restent ouverts à droite : tout passe de l'un à l'autre.
local function jours(n) if not n then return "" end if n < 1 then return "|cffff8a80< 1 j|r" end return math.floor(n) .. " j" end

-- Rangée de noms sous un champ. Les derniers destinataires restent dans la sauvegarde locale de l'addon.
function B.Destinataires(p, champ, l)
  local s = CreateFrame("Frame", nil, p) s:SetSize(l, 30)
  local moi, royaume = B.NomComplet(), GetRealmName and GetRealmName() or ""
  B.db.persos, B.db.destinataires = B.db.persos or {}, B.db.destinataires or {}
  -- Une entrée au prénom seul ne désigne aucun destinataire quand le personnage a un nom de famille.
  if moi ~= UnitName("player") then B.db.persos[UnitName("player") .. "|" .. royaume] = nil end
  B.db.persos[moi .. "|" .. royaume] = select(2, UnitClass("player"))
  local bs, liste = {}, {}
  local function tous()
    local t, vus = {}, { [moi] = true }
    local function a(nom, code) if nom and B.Connu(nom) then nom = Ambiguate(nom, "none") if not vus[nom] then vus[nom] = true t[#t + 1] = { nom, code } end end end
    for _, n in ipairs(B.db.destinataires) do a(n[1], n[2]) end
    for k, c in pairs(B.db.persos) do local n, q = k:match("^(.-)|(.*)$") if q == royaume then a(n, c) end end
    -- Les personnages déjà lus par BigiTools (« Prénom-Nom »), même s'ils ne se sont pas encore connectés avec cette interface.
    if royaume == "" and type(BigiToolsDB) == "table" and type(BigiToolsDB.chars) == "table" then
      for k, c in pairs(BigiToolsDB.chars) do if type(c) == "table" and type(k) == "string" then a((k:gsub("%-", " ", 1)), c.classFile) end end
    end
    for i = 1, C_FriendList.GetNumFriends() or 0 do local x = C_FriendList.GetFriendInfoByIndex(i) if x and x.connected then a(x.name) end end
    local id = C_Club.GetGuildClubId()
    if id and not (C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then for _, m in ipairs(C_Club.GetClubMembers(id) or {}) do local x = C_Club.GetMemberInfo(id, m) if x and x.presence == Enum.ClubMemberPresence.Online then local c = x.classID and C_CreatureInfo.GetClassInfo(x.classID) a(x.name, c and c.classFile) end end end
    return t
  end
  local source = {}
  local function pose()
    local brut = strtrim(champ:GetText() or "")
    local q, x, n = B.Pli(brut), 0, 0
    liste = {}
    for _, d in ipairs(source) do
      if d[1]:lower() ~= brut:lower() and B.Pli(d[1]):sub(1, #q) == q then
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
  -- Tab complète avec la première suggestion. Un nom déjà connu reste tel quel : Bob ne devient jamais Bobby.
  function s.Complete()
    local q = strtrim(champ:GetText() or "")
    if q == "" or not liste[1] then return end
    for _, d in ipairs(source) do if d[1]:lower() == q:lower() then return end end
    champ:SetText(liste[1][1]) return true
  end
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
  local f, choisi, tout, sautes, sur, ouverte, parti_ = nil, nil, nil, {}, nil, nil, nil
  local muettes = 0 -- lettres restées sans réponse du jeu : une confirmation tardive peut être la leur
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
  -- Une lettre se reconnaît à son contenu, jamais à son rang seul : une arrivée ou un départ décale toute la liste.
  -- Jumelles (même expéditeur, même objet, même âge) : leur ordre entre elles ne change pas tant que leur nombre est le même.
  local function jumelles(o, l)
    local t = {}
    for k, d in ipairs(l) do if d.de == o.de and d.objet == o.objet and math.abs((d.reste or 0) - (o.reste or 0)) < .1 then t[#t + 1] = k end end
    return t
  end
  local function repere(i, l)
    local d, t = l[i], jumelles(l[i], l)
    for k, j in ipairs(t) do if j == i then return { de = d.de, objet = d.objet, reste = d.reste, k = k, n = #t } end end
  end
  local function reperes(l) for i, d in ipairs(l) do d.repere = repere(i, l) end return l end
  -- Nombre de jumelles différent : impossible de dire laquelle est partie ou arrivée, aucune n'est rendue.
  local function retrouve(o, l)
    local t = o and jumelles(o, l)
    return t and #t == o.n and t[o.k] or nil
  end
  -- Ce qu'une confirmation engage : sommes et pièces jointes. Une autre lettre, même jumelle, demande une nouvelle confirmation.
  local gage
  local function contenu(i, d)
    local t = { d.cr, d.argent, d.nb }
    for k = 1, NB do if HasInboxItem(i, k) then local nom, id, _, nb = GetInboxItem(i, k) t[#t + 1] = k .. ":" .. tostring(id or nom) .. ":" .. tostring(nb) end end
    return table.concat(t, "|")
  end
  local function choisit(i)
    local l = lettres()
    local d = i and l[i]
    choisi, sur, ouverte, f.page.i = d and i or nil, nil, d and repere(i, l) or nil, d and i or nil
  end
  -- Rang actuel de la lettre ouverte. Rien si elle est partie, ou si le nombre de lettres identiques a changé : le doute ferme la page.
  local function ici()
    if not ouverte then return end
    local l = lettres()
    local i = retrouve(ouverte, l)
    if not i then choisit() return end
    -- Le temps restant baisse pour toutes les lettres : il est suivi, sinon une jumelle plus récente finirait par sembler la plus proche.
    ouverte.reste, choisi, f.page.i = l[i].reste, i, i
    return i
  end
  local function montre(i, neuf)
    local d = i and lettres()[i]
    f.Montre(f.page, d ~= nil)
    if not d then return end
    if sur and gage ~= contenu(i, d) then sur = nil end
    f.objet:SetText(d.objet) f.de:SetText(d.de .. (d.retour and "   |cff6b5a50retournée|r" or "")) f.reste:SetText(jours(d.reste))
    -- Lire le texte marque la lettre comme lue : seulement quand on l'ouvre.
    if neuf then
      local corps = GetInboxText(i)
      f.corps:SetText(corps or "") f.zone.Hauteur((f.corps:GetStringHeight() or 0) + 10) f.zone.Haut()
      -- Ouverture : la hauteur visible de la lettre augmente, suivie par un trait lumineux.
      B.Tween(f.pli, "m_o", 0, 1, .7, function(_, v) f.pli:SetHeight(math.max(1, 652 * v)) f.gestes:SetAlpha(math.min(1, .3 + v * 2)) f.fil:SetAlpha(math.sin(math.min(1, v) * math.pi)) end)
    end
    local n, reste_ = 0, 0
    -- Positions figées pendant le ramassage, pour éviter un clic sur le mauvais objet.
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
        c.k = k c.c.Met(image, q, nb) B.MarqueObjet(c.c, B.Usage(GetInboxItemLink and GetInboxItemLink(i, k))) c.nom, c.image = nom, image
        c:SetPoint("TOPLEFT", (n % 8) * 72, -math.floor(n / 8) * 64) c:Show()
        n = n + 1
      end
    end
    f.somme:SetText(d.cr > 0 and "|cffff8a80À payer|r   " .. B.Argent(d.cr) or d.argent > 0 and B.Argent(d.argent) or "")
    f.prendre:SetShown(n > 0 or d.argent > 0)
    f.prendre.t:SetText(sur == "paye" and "Confirmer : payer" or d.cr > 0 and "Payer et prendre" or "Prendre cette lettre")
    f.prendre.eteint = d.cr > GetMoney() f.prendre.Peint()
    f.repondre.eteint = not d.repond f.repondre.Peint()
    f.jeter.t:SetText(sur == "jette" and "Confirmer" or InboxItemCanDelete(i) and "Supprimer" or "Renvoyer")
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
    local la = ici()
    reperes(l) f.liste.Donne(l, neuf)
    f.page:SetShown(not ecrire)
    montre(not ecrire and la or nil)
    if ecrire then envoi() if neuf then f.noms.Maj() if (f.a:GetText() or "") == "" then f.a:SetFocus() end end end
    local a, objets, or_, sommes = 0, 0, 0, 0
    for _, d in ipairs(l) do if d.cr == 0 and not d.mj and (d.argent > 0 or d.nb > 0) then a, objets, or_, sommes = a + 1, objets + d.nb, or_ + d.argent, sommes + (d.argent > 0 and 1 or 0) end end
    -- L'avancement ne compte que ce que le serveur a vraiment confirmé.
    if tout then total_ = math.max(total_, objets + sommes) pris_ = total_ - objets - sommes end
    f.Montre(f.haut, not ecrire) f.haut:SetShown(not ecrire)
    local places = C_Container.CalculateTotalNumberOfFreeBagSlots()
    f.gain:SetText(tout and pris_ .. " sur " .. total_ .. (total_ > 1 and " récupérés" or " récupéré") or fini_ and fini_ or a > 0 and (objets > 0 and objets .. (objets > 1 and " objets" or " objet") or "") .. (or_ > 0 and (objets > 0 and "   " or "") .. B.Argent(or_) or "") .. (objets > places and "   |cffff8a80" .. places .. (places > 1 and " places" or " place") .. " dans les sacs|r" or "") or "")
    f.tout.t:SetText(tout and "Arrêter" or a > 0 and "Tout ramasser" or "Rien à ramasser")
    f.tout.eteint = not tout and a == 0 f.tout.Peint()
  end
  -- Tout ramasser : une prise à la fois, au rythme du serveur. Les contre-remboursements et les lettres de MJ ne sont jamais touchés.
  local function arrete() if tout then tout:Cancel() tout = nil fini_ = pris_ > 0 and (pris_ > 1 and pris_ .. " récupérés" or "1 récupéré") or nil C_Timer.After(1.6, function() fini_ = nil f.Rafraichit() end) if C_Mail.SetOpeningAll then C_Mail.SetOpeningAll(false) end f.Rafraichit() end end
  -- Le serveur refuse parfois une prise sans dire laquelle : après cinq essais, elle est laissée de côté.
  local essais = {}
  local function tente(...) local c = table.concat({ (GetInboxNumItems()), ... }, ":") essais[c] = (essais[c] or 0) + 1 return essais[c] <= 5 end
  local function pas()
    if not f.session then arrete() return end
    -- Sacs pleins : l'or se ramasse quand même.
    local place = C_Container.CalculateTotalNumberOfFreeBagSlots() > 0
    if parti_ or C_Mail.IsCommandPending() then return end
    for i, d in ipairs(lettres()) do
      if d.cr == 0 and not d.mj then
        if d.argent > 0 and tente(i, "or", d.argent) then TakeInboxMoney(i) return end
        for k = place and NB or 0, 1, -1 do
          if HasInboxItem(i, k) then
            local _, id, image = GetInboxItem(i, k)
            if not sautes[id or 0] and tente(i, k, id or 0) then local de = f.page.i == i and f.pieces[k]:IsShown() and f.pieces[k] if not de then for _, r in ipairs(f.liste.rangs) do if r:IsShown() and r.donnee and r.donnee.i == i then de = r.c or r end end end B.Vol(image, de or f.liste.rangs[1]) TakeInboxItem(i, k) return end
          end
        end
      end
    end
    arrete()
  end
  -- Le jeu ne traite qu'une demande de courrier à la fois : une lettre en route passe d'abord.
  local function occupe() if parti_ or C_Mail.IsCommandPending() then f.gain:SetText(parti_ and "La lettre envoyée attend encore la réponse du jeu." or "Le jeu termine la demande précédente.") return true end end
  local arme_ -- chaque demande de confirmation a son propre délai
  local function prend()
    if occupe() then return end
    local i = ici()
    local d = i and lettres()[i]
    if not d then return end
    if sur and gage ~= contenu(i, d) then sur = nil end
    if d.cr > 0 and sur ~= "paye" then sur, gage = "paye", contenu(i, d) B.Arme() montre(i) local jeton = {} arme_ = jeton C_Timer.After(4, function() if arme_ == jeton and sur == "paye" then sur = nil f.Rafraichit() end end) return end
    if d.cr > 0 and B.Double() then return end
    sur = nil
    for k = 1, NB do if HasInboxItem(i, k) then local _, _, image = GetInboxItem(i, k) B.Vol(image, f.pieces[k], (k - 1) * .05) end end
    if d.cr > 0 then for k = 1, NB do if HasInboxItem(i, k) then TakeInboxItem(i, k) return end end else AutoLootMailItem(i) end
  end
  f = B.Fen({ cle = "courrier", titre = "Courrier", scene = "cote", maj = B.Garde("courrier", maj), evs = { "MAIL_INBOX_UPDATE", "MAIL_SEND_INFO_UPDATE", "PLAYER_MONEY", "BAG_UPDATE_DELAYED" },
    ouvre = function() choisit() sautes = {} f.segments.Va(1, true) f.page.vu, f.page.but = 0, false end,
    ferme = function() arrete() if not f.cede then SetSendMailShowing(false) end f.Quitte() end })
  local bs = f.Bloc(400, 40, "TOPLEFT", 122, -182, { dx = -50, delai = .06 })
  f.segments = B.Segments(bs, { "Reçu", "Écrire" }, function() maj(nil, true) end, 19) f.segments:SetPoint("LEFT") f.segments.Va(1, true)
  f.boite = f.Bloc(470, 640, "TOPLEFT", 118, -246, { duree = .3 })
  f.liste = B.Liste(f.boite, 470, 640, 60, function(r)
    B.Ligne(r, 60)
    r.pli = B.Lumiere(r, "point", 26, 26, G, 1, "OVERLAY") r.pli:SetPoint("TOPRIGHT", -8, -8)
    r.s:SetSize(r.large - 172, 18)
    r.j = B.Texte(r, 15, "RIGHT") r.j:SetPoint("BOTTOMRIGHT", -16, 10) r.j:SetTextColor(.78, .85, .89)
    r:SetScript("OnClick", function(_, b) local v = r.donnee
      if not v then return end
      -- La liste a pu bouger depuis le dernier affichage : le clic vise la lettre lue, pas son rang.
      local i = retrouve(v.repere, lettres())
      if not i then f.Rafraichit() return end
      choisit(i) montre(i, true) if b == "RightButton" then prend() end f.liste.Donne(reperes(lettres()))
    end)
  end, function(r, d)
    r.c.Met(d.icone, nil, d.nb) r.t:SetText(d.de) r.s:SetText(d.objet) r.j:SetText(jours(d.reste))
    if d.lu and d.i ~= choisi then r.s:SetTextColor(.64, .7, .74) else r.s:SetTextColor(.82, .88, .91) end
    local k = (d.lu and d.i ~= choisi) and .82 or 1 r.t:SetTextColor(k, k, k)
    r.pli:SetAlpha(d.lu and 0 or 1)
    if d.i == choisi then r.fond:SetVertexColor(G[1], G[2], G[3], .34) else r.fond:SetVertexColor(.03, .045, .06, .8) end
  end, 1, 6, "droit")
  f.liste:SetPoint("TOPLEFT")
  f.vide = B.Texte(f, 30, "LEFT", "Light") f.vide:SetPoint("TOPLEFT", 122, -290) f.vide:SetText("Aucune lettre.") f.vide:SetTextColor(.82, .88, .91)
  local p = f.Bloc(660, 660, "TOPLEFT", 630, -230, { dx = 40, delai = .1 })
  f.page = p
  -- Lettre : texture de papier et texte sombre.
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
    c.bulle = function() local i = ici() if i then GameTooltip:SetOwner(c, "ANCHOR_RIGHT") GameTooltip:SetInboxItem(i, c.k) GameTooltip:Show() end end
    c:SetScript("OnClick", function() local i = ici() local d = i and lettres()[i] if d and d.cr > 0 then prend() elseif d and c.image and not occupe() then B.Vol(c.image, c) TakeInboxItem(i, c.k) end end)
    f.pieces[k] = c
  end
  -- Boutons hors de la zone découpée : utilisables dès l'ouverture.
  f.gestes = CreateFrame("Frame", nil, p) f.gestes:SetAllPoints(p)
  f.somme = B.Texte(f.gestes, 21, "LEFT", "SemiBold") f.somme:SetPoint("TOPRIGHT", p, "TOPRIGHT", -12, -612) f.somme:SetJustifyH("RIGHT")
  f.prendre = B.Bouton(f.gestes, 200, 42, "Prendre cette lettre", prend, true) f.prendre:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -602)
  f.repondre = B.Bouton(f.gestes, 140, 42, "Répondre", function() if parti_ then f.segments.Va(2) f.avis:SetText("La lettre précédente attend encore la réponse du jeu.") return end local i = ici() local d = i and lettres()[i] if not d then return end
    -- Une réponse part d'une feuille vide : ni le texte, ni l'or, ni les objets prévus pour quelqu'un d'autre.
    for k = 1, ENVOI do if HasSendMailItem(k) then ClickSendMailItemButton(k, true) end end
    f.Vide_() f.segments.Va(2) f.a:SetText(d.de) f.suj:SetText("RE : " .. d.objet) f.mot:SetFocus() end) f.repondre:SetPoint("TOPLEFT", p, "TOPLEFT", 212, -602)
  f.jeter = B.Bouton(f.gestes, 140, 42, "Supprimer", function()
    if occupe() then return end
    local i = ici() local d = i and lettres()[i]
    if not d then return end
    -- Une lettre qui contient encore quelque chose demande un second clic.
    if sur and gage ~= contenu(i, d) then sur = nil end
    if (d.nb > 0 or d.argent > 0) and sur ~= "jette" then sur, gage = "jette", contenu(i, d) B.Arme() montre(i) local jeton = {} arme_ = jeton C_Timer.After(4, function() if arme_ == jeton and sur == "jette" then sur = nil f.Rafraichit() end end) return end
    if sur == "jette" and B.Double() then return end
    choisit()
    if InboxItemCanDelete(i) then DeleteInboxItem(i) else ReturnInboxItem(i) end
  end) f.jeter:SetPoint("TOPLEFT", p, "TOPLEFT", 364, -602)
  -- Action principale à côté du titre.
  f.haut = f.Bloc(900, 60, "TOPLEFT", 630, -108, { dx = 40, delai = .05 })
  f.tout = B.Bouton(f.haut, 280, 56, "Tout ramasser", function()
    if tout then arrete() return end
    sautes, essais, total_, pris_, fini_ = {}, {}, 0, 0, nil if C_Mail.SetOpeningAll then C_Mail.SetOpeningAll(true) end
    tout = C_Timer.NewTicker(.18, B.Garde("tout ramasser", pas)) maj()
  end, true) f.tout:SetPoint("LEFT") f.tout.t:SetFont(B.POLICE, 21, "")
  f.gain = B.Texte(f.haut, 20, "LEFT") f.gain:SetPoint("LEFT", f.tout, "RIGHT", 26, 0)
  -- Écrire
  local w = f.Bloc(1130, 660, "TOPLEFT", 122, -250, { dx = -40, duree = .4 })
  f.plume = w
  f.a = B.Champ(w, 520, "Destinataire", 77) f.a:SetPoint("TOPLEFT") f.a:SetFont(B.POLICE, 24, "") f.a:SetHeight(40)
  -- Suggestions : derniers destinataires, personnages du compte, amis et guilde connectés. La saisie filtre, Tab complète, Entrée garde ce qui est écrit.
  local noms = B.Destinataires(w, f.a, 520) noms:SetPoint("TOPLEFT", 0, -48)
  f.noms = noms
  f.suj = B.Champ(w, 520, "Objet", 64) f.suj:SetPoint("TOPLEFT", 0, -92) f.suj:SetHeight(34)
  f.mot = B.Champ(w, 520, "Votre lettre", 500, 300) f.mot:SetPoint("TOPLEFT", 0, -148)
  noms.apres = function() f.suj:SetFocus() end
  local suivant = { [f.a] = f.suj, [f.suj] = f.mot, [f.mot] = f.a }
  for a, b in pairs(suivant) do a:SetScript("OnTabPressed", function() b:SetFocus() end) end
  f.a:SetScript("OnTabPressed", function() if not noms.Complete() then f.suj:SetFocus() end end)
  f.a:SetScript("OnEnterPressed", function() f.suj:SetFocus() end) f.suj:SetScript("OnEnterPressed", function() f.mot:SetFocus() end)
  local tj = B.Texte(w, 19, "LEFT") tj:SetPoint("TOPLEFT", 610, -8) tj:SetText("Pièces jointes") tj:SetTextColor(G[1], G[2], G[3])
  local ta = B.Texte(w, 16, "LEFT") ta:SetPoint("TOPLEFT", 610, -34) ta:SetText("Clic droit dans un sac, ou glissez un objet ici.") ta:SetTextColor(.78, .85, .89)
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
  local function vide() f.a:SetText("") f.suj:SetText("") f.mot:SetText("") for _, e in ipairs(f.pieces_) do e:SetText("") end f.avis:SetText("") f.sorte.Va(1, true) end
  f.Vide_ = vide
  local function montant() return (tonumber(f.pieces_[1]:GetText()) or 0) * 10000 + (tonumber(f.pieces_[2]:GetText()) or 0) * 100 + (tonumber(f.pieces_[3]:GetText()) or 0) end
  -- Lettre confirmée : seul ce qui est parti s'efface. Une nouvelle lettre commencée entre-temps reste.
  local envoi
  local function solde()
    if envoi and (strtrim(f.a:GetText() or "") ~= envoi[1] or (f.mot:GetText() or "") ~= envoi[2] or (f.suj:GetText() or "") ~= envoi[3] or montant() ~= envoi[4] or f.sorte.choisi ~= envoi[5]) then envoi = nil f.avis:SetText("") return end
    envoi = nil vide()
  end
  local arme, arme_a -- envoi d'or en attente de son second clic : destinataire et montant
  local function desarme() if arme then arme = nil f.envoyer.t:SetText("Envoyer") end end
  f.envoyer = B.Bouton(w, 210, 46, "Envoyer", function()
    -- Une lettre est déjà en route : un double clic n'en envoie pas deux.
    if parti_ then f.avis:SetText("La lettre précédente attend encore la réponse du jeu.") return end
    if C_Mail.IsCommandPending() then f.avis:SetText("Le jeu termine la demande précédente.") return end
    local a, s = strtrim(f.a:GetText() or ""), strtrim(f.suj:GetText() or "")
    local n = montant()
    local cr, joint = f.sorte.choisi == 2 and n > 0, false
    for k = 1, ENVOI do if HasSendMailItem(k) then joint = true if s == "" then s = GetSendMailItem(k) or "" end end end
    if s == "" and n > 0 then s = "Or" end
    if a == "" then f.avis:SetText("Il manque le destinataire.") f.a:SetFocus() return end
    if s == "" then f.avis:SetText("Il manque l'objet.") f.suj:SetFocus() return end
    if f.sorte.choisi == 2 and n == 0 then f.avis:SetText("Il manque le montant du contre-remboursement.") return end
    if cr and not joint then f.avis:SetText("Un contre-remboursement demande une pièce jointe.") return end
    if not cr and n + GetSendMailPrice() > GetMoney() then f.avis:SetText("Vous n'avez pas assez d'or.") return end
    if not cr and n > 0 and arme ~= a .. "|" .. n then
      local cle = a .. "|" .. n
      arme, arme_a = cle, GetTime() f.envoyer.t:SetText("Confirmer") f.avis:SetText("|cffffd15cEnvoyer " .. B.Argent(n) .. " à " .. a .. " ?|r")
      local quand = arme_a
      C_Timer.After(6, function() if arme == cle and arme_a == quand then desarme() f.avis:SetText("") end end)
      return
    end
    -- Un double clic ne vaut pas confirmation.
    if arme and GetTime() - arme_a < .4 then return end
    desarme()
    f.avis:SetText("")
    SetSendMailCOD(0) SetSendMailMoney(0)
    if cr then SetSendMailCOD(n) elseif n > 0 then SetSendMailMoney(n) end
    parti_ = a envoi = { strtrim(f.a:GetText() or ""), f.mot:GetText() or "", f.suj:GetText() or "", n, f.sorte.choisi }
    local cette = envoi -- chaque lettre a son propre délai, même vers la même personne
    local muette = parti_
    C_Timer.After(8, function() if envoi == cette and not cette.doute then f.avis:SetText("Le jeu n'a pas encore confirmé l'envoi.") end end)
    -- Fermer puis rouvrir la boîte ne libère rien : une lettre reste seule en route jusqu'à la réponse, ou trente secondes.
    C_Timer.After(30, function() if envoi == cette then parti_, envoi, muettes = nil, nil, muettes + (cette.doute and 0 or 1) f.avis:SetText(cette.doute and "Une seule réponse pour deux lettres. Vérifiez l'or et les objets avant de renvoyer." or "Aucune réponse du jeu pour " .. muette .. ". Vérifiez l'or et les objets avant de renvoyer.") end end)
    arrete() -- un ramassage en cours s'arrête : ses réponses se mêleraient à celle de la lettre
    SendMail(a, s, f.mot:GetText() or "")
  end, true) f.envoyer:SetPoint("TOPLEFT", 0, -488)
  -- Animation d'envoi.
  local jet = B.Lumiere(w, "rayon", 500, 900, G, 1, "OVERLAY", 5) jet:SetAlpha(0)
  local function parti() B.Tween(w, "m_p", 0, 1, .8, function(_, v) jet:SetPoint("CENTER", w, "TOPLEFT", -100 + 1100 * v, -300 + 200 * v) jet:SetAlpha(math.sin(v * math.pi) * .8) end, 0, B.Douce) end
  B.Relais(f, { cadre = function() return MailFrame end, tsm = "MAILING", ferme = CloseMail })
  -- Une réponse arrive alors qu'une lettre précédente est restée muette : impossible de savoir laquelle est concernée.
  -- Rien ne s'efface, et une lettre en route garde sa place jusqu'à sa réponse ou son délai.
  local function doute(texte) muettes = muettes - 1 if envoi then envoi.doute = true end f.avis:SetText(texte) end
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "MAIL_OPEN_ALL_CANCELED" }) do e:RegisterEvent(n) end
  e:SetScript("OnEvent", B.Garde("courrier", function(_, n, id)
    if n == "MAIL_SHOW" then CheckInbox() f.Ouvre() OpenAllBags()
    elseif n == "MAIL_CLOSED" then f.Finit()
    elseif n == "MAIL_SEND_SUCCESS" then
      -- La fenêtre du jeu, invisible, reprend le clavier après un envoi : on le lui retire.
      C_Timer.After(0, function() if SendMailNameEditBox then SendMailNameEditBox:ClearFocus() end end)
      if muettes > 0 then doute("Une lettre est confirmée, peut-être la précédente. Vérifiez avant de renvoyer.") f.Rafraichit() return end
      -- Un nom n'est proposé plus tard que si la lettre est vraiment partie.
      if parti_ then noms.Retient(parti_) parti_ = nil end
      -- Lettre envoyée par un autre addon : le brouillon en cours reste.
      if envoi then parti() solde() f.avis:SetText("|cff9fe8b0Lettre envoyée.|r") end f.Rafraichit()
    elseif n == "MAIL_FAILED" then
      -- Avec un objet, le refus vient d'un ramassage : la lettre en route attend toujours sa propre réponse.
      if id then sautes[id] = true
      elseif muettes > 0 then doute("Une lettre n'est pas partie, peut-être la précédente. Vérifiez avant de renvoyer.")
      else parti_, envoi = nil, nil if f.segments.choisi == 2 then f.avis:SetText("La lettre n'est pas partie.") end end
    else arrete() end
  end))
end)

-- Banque.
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
    function b.Bulle()
      b.lu = b.o and b.sac * 1000 + b.i .. ":" .. b.o.itemID or ""
      B.Jumeaux(b.o and b.o.itemID)
      if b.o then B.BulleAGauche(b, f.ecrin) GameTooltip:SetBagItem(b.sac, b.i) GameTooltip:Show() else GameTooltip:Hide() end
    end
    b:SetScript("OnEnter", function() B.Ressort(b.c, "m_z", 1, leve, 420, 20) b.Bulle() end)
    b:SetScript("OnLeave", function() B.Ressort(b.c, "m_z", 0, leve, 300, 26) B.Jumeaux() b.lu = nil GameTooltip:Hide() end)
    local function saisit() if SpellIsTargeting() then return end C_Container.PickupContainerItem(b.sac, b.i) end
    b:SetScript("OnClick", function(_, s)
      -- Un objet retiré fait glisser le suivant sous la souris : le second clic d'un double clic ne le prend pas.
      if s == "RightButton" and b.o then
        local cle = b.sac .. ":" .. b.i .. ":" .. b.o.itemID
        if b.dernier and b.dernier ~= cle and GetTime() - b.quand < .5 then return end
        b.dernier, b.quand = cle, GetTime()
      end
      if b.o and HandleModifiedItemClick(C_Container.GetContainerItemLink(b.sac, b.i)) then return end
      if s == "RightButton" then if b.o and not SpellIsTargeting() then B.Vol(b.o.iconFileID, b.c) C_Container.UseContainerItem(b.sac, b.i) end else saisit() end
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
    f.titre:SetText(quoi == Enum.BankType.Account and "Compte" or "Banque")
    local rangees, libres, total, vide, nus = {}, 0, 0, nil, 0
    for i = 1, #FAMILLES do rangees[i] = {} end
    for _, s in ipairs(C_Bank.FetchPurchasedBankTabIDs(quoi) or {}) do
      local taille = C_Container.GetContainerNumSlots(s) or 0
      if taille == 0 then nus = nus + 1 end
      for i = 1, taille do
        local o = C_Container.GetContainerItemInfo(s, i)
        total = total + 1
        if o then if filtre == "" or B.Pli(o.itemName):find(filtre, 1, true) then local r = rangees[famille(o)] r[#r + 1] = { s, i, o } end else libres = libres + 1 vide = vide or { s, i } end
      end
    end
    -- Beaucoup d'objets : cases réduites, puis défilement au-delà.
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
      -- Surbrillance des objets déposés.
      local cle, id = x[1] * 1000 + x[2], x[3] and x[3].itemID or 0
      vus[cle] = id
      if not neuf and avant and id ~= 0 and avant[cle] ~= nil and avant[cle] ~= id then B.Tween(b, "m_n", 1, 0, .5, function(_, v) b.halo:SetAlpha(v) end) end
      if x[3] then b.c.Met(x[3].iconFileID, x[3].quality, x[3].stackCount) B.MarqueObjet(b.c, B.UsageSac(x[1], x[2], x[3])) b.c.eteint = x[3].isLocked b.c.Eveil(b:IsMouseOver() and 1 or 0) b.l:SetText("") else b.c.Met(nil) b.l:SetText(libres .. "\nlibres") end
      local v = 1
      -- Apparition des objets du centre vers les bords.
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
    if vide and filtre == "" then pose({ vide[1], vide[2] }, 1, y, rang) y = y + PAS end
    for k = n + 1, #cases do cases[k]:Hide() end
    -- Un objet parti laisse la place au suivant sous la souris : l'infobulle suit.
    for k = 1, n do local b = cases[k] if b.lu and b.lu ~= (b.o and b.sac * 1000 + b.i .. ":" .. b.o.itemID or "") then b.Bulle() end end
    avant = vus
    f.zone.Hauteur(y)
    local rien = filtre ~= "" and n == 0
    f.vide:SetShown(total == 0 or rien) f.vide:SetText(total > 0 and rien and "Aucun objet à ce nom." or C_Bank.CanViewBank(quoi) and "Aucun emplacement ici pour l'instant." or "Cette banque n'est pas accessible ici.")
    f.place:SetText(libres .. (libres > 1 and " places libres sur " or " place libre sur ") .. total) f.jauge:SetMinMaxValues(0, math.max(1, total)) B.Tween(f.jauge, "m_v", neuf and 0 or f.jauge.m_v or 0, total - libres, .7, function(_, v) f.jauge:SetValue(v) end)
    local suite = C_Bank.FetchNextPurchasableBankTabData(quoi)
    f.achat:SetText(suite and "Emplacement suivant : " .. B.Argent(suite.tabCost) or "") f.acheter:SetShown(suite ~= nil)
    local dep = C_Bank.DoesBankTypeSupportAutoDeposit(quoi) f.depot:SetShown(dep or false)
    f.or_:SetText(C_Bank.DoesBankTypeSupportMoneyTransfer(quoi) and "En banque   " .. B.Argent(C_Bank.FetchDepositedMoney(quoi)) or "")
    -- Le clic droit du jeu vise toujours la banque du personnage.
    local compte = quoi == Enum.BankType.Account
    f.aide:SetShown(compte or nus > 0)
    f.aide:SetText(nus > 0 and nus .. (nus > 1 and " emplacements achetés sans sac" or " emplacement acheté sans sac") .. " : « Fenêtre d'origine » pour en poser un." or "Pour déposer ici, glissez l'objet sur la case +.")
  end
  f = B.Fen({ cle = "banque", titre = "Banque", scene = "cote", maj = B.Garde("banque", maj), evs = { "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "PLAYERBANKSLOTS_CHANGED", "BANK_TABS_CHANGED", "PLAYER_MONEY", "ACCOUNT_MONEY", "GET_ITEM_INFO_RECEIVED" },
    ouvre = function() f.hote.Montre() f.hote.Tourne() f.socle.Nait() f.Coffre() end, ferme = function() f.chercher:SetText("") filtre = "" f.Quitte() end })
  B.Hote(f)
  -- Fond de la grille.
  local ec = f.Bloc(780, 776, "TOPLEFT", 560, -138, { duree = .3 })
  B.Ombre(ec, .9) f.ecrin = ec
  ec.i = ec:CreateTexture(nil, "BACKGROUND", nil, 0) ec.i:SetTexture(B.IMG .. "ecrin") ec.i:SetAllPoints()
  local v = f.Bloc(720, 760, "TOPLEFT", 592, -170, { duree = .3 })
  f.types = B.Segments(v, { "Personnage", "Compte" }, function(i) quoi = i == 2 and Enum.BankType.Account or Enum.BankType.Character f.Coffre() maj(nil, true) f.zone.Haut() end, 19) f.types:SetPoint("TOPLEFT", 4, 0) f.types.Va(1, true)
  f.chercher = B.Recherche(v, 230, function(t) filtre = B.Pli(t) if f.zone then f.zone.Haut() end f.Rafraichit() end) f.chercher:SetPoint("TOPLEFT", 460, 0)
  f.jauge = B.BarreRonde(v, B.OR, nil, 30) f.jauge:SetSize(200, 8) f.jauge:SetPoint("TOPLEFT", 4, -54)
  f.place = B.Texte(v, 17, "LEFT") f.place:SetPoint("LEFT", f.jauge, "RIGHT", 14, 0) f.place:SetTextColor(.82, .88, .91)
  f.or_ = B.Texte(v, 18, "RIGHT") f.or_:SetPoint("TOPRIGHT", -30, -48)
  f.aide = B.Texte(f, 16, "LEFT") f.aide:SetPoint("TOPLEFT", 1080, -896) f.aide:SetText("Pour déposer ici, glissez l'objet sur la case +.") f.aide:SetTextColor(.82, .88, .91) f.aide:Hide()
  f.zone = B.Zone(v, 710, 610) f.zone:SetPoint("TOPLEFT", 0, -84)
  f.vide = B.Texte(v, 26, "LEFT", "Light") f.vide:SetPoint("TOPLEFT", 6, -120) f.vide:SetTextColor(.82, .88, .91)
  local bas = f.Bloc(720, 44, "TOPLEFT", 594, -936, { dy = -24, delai = .2 })
  f.depot = B.Bouton(bas, 230, 42, "Déposer les matériaux", function() C_Bank.AutoDepositItemsIntoBank(quoi) end, true) f.depot:SetPoint("LEFT")
  local trier = B.Bouton(bas, 110, 42, "Ranger", function() if quoi == Enum.BankType.Account then C_Container.SortAccountBankBags() else C_Container.SortBankBags() end end) trier:SetPoint("LEFT", 242, 0)
  f.achat = B.Texte(bas, 17, "RIGHT") f.achat:SetPoint("RIGHT", -150, 0) f.achat:SetTextColor(.82, .88, .91)
  -- Acheter un emplacement est réservé au jeu : on passe par sa fenêtre.
  f.acheter = B.Bouton(bas, 120, 42, "Acheter", function() f.versJeu:GetScript("OnClick")(f.versJeu) end) f.acheter:SetPoint("RIGHT", -16, 0)
  -- Animation d'ouverture : deux panneaux et un trait lumineux central.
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
      f.types.Va(quoi == Enum.BankType.Account and 2 or 1, true)
      -- Comme dans la fenêtre du jeu : un onglet n'existe que si ce banquier donne accès à cette banque.
      f.types.boutons[1]:SetShown(C_Bank.CanViewBank(Enum.BankType.Character)) f.types.boutons[2]:SetShown(C_Bank.CanViewBank(Enum.BankType.Account))
      f.Ouvre() OpenAllBags()
    else f.Finit() end
  end))
end)
