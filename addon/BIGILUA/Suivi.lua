local _, B = ...
-- Liste des objectifs, sous la minicarte : quêtes suivies d'abord, puis tout ce que le jeu suit par ailleurs (hauts faits, scénarios, recettes).
-- La liste du jeu continue de tourner hors de l'écran : les suivis autres que les quêtes sont lus chez elle.
B.modules[#B.modules + 1] = { "suivi de quêtes", function()
  local s = ObjectiveTrackerFrame
  if not s then return end
  local HAUT, BAS, DROITE = -338, 430, 22
  local L = B.db.suiviLarge
  local OR, GLACE = B.OR, B.GLACE
  local r = B.Racine("BIGILUASuivi", "tailleSuivi", "suivi")
  r:SetFrameStrata("LOW")
  B.Poignee("suivi", "Objectifs", r, "TOPRIGHT", -DROITE, HAUT, L, 300)
  local zone = CreateFrame("Frame", nil, r)
  zone:SetPoint("TOPRIGHT", -DROITE, HAUT) zone:SetSize(L, 1)
  -- Fond doux derrière la liste : elle se lit aussi sur la neige ou un ciel clair.
  zone.nuit = B.Fond(zone, .72) zone.nuit:Hide()
  local blocs, ordre, objets, libres = {}, {}, {}, {}
  local debut, sale, opac, reste = 1, true, 0, nil
  local coupe -- instance : pas de quêtes en arène

  -- Données --------------------------------------------------------------------
  -- « Plumes : 4/7 » ou « 4/7 Plumes » : le compte passe à droite, le nom reste à gauche.
  local function decoupe(t)
    t = B.Espaces(t)
    local nom, a, b = t:match("^(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$")
    if not nom then a, b, nom = t:match("^(%d+)%s*/%s*(%d+)%s+(.+)$") end
    if nom and nom ~= "" then return nom, tonumber(a), tonumber(b) end
    return t
  end
  local function lignesQuete(id, i, finie, info)
    local l = {}
    if C_QuestLog.IsFailed and C_QuestLog.IsFailed(id) then return { { t = "Échec", echec = true } } end
    if finie then
      if info.isAutoComplete then return { { t = "Clic : terminer la quête", or_ = true } } end
      local t = GetQuestLogCompletionText and GetQuestLogCompletionText(i)
      return { { t = t and t ~= "" and t or "Objectifs remplis, quête à rendre", or_ = true } }
    end
    for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
      if o.text and o.text ~= "" and not (o.finished and B.db.suiviMasque) then
        local nom, a, b = decoupe(o.text)
        local pct = o.type == "progressbar" and GetQuestProgressBarPercent and GetQuestProgressBarPercent(id)
        l[#l + 1] = { t = nom, a = pct or a, b = pct and 100 or b, pct = pct and true, fait = o.finished }
      end
    end
    local argent = C_QuestLog.GetRequiredMoney and C_QuestLog.GetRequiredMoney(id) or 0
    if argent > GetMoney() then l[#l + 1] = { t = B.Argent(GetMoney()) .. " / " .. B.Argent(argent) } end
    return l
  end
  local function quetes(l)
    if coupe then return end
    for i = 1, GetNumAutoQuestPopUps and GetNumAutoQuestPopUps() or 0 do
      local id, genre = GetAutoQuestPopUp(i)
      if id then l[#l + 1] = { cle = "p" .. id, id = id, titre = C_QuestLog.GetTitleForQuestID(id) or "Quête", popup = genre, lignes = { { t = genre == "OFFER" and "Clic : lire la quête" or "Clic : terminer la quête", or_ = true } } } end
    end
    local q = {}
    for i = 1, C_QuestLog.GetNumQuestWatches() do
      local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
      local n = id and C_QuestLog.GetLogIndexForQuestID(id)
      local info = n and C_QuestLog.GetInfo(n)
      if info and not info.isTask then
        local finie = C_QuestLog.IsComplete(id)
        local d2, ici = nil, nil
        if C_QuestLog.GetDistanceSqToQuest then d2, ici = C_QuestLog.GetDistanceSqToQuest(id) end
        local _, objet, charges, garde = nil, nil, nil, nil
        if GetQuestLogSpecialItemInfo then _, objet, charges, garde = GetQuestLogSpecialItemInfo(n) end
        -- Donjon, raid, groupe, JcJ : le nom vient du jeu.
        local g = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(id)
        q[#q + 1] = { genre_ = g and B.Connu(g.tagName) and g.tagName ~= "" and g.tagName or nil, cle = "q" .. id, id = id, index = n, rang = i, titre = info.title, niveau = info.difficultyLevel or info.level, finie = finie, auto = info.isAutoComplete and finie,
          suivie = B.QueteVisee() == id,
          loin = ici and B.Connu(d2) and math.sqrt(d2) or nil, objet = objet and (not finie or garde) and { _, objet, charges } or nil, lignes = lignesQuete(id, n, finie, info) }
      end
    end
    if B.db.suiviTri == "proche" then table.sort(q, function(a, b) local x, y = math.floor((a.loin or 1e6) / 40), math.floor((b.loin or 1e6) / 40) if x ~= y then return x < y end return a.rang < b.rang end) end
    for _, x in ipairs(q) do
      -- Quête visée : la prochaine étape du trajet, quand le jeu la connaît.
      local e = x.suivie and not x.finie and C_QuestLog.GetNextWaypointText and C_QuestLog.GetNextWaypointText(x.id)
      if e and B.Connu(e) and e ~= "" then table.insert(x.lignes, 1, { t = e, or_ = true }) end
      if x.genre_ then table.insert(x.lignes, 1, { t = x.genre_, fait = true }) end
      l[#l + 1] = x
    end
  end
  local function lu(t) local v = t and t.GetText and t:GetText() if B.Connu(v) and v ~= "" then return v end end
  local function autres(l)
    for _, m in ipairs(s.modules or {}) do
      if not (m.MatchesTag and m:MatchesTag("quest")) and m.hasContents then
        local e = m.StageBlock
        if e and e:IsShown() and lu(e.Stage) then l[#l + 1] = { cle = "scene", titre = lu(e.Stage), lignes = { lu(e.Name) and { t = lu(e.Name) } }, bloc = e, module = m } end
        local t = {}
        for _, g in pairs(m.usedBlocks or {}) do for id, b in pairs(g) do if b ~= e then t[#t + 1] = { cle = "b" .. tostring(m.headerText) .. tostring(id), titre = lu(b.HeaderText) or lu(m.Header and m.Header.Text) or "", bloc = b, module = m, lignes = {} } end end end
        table.sort(t, function(a, b) return (a.bloc:GetTop() or 0) > (b.bloc:GetTop() or 0) or (a.bloc:GetTop() or 0) == (b.bloc:GetTop() or 0) and a.cle < b.cle end)
        for _, x in ipairs(t) do
          local cles = {}
          for k, ligne in pairs(x.bloc.usedLines or {}) do cles[#cles + 1] = { k, ligne } end
          table.sort(cles, function(a, b) if type(a[1]) == "number" and type(b[1]) == "number" then return a[1] < b[1] end return tostring(a[1]) < tostring(b[1]) end)
          for _, c in ipairs(cles) do
            local v = lu(c[2].Text)
            if v then
              local nom, a, b = decoupe(v)
              local barre = c[2].ProgressBar and c[2].ProgressBar.Bar
              local p = barre and barre:GetValue()
              if B.Connu(p) and not a then local _, m2 = barre:GetMinMaxValues() if B.Connu(m2) and m2 > 0 then a, b = math.floor(p / m2 * 100 + .5), 100 end end
              x.lignes[#x.lignes + 1] = { t = nom, a = a, b = b, pct = barre and b == 100, fait = c[2].state == "Completed" }
            end
          end
          l[#l + 1] = x
        end
      end
    end
  end

  -- Actions --------------------------------------------------------------------
  local function menu(b)
    local q = b.q
    if not q.index then if q.module and q.module.OnBlockHeaderClick then q.module:OnBlockHeaderClick(q.bloc, "RightButton") end return end
    MenuUtil.CreateContextMenu(b, function(_, m)
      m:CreateTitle(q.titre)
      m:CreateButton(q.suivie and "Ne plus viser cette quête" or "Viser cette quête", function() B.ViseQuete(q.suivie and 0 or q.id) end)
      m:CreateButton("Voir sur la carte", function() B.QueteCarte(q.id) end)
      m:CreateButton("Lire dans le journal", function() if B.JournalQuete then B.JournalQuete(q.id) end end)
      if C_QuestLog.IsPushableQuest(q.id) and IsInGroup() then m:CreateButton("Partager avec le groupe", function() C_QuestLog.SetSelectedQuest(q.id) QuestLogPushQuest() end) end
      if not C_QuestLog.CanAbandonQuest or C_QuestLog.CanAbandonQuest(q.id) then
        local a = m:CreateButton("Abandonner…")
        local avant = C_QuestLog.GetSelectedQuest() -- lecture des objets de la quête, puis sélection remise
        C_QuestLog.SetSelectedQuest(q.id) C_QuestLog.SetAbandonQuest()
        local perdus = #(C_QuestLog.GetAbandonQuestItems and C_QuestLog.GetAbandonQuestItems() or {}) > 0
        C_QuestLog.SetSelectedQuest(avant or 0)
        if a and a.CreateButton then a:CreateButton(perdus and "Confirmer : des objets de quête seront détruits" or "Confirmer l'abandon", function() C_QuestLog.SetSelectedQuest(q.id) C_QuestLog.SetAbandonQuest() C_QuestLog.AbandonQuest() end) end
      end
      m:CreateButton("Retirer de la liste", function() C_QuestLog.RemoveQuestWatch(q.id) end)
    end)
  end
  local function clic(b, bouton)
    local q = b.q
    if q.popup then if q.popup == "OFFER" then ShowQuestOffer(q.id) else ShowQuestComplete(q.id) end if RemoveAutoQuestPopUp then RemoveAutoQuestPopUp(q.id) end sale = true return end
    if bouton == "RightButton" then return menu(b) end
    if not q.index then if q.module and q.module.OnBlockHeaderClick then q.module:OnBlockHeaderClick(q.bloc, bouton) end return end
    if ChatFrameUtil and ChatFrameUtil.TryInsertQuestLinkForQuestID and ChatFrameUtil.TryInsertQuestLinkForQuestID(q.id) then return end
    if IsShiftKeyDown() then C_QuestLog.RemoveQuestWatch(q.id)
    elseif q.auto then ShowQuestComplete(q.id)
    elseif B.CarteQuete and not B.Eteint("carte") then B.CarteQuete(q.id)
    elseif B.JournalQuete then B.JournalQuete(q.id) end
  end

  -- Dessin --------------------------------------------------------------------
  local function creeLigne(b)
    local l = CreateFrame("Frame", nil, b)
    l.t = B.Texte(l, 14.5, "LEFT") l.t:SetPoint("TOPLEFT") l.t:SetJustifyV("TOP")
    l.n = B.Texte(l, 14.5, "RIGHT", "SemiBold") l.n:SetPoint("TOPRIGHT")
    l.fond = l:CreateTexture(nil, "BACKGROUND") l.fond:SetColorTexture(1, 1, 1, .13) l.fond:SetPoint("BOTTOMLEFT") l.fond:SetPoint("BOTTOMRIGHT") l.fond:SetHeight(2)
    l.jauge = l:CreateTexture(nil, "ARTWORK") l.jauge:SetPoint("BOTTOMLEFT") l.jauge:SetSize(1, 2)
    l.eclat = l:CreateTexture(nil, "BACKGROUND") l.eclat:SetTexture(B.IMG .. "lueur") l.eclat:SetBlendMode("ADD") l.eclat:SetPoint("CENTER") l.eclat:SetVertexColor(GLACE[1], GLACE[2], GLACE[3]) l.eclat:SetAlpha(0)
    l.v = 0
    return l
  end
  local function cree()
    local b = table.remove(libres)
    if b then return b end
    b = CreateFrame("Button", nil, zone)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.nuit = b:CreateTexture(nil, "BACKGROUND", nil, -2) b.nuit:SetTexture(B.IMG .. "lueur") b.nuit:SetVertexColor(0, 0, 0, .62) b.nuit:SetPoint("TOPLEFT", -70, 26) b.nuit:SetPoint("BOTTOMRIGHT", 60, -26)
    b.trait = B.Lamelle(b, 1, 1, 1, 1, "ARTWORK") b.trait:ClearAllPoints() b.trait:SetPoint("TOPLEFT", -10, -3) b.trait:SetSize(3, 16)
    b.titre = B.Texte(b, 16.5, "LEFT", "SemiBold") b.titre:SetPoint("TOPLEFT") b.titre:SetWordWrap(false)
    b.info = B.Texte(b, 13, "RIGHT") b.info:SetPoint("TOPRIGHT", 0, -2)
    b.coche = B.Image(b, "check", 15) b.coche:ClearAllPoints() b.coche:SetPoint("TOPLEFT", 0, -2) b.coche:SetVertexColor(OR[1], OR[2], OR[3])
    b.lignes = {}
    b:SetScript("OnClick", B.Garde("suivi, clic", clic))
    b:SetScript("OnEnter", B.Garde("suivi, survol", function(x)
      x.dessus = true
      GameTooltip:SetOwner(x, "ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("TOPRIGHT", x, "TOPLEFT", -22, 4)
      if x.q.index and IsInGroup() and GameTooltip.SetQuestPartyProgress then GameTooltip:SetQuestPartyProgress(x.q.id)
      else GameTooltip:SetText(x.q.titre, 1, 1, 1) end
      if x.q.index then
        GameTooltip:AddLine("Clic : sur la carte", .7, .78, .84) GameTooltip:AddLine("Clic droit : actions", .7, .78, .84) GameTooltip:AddLine("Maj + clic : retirer de la liste", .7, .78, .84)
      end
      GameTooltip:Show()
    end))
    b:SetScript("OnLeave", function(x) x.dessus = false GameTooltip:Hide() end)
    return b
  end
  -- Première ligne d'un bloc : titre, distance, niveau.
  local function entete(b, q)
    local decale = q.finie and 21 or 0
    local info = {}
    if B.db.suiviDistance and q.loin then info[#info + 1] = q.loin >= 1000 and ("%.1f km"):format(q.loin / 1000):gsub("%.", ",") or math.max(5, math.floor(q.loin / 5 + .5) * 5) .. " m" end
    if B.db.suiviNiveau and q.niveau and q.niveau > 0 then local c = GetQuestDifficultyColor(q.niveau) info[#info + 1] = ("|cff%02x%02x%02x%d|r"):format(c.r * 255, c.g * 255, c.b * 255, q.niveau) end
    b.info:SetText(table.concat(info, "  ")) b.info:SetTextColor(.72, .79, .84)
    b.titre:SetPoint("TOPLEFT", decale, 0) b.titre:SetWidth(L - decale - (#info > 0 and b.info:GetStringWidth() + 12 or 0))
  end
  -- Une fois par seconde, seule la distance change : elle s'écrit sans relire tout le journal.
  local function pas(m) return m and (m >= 1000 and math.floor(m / 100 + .5) * 100 or math.floor(m / 5 + .5) * 5) end
  local function distances()
    local rang, proche = -1, B.db.suiviTri == "proche"
    for _, b in ipairs(ordre) do
      local q = b.q
      if q and q.index and C_QuestLog.GetDistanceSqToQuest then
        local d2, ici = C_QuestLog.GetDistanceSqToQuest(q.id)
        local m = ici and B.Connu(d2) and d2 and math.sqrt(d2) or nil
        local avant = pas(q.loin) q.loin = m
        if pas(m) ~= avant then entete(b, q) end
        local n = math.floor((m or 1e6) / 40)
        if proche and n < rang then sale = true return end -- l'ordre change : la liste se refait
        rang = n
      end
    end
  end
  -- Remplit un bloc et rend sa hauteur.
  local function pose(b, q)
    local neuf = b.q == nil
    b.q = q
    b.coche:SetShown(q.finie or false)
    entete(b, q)
    b.titre:SetText(q.titre)
    if q.finie then b.titre:SetTextColor(OR[1], OR[2], OR[3]) else b.titre:SetTextColor(1, 1, 1) end
    local vise = q.suivie and GLACE or q.finie and OR
    b.trait:SetShown(vise and true or false) if vise then b.trait:SetVertexColor(vise[1], vise[2], vise[3]) end
    local y = 23
    for i, x in ipairs(q.lignes) do
      local l = b.lignes[i]
      if not l then l = creeLigne(b) b.lignes[i] = l end
      local compte = x.a and (x.pct and x.a .. " %" or x.a .. " / " .. x.b) or ""
      l.n:SetText(compte)
      l.t:SetWidth(L - (x.a and l.n:GetStringWidth() + 14 or 0))
      l.t:SetText(x.t)
      local h = math.ceil(l.t:GetStringHeight() or 15)
      local jauge = x.a and x.b and x.b > 1 and not x.fait
      local c = x.echec and B.ROUGE or x.or_ and OR
      if c then l.t:SetTextColor(c[1], c[2], c[3]) elseif x.fait then l.t:SetTextColor(.6, .67, .72) else l.t:SetTextColor(.9, .94, .96) end
      if x.fait then l.n:SetTextColor(.6, .67, .72) else l.n:SetTextColor(GLACE[1], GLACE[2], GLACE[3]) end
      l.fond:SetShown(jauge or false) l.jauge:SetShown(jauge or false) l.jauge:SetColorTexture(GLACE[1], GLACE[2], GLACE[3], .95)
      l:SetPoint("TOPLEFT", 0, -y) l:SetSize(L, h + (jauge and 6 or 0))
      l.eclat:SetSize(L * 1.25, h * 3.6)
      l.but = x.a and x.b and x.b > 0 and math.min(1, x.a / x.b) or 0
      -- Un compte qui monte se voit du coin de l'œil : la ligne s'éclaire et la jauge avance.
      if not neuf and l.nom == x.t and l.a and x.a and x.a > l.a then l.e = 1 elseif l.nom ~= x.t or neuf then l.v = l.but end
      l.nom, l.a = x.t, x.a
      l:Show()
      y = y + h + (jauge and 11 or 5)
    end
    for i = #q.lignes + 1, #b.lignes do b.lignes[i]:Hide() b.lignes[i].nom, b.lignes[i].a = nil, nil end
    b:SetSize(L, y)
    return y
  end

  -- Objets de quête : boutons protégés, posés à côté de la liste et non dedans. En combat, ils gardent leur place.
  local function bouton(i)
    if objets[i] then return objets[i] end
    local o = CreateFrame("Button", "BIGILUAObjetQuete" .. i, r, "SecureActionButtonTemplate")
    o:SetSize(36, 36) o:RegisterForClicks("AnyUp", "AnyDown") o:SetAttribute("type", "item")
    o.i = o:CreateTexture(nil, "ARTWORK") o.i:SetAllPoints() o.i:SetTexCoord(.08, .92, .08, .92)
    B.Masque(o, true, o.i) B.Bord(o, 6, 1, 1, 1, .35)
    o.n = B.Texte(o, 13, "RIGHT", "SemiBold") o.n:SetPoint("BOTTOMRIGHT", -2, 1)
    o.cd = CreateFrame("Cooldown", nil, o, "CooldownFrameTemplate") o.cd:SetAllPoints()
    o:SetScript("OnEnter", function(x) GameTooltip:SetOwner(x, "ANCHOR_LEFT") if x.index then GameTooltip:SetQuestLogSpecialItem(x.index) end GameTooltip:Show() end)
    o:SetScript("OnLeave", function() GameTooltip:Hide() end)
    objets[i] = o
    return o
  end
  local function poseObjets()
    if InCombatLockdown() then reste = true return end
    reste = nil
    local n = 0
    for _, b in ipairs(ordre) do
      local x = b.q.objet
      if x and b.vu then
        n = n + 1
        local o = bouton(n)
        o.index = b.q.index
        o.i:SetTexture(x[2]) o.n:SetText(x[3] and x[3] > 1 and x[3] or "")
        o:SetAttribute("item", x[1] and x[1]:match("(item:[%-%d:]+)") or nil)
        o:ClearAllPoints() o:SetPoint("TOPRIGHT", r, "TOPRIGHT", -DROITE - L - 18, HAUT - b.but + 2)
        if GetQuestLogSpecialItemCooldown and o.index then local a, d = GetQuestLogSpecialItemCooldown(o.index) if B.Connu(a) and B.Connu(d) and a and d then o.cd:SetCooldown(a, d) else o.cd:Clear() end end
        o:Show()
      end
    end
    for i = n + 1, #objets do objets[i]:Hide() end
  end

  -- La liste s'arrête avant le compteur relevé et avant un cadre de cible placé dessous.
  local function limite()
    local bas, e = BAS, B.Facteur("tailleSuivi", "suivi")
    if B.db.places.suivi then return bas end
    local sommet = B.compteurHaut or 0
    local t, p = B.Facteur("tailleCadres", "cible"), B.db.places.cible or { 0, 0 }
    local ecran = UIParent:GetWidth() * 1080 / math.max(1, UIParent:GetHeight())
    if (252 + B.db.cadreLarge) * t + p[1] > ecran / 2 - (DROITE + L + 12) * e then sommet = math.max(sommet, 332 * t + p[2]) end
    return math.max(120, math.min(bas, (1080 - 304 - sommet) / e - 14))
  end
  B.LimiteSuivi = limite
  B.echelles[#B.echelles + 1] = function() sale = true end
  local function fige() for _, o in ipairs(objets) do if o:IsShown() then return true end end end
  local plus = B.Texte(zone, 13.5, "RIGHT") plus:SetTextColor(.72, .79, .84)
  local plancher -- en combat, bas des lignes déjà placées
  local vieux, ailleurs = 0, false -- secondes depuis la dernière lecture ; autres suivis que des quêtes, sans évènement à eux
  local function maj()
    sale, vieux = false, 0
    local l = {}
    quetes(l)
    local n = #l
    autres(l)
    ailleurs = #l > n
    -- Combat : les objets de quête ne peuvent pas suivre, la liste garde donc son ordre.
    if InCombatLockdown() and fige() then
      local rang = {}
      for i, b in ipairs(ordre) do if b.q then rang[b.q.cle] = i end end
      for i, q in ipairs(l) do q.rang_ = rang[q.cle] or 1000 + i end
      table.sort(l, function(a, b) return a.rang_ < b.rang_ end)
    end
    -- Tant qu'un objet de quête ne peut pas bouger, aucune ligne ne prend la place d'une autre.
    local fixe, connus = InCombatLockdown() and fige(), {}
    if fixe then
      for _, b in ipairs(ordre) do if b.q then connus[b.q.cle] = true end if b.vu then plancher = math.max(plancher or 0, b.but + b:GetHeight() + 9) end end
    else plancher = nil debut = math.max(1, math.min(debut, #l)) end
    local vus, y, montre = {}, 0, 0
    local fond_ = limite()
    ordre = {}
    for i, q in ipairs(l) do
      local b = blocs[q.cle]
      if not b then b = cree() b.q = nil b.o, b.x, b.y = 0, 34, nil blocs[q.cle] = b end
      vus[q.cle] = true b.part = nil
      local h = pose(b, q)
      if fixe then
        if b.vu then y = b.but
          -- Un texte devenu plus long reste dans la hauteur qu'il avait.
          if b.reserve and h > b.reserve then h = b.reserve b:SetHeight(h) b:SetClipsChildren(true) end
        elseif not connus[q.cle] and montre < B.db.suiviMax and plancher + h <= fond_ then b.vu = true y = plancher plancher = y + h + 9 b.reserve = nil end
      else
        b:SetClipsChildren(false)
        b.vu = i >= debut and montre < B.db.suiviMax and (y + h <= fond_ or montre == 0)
        if i >= debut and not b.vu then y = fond_ end
      end
      if b.vu then
        b.but = y b.y = b.y or y y = y + h + 9 montre = montre + 1
        b:Show()
      end
      ordre[#ordre + 1] = b
    end
    for k, b in pairs(blocs) do if not vus[k] then b.part = true elseif not b.vu then b:Hide() b.y, b.o, b.x = nil, 0, 0 end end
    if not fixe then local suivant for i = #ordre, 1, -1 do local b = ordre[i] b.reserve = nil if b.vu then if suivant then b.reserve = suivant - b.but - 9 end suivant = b.but end end end
    local caches = #l - montre
    local bas = 0
    for _, b in ipairs(ordre) do if b.vu then bas = math.max(bas, b.but + b:GetHeight() + 9) end end
    plus:SetShown(caches > 0) plus:SetText("+ " .. caches .. (caches > 1 and " autres, à la molette" or " autre, à la molette")) plus:ClearAllPoints() plus:SetPoint("TOPRIGHT", 0, -bas)
    zone:SetHeight(math.max(1, bas + (caches > 0 and 18 or 0))) zone.nuit:SetShown(bas > 4)
    zone.plein = #l > 0
    poseObjets()
  end
  B.SuiviMaj = maj

  zone:EnableMouseWheel(true)
  zone:SetScript("OnMouseWheel", function(_, d) local n = #ordre if d < 0 and n > 0 and ordre[n].vu then return end if n > 1 and not (InCombatLockdown() and fige()) then debut = math.max(1, math.min(n, debut - d)) sale = true end end)
  local e, tic = CreateFrame("Frame"), 0
  for _, n in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED", "QUEST_TURNED_IN", "QUEST_AUTOCOMPLETE", "QUEST_POI_UPDATE", "PLAYER_MONEY", "PLAYER_REGEN_DISABLED", "ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_COOLDOWN" }) do pcall(e.RegisterEvent, e, n) end
  -- Combat de boss avec DBM : ses barres occupent la place de la liste, qui s'efface jusqu'à la fin. Le survol la ramène.
  local boss = false
  e:SetScript("OnEvent", B.Garde("suivi", function(_, n)
    if n == "ENCOUNTER_START" or n == "ENCOUNTER_END" then boss = n == "ENCOUNTER_START" and DBM ~= nil return end
    -- Le combat commence : les objets reprennent la souris tant que le jeu le permet encore.
    if n == "PLAYER_REGEN_DISABLED" then if InCombatLockdown() then return end e.sourd = false for _, o in ipairs(objets) do o:EnableMouse(true) end return end
    if n == "PLAYER_ENTERING_WORLD" then boss = false local _, t = IsInInstance() coupe = t == "arena" end
    if n == "BAG_UPDATE_COOLDOWN" then
      for _, o in ipairs(objets) do if o.index and o:IsVisible() and GetQuestLogSpecialItemCooldown then local a, d = GetQuestLogSpecialItemCooldown(o.index) if B.Connu(a) and B.Connu(d) then o.cd:SetCooldown(a, d) end end end
      return
    end
    if n == "PLAYER_REGEN_ENABLED" and not reste then return end
    -- Le repère de la traînée change souvent de place : la liste ne se refait que si la quête visée change.
    if n == "SUPER_TRACKING_CHANGED" then local v = B.QueteVisee() or 0 if v == e.visee then return end e.visee = v end
    sale = true
  end))
  local function range() if s:GetParent() ~= r.cave and not InCombatLockdown() then s:SetParent(r.cave) end end
  r.cave = CreateFrame("Frame") r.cave:Hide()
  range()
  local vu_, survol, cachee = 0, false, false
  -- Bord gauche de la liste à l'écran, tant qu'elle montre quelque chose : la petite carte se range à côté.
  function B.SuiviBord() if zone.nuit:IsShown() and r:IsVisible() and zone:GetLeft() and B.db.modes.suivi ~= "survol" then return zone:GetLeft() * zone:GetEffectiveScale(), zone:GetRight() * zone:GetEffectiveScale() end end
  e:SetScript("OnUpdate", B.Garde("suivi, image", function(_, dt)
    tic = tic + dt
    if tic > 1 then
      tic, vieux = 0, vieux + 1
      range()
      if vieux >= 5 or ailleurs or B.fenetre and B.fenetre:IsShown() then sale = true elseif not sale then distances() end
    end
    if sale then maj() end
    vu_ = vu_ - dt
    if vu_ <= 0 then vu_, survol, cachee = .1, zone:IsMouseOver(16, -16, -60, 16), B.Couvert(zone) end
    local v = B.Vise("suivi", 1, survol)
    if InCombatLockdown() and not survol and v > 0 then v = B.db.suiviCombat end
    if boss and not survol then v = 0 end
    if cachee then v = 0 end
    opac = B.Vers(opac, v, dt, 7)
    zone:SetAlpha(opac * B.Opacite("suivi") * (1 - (B.lanceurDeploye or 0)))
    -- Un objet caché ne prend pas les clics destinés à la fenêtre du dessus.
    if not InCombatLockdown() and cachee ~= e.sourd then e.sourd = cachee for _, o in ipairs(objets) do o:EnableMouse(not cachee) end end
    for _, o in ipairs(objets) do o:SetAlpha(cachee and 0 or math.max(opac, InCombatLockdown() and .85 or 0) * (1 - (B.lanceurDeploye or 0))) end
    for k, b in pairs(blocs) do
      if b.part then
        b.o, b.x = B.Vers(b.o, 0, dt, 9), B.Vers(b.x, 40, dt, 9)
        if b.o < .02 then b:Hide() b.part, b.q, b.y, b.vu, b.but, b.reserve = nil, nil, nil, nil, nil, nil for _, l in ipairs(b.lignes) do l.nom, l.a = nil, nil end blocs[k] = nil libres[#libres + 1] = b end
      elseif b.vu then b.o, b.x, b.y = B.Vers(b.o, 1, dt, 8), B.Vers(b.x, b.dessus and -5 or 0, dt, 11), B.Vers(b.y, b.but, dt, 11) end
      if b.y then
        if b.o ~= b.o_ then b.o_ = b.o b:SetAlpha(b.o) end
        -- Un bloc arrivé à sa place n'est plus reposé.
        if math.abs(b.x - (b.x_ or 99)) > .02 or math.abs(b.y - (b.y_ or -99)) > .02 then b.x_, b.y_ = b.x, b.y b:SetPoint("TOPRIGHT", b.x, -b.y) end
        for _, l in ipairs(b.lignes) do if l:IsShown() then
          l.v = B.Vers(l.v, l.but or 0, dt, 6) if math.abs(l.v - (l.v_ or -1)) > .0004 then l.v_ = l.v l.jauge:SetWidth(math.max(.01, L * l.v)) end
          if l.e then l.e = l.e - dt * 1.1 if l.e <= 0 then l.e = nil end l.eclat:SetAlpha((l.e or 0) * .75 * math.min(1, B.LUEUR)) end
        end end
      end
    end
  end))
  B.Note("suivi", "prêt")
end }
