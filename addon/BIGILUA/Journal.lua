local _, B = ...
-- Journal : liste des quêtes à gauche, détail à droite. La carte du monde n'est pas gérée ici.
B.ModuleFenetre("journal", function()
  local G = B.GLACE
  local f, choisie, sur, perdus, maj, repliees = nil, nil, false, false, nil, false
  local function quetes()
    local l, trouve, titre = {}, false, nil
    repliees = false
    for i = 1, (C_QuestLog.GetNumQuestLogEntries()) do
      local q = C_QuestLog.GetInfo(i)
      if q and q.isHeader then titre = { titre = q.title, replie = q.isCollapsed, index = i } l[#l + 1] = titre
      elseif q and not q.isHidden and not q.isTask then
        q.index = i
        q.prete = C_QuestLog.IsComplete(q.questID)
        q.suivie = C_QuestLog.GetQuestWatchType(q.questID) ~= nil
        -- Le jeu énumère aussi les quêtes d'une zone repliée : à l'interface de les masquer. La fiche ouverte reste ouverte.
        if not (titre and titre.replie) then l[#l + 1] = q else repliees = true end
        if q.questID == choisie then trouve = q end
      end
    end
    for i = #l, 1, -1 do if l[i].titre and not l[i].replie and (not l[i + 1] or l[i + 1].titre and not l[i + 1].questID) then table.remove(l, i) end end
    if not trouve then choisie = nil for _, q in ipairs(l) do if q.questID then choisie = q.questID break end end end
    return l, trouve or nil
  end
  local function detail(q, neuf)
    f.Montre(f.fiche, q ~= nil) f.actions:SetShown(q ~= nil) f.vide:SetShown(q == nil)
    f.vide:SetText(repliees and "Choisissez une zone pour voir ses quêtes." or "Aucune quête en cours.")
    if not q then return end
    if C_QuestLog.GetSelectedQuest() ~= q.questID then C_QuestLog.SetSelectedQuest(q.questID) end
    local recit, resume = GetQuestLogQuestText(q.index)
    f.nom:SetText(q.title)
    local n = C_QuestLog.GetQuestDifficultyLevel(q.questID)
    local c = GetQuestDifficultyColor(n)
    f.niv:SetText("Niveau " .. n .. ((q.suggestedGroup or 0) > 1 and "   groupe de " .. q.suggestedGroup or "")) B.Encre(f.niv, 1, { c.r * .5, c.g * .42, c.b * .42 })
    f.resume:SetText(resume or "")
    local y = (f.resume:GetStringHeight() or 20) + 30
    local o = C_QuestLog.GetQuestObjectives(q.questID) or {}
    -- Objectifs : compteur et barre de progression.
    for i = 1, math.max(#o, #f.buts) do
      local b = f.buts[i]
      if not b then
        b = CreateFrame("Frame", nil, f.zone.c) b:SetSize(880, 64)
        b.n = B.Texte(b, 42, "RIGHT", "Light") b.n:SetPoint("RIGHT", b, "LEFT", 118, 2)
        b.t = B.Texte(b, 19, "LEFT") b.t:SetPoint("LEFT", 146, 10) b.t:SetSize(700, 22) b.t:SetWordWrap(false)
        b.j = B.BarreRonde(b, G, nil, 60) b.j:SetSize(700, 5) b.j:SetPoint("LEFT", 142, -16)
        b.halo = B.Lumiere(b, "lueur", 260, 110, G, .22, "BACKGROUND") b.halo:SetPoint("CENTER", b, "LEFT", 80, 0)
        function b.Entre(_, v) b:SetAlpha(v) b:SetPoint("TOPLEFT", 24 * (1 - v), -b.y) end
        f.buts[i] = b
      end
      b:SetShown(o[i] ~= nil)
      if o[i] then
        b.y = y y = y + 72
        b:ClearAllPoints()
        if neuf then B.Tween(b, "m_e", 0, 1, .28, b.Entre, i * .03) b.Entre(nil, 0) else b.Entre(nil, 1) end
        local a, m = o[i].numFulfilled or 0, math.max(1, o[i].numRequired or 1)
        -- Le compte est déjà en grand à gauche : on l'enlève du texte.
        b.t:SetText((B.Espaces(o[i].text or ""):gsub(":%s*%d+%s*/%s*%d+%s+(%a)", ": %1"):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", ""):gsub("^%d+%s*/%s*%d+%s*", "")))
        b.n:SetText(m > 1 and a .. "|cff6b5a50/" .. m .. "|r" or o[i].finished and "1" or "0")
        local k = o[i].finished and { .15, .42, .22 } or { .14, .36, .34 }
        B.Encre(b.n, 1, k) b.j:SetStatusBarColor(k[1], k[2], k[3]) b.halo:SetAlpha(0)
        B.Encre(b.t, 1, o[i].finished and k or nil)
        b.j:SetMinMaxValues(0, m)
        if neuf then B.Tween(b.j, "m_v", 0, a, .35, function(_, v) b.j:SetValue(v) end, .04) else b.j.m_v = a b.j:SetValue(a) end
      end
    end
    -- Récompenses.
    local r = {}
    for i = 1, GetNumQuestLogChoices(q.questID) or 0 do local nom, icone, nb, ql = GetQuestLogChoiceInfo(i) r[#r + 1] = { icone, ql, nb, "choice", i, nom } end
    for i = 1, GetNumQuestLogRewards(q.questID) or 0 do local nom, icone, nb, ql = GetQuestLogRewardInfo(i, q.questID) r[#r + 1] = { icone, ql, nb, "reward", i, nom } end
    local gain = {}
    local xp, or_ = GetQuestLogRewardXP(q.questID) or 0, GetQuestLogRewardMoney(q.questID) or 0
    if xp > 0 then gain[#gain + 1] = BreakUpLargeNumbers(xp) .. " XP" end
    if or_ > 0 then gain[#gain + 1] = B.Argent(or_) end
    y = y + 12
    f.gain:ClearAllPoints() f.gain:SetPoint("TOPLEFT", 2, -y) f.gain:SetText(#gain > 0 and table.concat(gain, "      ") or #r > 0 and "Récompenses" or "")
    if #gain > 0 or #r > 0 then y = y + 36 end
    for i = 1, math.max(#r, #f.prix) do
      local b = f.prix[i]
      if not b then
        b = CreateFrame("Button", nil, f.zone.c) b:SetSize(68, 58) b.c = B.Case(b, 68, 58) b.c:SetPoint("CENTER")
        local function leve(_, v) b.c:SetScale(1 + .12 * v) end
        b:SetScript("OnEnter", function() B.Ressort(b, "m_z", 1, leve, 420, 18) GameTooltip:SetOwner(b, "ANCHOR_RIGHT") GameTooltip:SetQuestLogItem(b.o[4], b.o[5], choisie) GameTooltip:Show() end)
        b:SetScript("OnLeave", function() B.Ressort(b, "m_z", 0, leve) GameTooltip:Hide() end)
        f.prix[i] = b
      end
      b:SetShown(r[i] ~= nil)
      if r[i] then b.o = r[i] b.c.Met(r[i][1], r[i][2], r[i][3]) B.MarqueObjet(b.c, B.Usage(GetQuestLogItemLink and GetQuestLogItemLink(r[i][4], r[i][5], q.questID))) b:ClearAllPoints() b:SetPoint("TOPLEFT", (i - 1) * 64, -y) end
    end
    if #r > 0 then y = y + 78 end
    f.recit:ClearAllPoints() f.recit:SetPoint("TOPLEFT", 2, -y) f.recit:SetText(recit or "")
    f.zone.Hauteur(y + (f.recit:GetStringHeight() or 100) + 20)
    f.suivre.t:SetText(q.suivie and "Ne plus suivre" or "Suivre")
    f.partager.eteint = not (C_QuestLog.IsPushableQuest(q.questID) and IsInGroup()) f.partager.Peint()
    f.lacher.t:SetText(sur and sur == choisie and (perdus and "Oui, objets détruits" or "Oui, abandonner") or "Abandonner")
    f.lacher.eteint = not C_QuestLog.CanAbandonQuest(q.questID) f.lacher.Peint()
  end
  local courante, montree
  function maj(_, neuf)
    local l, ouverte = quetes()
    f.liste.Donne(l, neuf)
    courante = ouverte
    if not courante then for _, q in ipairs(l) do if q.questID and q.questID == choisie then courante = q end end end
    -- Animation relancée au changement de quête.
    local change = neuf or montree ~= choisie
    montree = choisie
    if change then f.zone.Haut() end
    if change and not neuf then B.Tween(f.fiche, "vu", 0, 1, .3, function() f.sale = true end) end
    detail(courante, change)
    local _, nb = C_QuestLog.GetNumQuestLogEntries()
    f.detail:SetText(nb .. " en cours")
  end
  function B.JournalQuete(id) choisie = id if f.temoin:IsShown() then maj() else f.temoin:Show() end end
  f = B.Fen({ cle = "journal", titre = "Quêtes", scene = "plein", maj = B.Garde("journal", maj), evs = { "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "GROUP_ROSTER_UPDATE" } })
  local bl = f.Bloc(500, 720, "TOPLEFT", 112, -210, { duree = .3 })
  B.Nuit(bl, 860, 1120, -240, 200, .62)
  f.liste = B.Liste(bl, 500, 720, 40, function(r)
    r.lame = CreateFrame("Frame", nil, r) r.lame:SetPoint("LEFT", 2, 0) r.lame:SetSize(6, 28) B.Lamelle(r.lame, G[1], G[2], G[3], 1)
    r.g = B.Lumiere(r, "fuite", 400, 36, G, .22, "BACKGROUND") r.g:SetPoint("LEFT", 6, 0)
    B.Survol(r, nil, .13)
    r.t = B.Texte(r, 18, "LEFT") r.t:SetHeight(22) r.t:SetWordWrap(false)
    r.n = B.Texte(r, 17, "RIGHT", "SemiBold") r.n:SetPoint("RIGHT", -20, 0)
    r.m_s = 0
    function r.Choix(_, v) local a = math.max(0, math.min(1, v)) r.lame:SetAlpha(a) r.g:SetAlpha(a * .24) if r.donnee and not r.donnee.titre then r.t:SetPoint("LEFT", 14 + 14 * v, 0) end end
    r:SetScript("OnClick", function()
      local q = r.donnee
      if q.titre then if q.replie then ExpandQuestHeader(q.index) else CollapseQuestHeader(q.index) end maj() return end
      if IsShiftKeyDown() then if q.suivie then C_QuestLog.RemoveQuestWatch(q.questID) else C_QuestLog.AddQuestWatch(q.questID) end end
      choisie, sur = q.questID, false maj()
    end)
  end, function(r, q)
    r.t:ClearAllPoints()
    r.t:SetFont(q.titre and B.POLICE:gsub("Medium", "Light") or B.POLICE, (q.titre and 24 or 18) * B.CORPS, B.CONTOUR)
    r.t:SetWidth(q.titre and 400 or 330)
    r.t:SetText((q.suivie and "|cff8edce8•|r " or "") .. (q.titre or q.title))
    if q.titre then r.m_s = 0 r.Choix(nil, 0) r.t:SetPoint("LEFT", 4, -4) r.t:SetTextColor(.82, .88, .91) r.n:SetText(q.replie and "+" or "")
    else
      r.t:SetPoint("LEFT", 14, 0)
      B.Ressort(r, "m_s", q.questID == choisie and 1 or 0, r.Choix)
      if q.prete then r.t:SetTextColor(.56, .88, .64) else r.t:SetTextColor(1, 1, 1) end
      local c = GetQuestDifficultyColor(q.level) r.n:SetText(q.prete and "à rendre" or q.level)
      if q.prete then r.n:SetTextColor(.56, .88, .64) elseif c.r == c.g and c.g == c.b then r.n:SetTextColor(.72, .78, .8) else r.n:SetTextColor(c.r, c.g, c.b) end
    end
  end, 1, 3, "droit")
  f.liste:SetPoint("TOPLEFT")
  f.vide = B.Texte(f, 26, "LEFT", "Light") f.vide:SetPoint("LEFT", 700, 60) f.vide:SetText("Aucune quête en cours.") f.vide:SetTextColor(.82, .88, .91)
  f.fiche = f.Bloc(960, 760, "TOPLEFT", 690, -150, { dx = 40, delai = .08 })
  -- Fiche de la quête.
  B.Nuit(f.fiche, 1240, 1060, -130, 130, .75)
  local avis = f.fiche:CreateTexture(nil, "BACKGROUND", nil, 0) avis:SetTexture(B.IMG .. "feuillet") avis:SetPoint("TOPLEFT", -44, 36) avis:SetSize(1010, 700) avis:SetVertexColor(1, .955, .87)
  for _, x in ipairs({ -14, 936 }) do local o = B.Image(f.fiche, "rond", 22, "ARTWORK") o:SetPoint("CENTER", f.fiche, "TOPLEFT", x + 4, 8) o:SetVertexColor(0, 0, 0, .35) local c = B.Image(f.fiche, "rond", 18, "OVERLAY") c:SetPoint("CENTER", f.fiche, "TOPLEFT", x, 12) c:SetVertexColor(.62, .16, .13) local e = B.Lumiere(f.fiche, "point", 12, 12, { 1, .85, .7 }, .8, "OVERLAY", 2) e:SetPoint("CENTER", f.fiche, "TOPLEFT", x - 3, 15) end
  f.nom = B.Texte(f.fiche, 46, "LEFT", "Light") f.nom:SetPoint("TOPLEFT", 0, 0) f.nom:SetSize(900, 56) f.nom:SetWordWrap(false) B.Encre(f.nom)
  f.niv = B.Texte(f.fiche, 18, "LEFT") f.niv:SetPoint("TOPLEFT", 3, -60)
  local trait = f.fiche:CreateTexture(nil, "ARTWORK") trait:SetTexture(B.IMG .. "fuite") trait:SetSize(900, 2) trait:SetVertexColor(.35, .22, .16, .8) trait:SetPoint("TOPLEFT", 0, -92)
  f.zone = B.Zone(f.fiche, 910, 530) f.zone:SetPoint("TOPLEFT", 0, -112)
  local z = f.zone.c
  f.resume = B.Texte(z, 20, "LEFT") f.resume:SetPoint("TOPLEFT", 2, 0) f.resume:SetWidth(860) f.resume:SetSpacing(5) B.Encre(f.resume)
  f.gain = B.Texte(z, 24, "LEFT", "Light") B.Encre(f.gain, 1, { .48, .27, .04 })
  f.recit = B.Texte(z, 18, "LEFT") f.recit:SetWidth(790) f.recit:SetSpacing(8) B.Encre(f.recit)
  f.buts, f.prix = {}, {}
  f.actions = CreateFrame("Frame", nil, f.fiche) f.actions:SetPoint("BOTTOMLEFT", 0, 8) f.actions:SetSize(900, 40)
  f.suivre = B.Bouton(f.actions, 170, 40, "Suivre", function() if courante.suivie then C_QuestLog.RemoveQuestWatch(choisie) else C_QuestLog.AddQuestWatch(choisie) end maj() end, true) f.suivre:SetPoint("LEFT")
  f.partager = B.Bouton(f.actions, 140, 40, "Partager", function() QuestLogPushQuest(courante.index) end) f.partager:SetPoint("LEFT", 176, 0)
  f.lacher = B.Bouton(f.actions, 180, 40, "Abandonner", function()
    C_QuestLog.SetSelectedQuest(choisie) C_QuestLog.SetAbandonQuest()
    if not sur or sur ~= choisie then sur, perdus = choisie, #(C_QuestLog.GetAbandonQuestItems() or {}) > 0 B.Arme() maj() -- les objets donnés par la quête partent avec elle
      local la = sur C_Timer.After(4, function() if sur == la then sur = false f.Rafraichit() end end) return end
    if B.Double() then return end
    sur = false
    C_QuestLog.AbandonQuest()
  end) f.lacher:SetPoint("LEFT", 322, 0)
  B.Bouton(f.actions, 110, 40, "Carte", function() B.QueteCarte(choisie) end):SetPoint("LEFT", 508, 0)
end)
