local _, B = ...
-- Historique des messages privés : toutes les conversations gardées, avec recherche dans leur contenu.
B.ModuleFenetre("historique", function()
  local M = B.Messages
  if not M then return end
  local G, PAGE = B.GLACE, 80
  local f, choisie, mot, montre = nil, nil, "", PAGE
  local brut = "" -- mot tel qu'il est écrit : sa position sert à le surligner
  local fil
  local function surligne(s)
    if mot == "" then return s end
    local bas, a, b, de = s:lower(), nil, nil, 1
    -- Un mot trouvé dans le code d'un lien ou d'une couleur n'est pas surligné : le lien serait cassé.
    repeat
      a, b = bas:find(brut, de, true)
      local code
      if a then for _, m in ipairs({ "|H.-|h", "|c%x%x%x%x%x%x%x%x", "|cn.-:", "|T.-|t", "|A.-|a", "|r" }) do
        local x, y = s:find(m)
        while x do if a <= y and b >= x then code = y end x, y = s:find(m, y + 1) end
      end end
      de = code and code + 1
    until not code
    return a and s:sub(1, a - 1) .. "|cffffd15c" .. s:sub(a, b) .. "|r" .. s:sub(b + 1) or s
  end
  local rangs = {}
  local function rang(i)
    local r = rangs[i]
    if r then return r end
    r = CreateFrame("Frame", nil, f.zone.c) r:SetSize(620, 20) r:SetHyperlinksEnabled(true)
    r.j = B.Texte(r, 20, "LEFT", "Light") r.j:SetPoint("TOPLEFT", 0, -14)
    r.trait = B.Aplat(r, 1, 1, 1, .1) r.trait:ClearAllPoints() r.trait:SetPoint("LEFT", r.j, "RIGHT", 14, 0) r.trait:SetSize(300, 1)
    r.h_ = B.Texte(r, 14, "LEFT") r.h_:SetTextColor(.6, .68, .74)
    r.t = B.Lettres(B.Texte(r, 17, "LEFT"), 17 * B.CORPS, B.CONTOUR) r.t:SetWidth(550) r.t:SetSpacing(3)
    r:SetScript("OnHyperlinkClick", function(_, lien, texte, b) if not lien:find("^BIGILUA") then SetItemRef(lien, texte, b) end end)
    rangs[i] = r
    return r
  end
  -- Du plus ancien au plus récent, par pages : remonter en haut charge la suite.
  fil = function(position)
    if f.sur and f.sur ~= choisie then f.sur = nil f.oublie_.t:SetText("Supprimer") end
    local c = choisie and M.Fil(choisie)
    f.fiche:SetShown(c ~= nil) f.vide:SetShown(c == nil)
    if not c then for _, r in ipairs(rangs) do r:Hide() end return end
    f.nom:SetText(M.Titre(c)) f.nom:SetTextColor(B.Classe(c.code))
    local l = {}
    for _, x in ipairs(c.l) do if not x.i and (mot == "" or B.Pli(M.Net(x.s)):find(mot, 1, true)) then l[#l + 1] = x end end
    if #l == 0 then for _, x in ipairs(c.l) do if not x.i then l[#l + 1] = x end end end
    f.note:SetText(#l .. (#l > 1 and " messages" or " message") .. (l[1] and "   depuis le " .. date("%d/%m/%Y", l[1].t) or ""))
    local debut, y, n, avant = math.max(1, #l - montre + 1), 0, 0, nil
    for i = debut, #l do
      local x = l[i]
      n = n + 1
      local r = rang(n)
      local j = date("%d/%m/%Y", x.t)
      local neuf = j ~= avant
      avant = j
      r.j:SetShown(neuf) r.trait:SetShown(neuf)
      local h = 0
      if neuf then r.j:SetText(M.Jour(x.t)) h = 50 end
      r.h_:SetText(date("%H:%M", x.t)) r.h_:ClearAllPoints() r.h_:SetPoint("TOPLEFT", 0, -h - 3)
      r.t:SetText(x.m == 1 and "|cff9fb4bd" .. "Vous" .. "|r   " .. surligne(M.Liens(x.s)) or surligne(M.Liens(x.s)))
      if x.m == 1 then r.t:SetTextColor(.78, .85, .89) else r.t:SetTextColor(1, 1, 1) end
      r.t:ClearAllPoints() r.t:SetPoint("TOPLEFT", 62, -h)
      h = h + (r.t:GetStringHeight() or 18) + 9
      r:SetHeight(h) r:ClearAllPoints() r:SetPoint("TOPLEFT", 0, -y) r:Show()
      y = y + h
    end
    for i = n + 1, #rangs do rangs[i]:Hide() end
    local reste = debut > 1
    local ancien = f.total or 0
    f.total, f.reste = y, reste
    f.zone.Hauteur(y)
    local but = position == "garde" and y - ancien or position or f.zone.max
    but = math.max(0, math.min(f.zone.max, but))
    f.zone.y, f.zone.but = but, but
    f.zone:SetVerticalScroll(but)
  end
  local function liste(neuf)
    local l = {}
    for _, d in ipairs(M.Liste()) do if mot == "" or B.Pli(d.nom):find(mot, 1, true) or B.Pli(d.cherche):find(mot, 1, true) then l[#l + 1] = d end end
    local la = false
    for _, d in ipairs(l) do if d.conv == choisie then la = true end end
    if not la then choisie = l[1] and l[1].conv montre = PAGE end
    f.liste.Donne(l, neuf)
    f.rien:SetShown(#l == 0) f.rien:SetText(mot ~= "" and "Aucun résultat." or "Les conversations s'afficheront ici.")
  end
  f = B.Fen({ cle = "historique", titre = "Messages", l = 1010, h = 620, y = 20, maj = B.Garde("historique", function(_, neuf) liste(neuf) fil() end) })
  local dos = CreateFrame("Frame", nil, f) dos:SetPoint("TOPLEFT", -34, 26) dos:SetPoint("BOTTOMRIGHT", 34, -30) dos:SetFrameLevel(math.max(1, f:GetFrameLevel() - 1)) dos:EnableMouse(true)
  local om = dos:CreateTexture(nil, "BACKGROUND", nil, -8) om:SetTexture(B.IMG .. "nuit") om:SetPoint("TOPLEFT", -60, 46) om:SetPoint("BOTTOMRIGHT", 60, -70) om:SetVertexColor(0, 0, 0, .8)
  B.Carte(dos, 14, .03, .045, .062, .96) B.Bord(dos, 14, 1, 1, 1, .1)
  local lum = B.Lumiere(dos, "lueur", 700, 420, G, .16, "BACKGROUND", 3) lum:SetPoint("CENTER", dos, "TOPLEFT", 200, -20)
  local cherche = B.Recherche(f, 290, function(t) mot, brut = B.Pli(t), t if f.temoin:IsShown() then montre = PAGE liste(true) fil() end end, "Nom ou mot d'un message") cherche:SetPoint("TOPLEFT", 0, -62)
  f.liste = B.Liste(f, 300, 500, 58, function(r)
    r.g = B.Lumiere(r, "fuite", 280, 54, G, .26, "BACKGROUND") r.g:SetPoint("LEFT") r.g:SetAlpha(0)
    r.lame = CreateFrame("Frame", nil, r) r.lame:SetPoint("LEFT") r.lame:SetSize(4, 34) r.lx = B.Aplat(r.lame, 1, 1, 1, 1)
    r.n = B.Texte(r, 19, "LEFT") r.n:SetPoint("TOPLEFT", 16, -7) r.n:SetSize(190, 24) r.n:SetWordWrap(false)
    r.d = B.Texte(r, 14, "RIGHT") r.d:SetPoint("TOPRIGHT", -8, -10) r.d:SetTextColor(.66, .74, .8)
    r.s = B.Lettres(B.Texte(r, 15, "LEFT"), 15 * B.CORPS, B.CONTOUR) r.s:SetPoint("TOPLEFT", 16, -32) r.s:SetSize(264, 20) r.s:SetWordWrap(false) r.s:SetTextColor(.72, .8, .85)
    local function lueur(_, v) r.g:SetAlpha(math.max(r.donnee and r.donnee.conv == choisie and .32 or 0, .2 * v)) end
    r:SetScript("OnEnter", function() B.Anime(r, "m_l", 1, 16, lueur) end) r:SetScript("OnLeave", function() B.Anime(r, "m_l", 0, 9, lueur) end)
    r:SetScript("OnClick", function() choisie, montre = r.donnee.conv, PAGE PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) f.liste.Donne(f.liste.donnees) fil() end)
  end, function(r, d)
    local a, b, c = B.Classe(d.code)
    r.n:SetText(d.nom) r.n:SetTextColor(a, b, c) r.lx:SetColorTexture(a, b, c, 1) r.d:SetText(d.niv) r.s:SetText(d.sous)
    local la = d.conv == choisie r.lame:SetAlpha(la and 1 or .35) r.g:SetAlpha(la and .32 or 0)
  end)
  f.liste:SetPoint("TOPLEFT", 0, -108)
  f.rien = B.Texte(f, 17, "LEFT") f.rien:SetPoint("TOPLEFT", 2, -118) f.rien:SetTextColor(.78, .85, .89)
  f.fiche = CreateFrame("Frame", nil, f) f.fiche:SetSize(650, 560) f.fiche:SetPoint("TOPLEFT", 350, -56)
  f.nom = B.Texte(f.fiche, 30, "LEFT", "Light") f.nom:SetPoint("TOPLEFT") f.nom:SetSize(420, 36) f.nom:SetWordWrap(false)
  f.note = B.Texte(f.fiche, 15, "LEFT") f.note:SetPoint("TOPLEFT", 1, -38) f.note:SetTextColor(.7, .78, .83)
  local ecrire = B.Bouton(f.fiche, 110, 32, "Écrire", function() if choisie then M.Ouvre(choisie, true) end end, true) ecrire:SetPoint("TOPRIGHT", -8, -2)
  local oublie oublie = B.Bouton(f.fiche, 110, 32, "Supprimer", function()
    if not choisie then return end
    if f.sur ~= choisie then local la = choisie f.sur = la B.Arme() oublie.t:SetText("Confirmer") C_Timer.After(3, function() if f.sur == la then f.sur = nil oublie.t:SetText("Supprimer") end end) return end
    if B.Double() then return end
    f.sur = nil oublie.t:SetText("Supprimer") M.Oublie(choisie) choisie = nil liste(true) fil()
  end) f.oublie_ = oublie oublie:SetPoint("RIGHT", ecrire, "LEFT", -10, 0)
  f.zone = B.Zone(f.fiche, 630, 480) f.zone:SetPoint("TOPLEFT", 0, -72)
  f.zone:HookScript("OnMouseWheel", function(_, s) if s > 0 and f.reste and f.zone.but <= 0 then montre = montre + PAGE fil("garde") end end)
  f.vide = B.Texte(f, 18, "LEFT") f.vide:SetPoint("TOPLEFT", 352, -118) f.vide:SetTextColor(.78, .85, .89)
  -- Ouvre l'historique, sur une conversation si elle est donnée.
  -- Un message arrive : la conversation ouverte suit, sauf si elle a été remontée pour lire.
  function M.HistoriqueSuit()
    if not f.temoin:IsShown() then return end
    local lu = f.zone.but or 0
    if lu >= (f.zone.max or 0) - 4 then lu = nil else montre = montre + 1 end
    liste() fil(lu)
  end
  function M.Historique(cle) if cle then choisie, montre, mot = cle, PAGE, "" cherche:SetText("") end if f.temoin:IsShown() then f.Rafraichit() else f.temoin:Show() end end
  function M.HistoriqueBascule() f.temoin:SetShown(not f.temoin:IsShown()) end
end)
