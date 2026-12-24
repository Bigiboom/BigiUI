local _, B = ...
-- L'étape du guide en jeu : boussole, distance, consignes, et la suite. Au survol : retour, fait, et le détail complet.
-- Même place et même dessin que la flèche de BigiTools ; un seul des deux est à l'écran.
B.modules[#B.modules + 1] = { "panneau du guide", function()
  local G = B.Guides
  if B.Eteint("guides") then return end
  local LARGE, LIGNES = 350, 4
  local r = B.Racine("BIGILUAGuide", "tailleGuide", "guide")
  r:SetFrameStrata("MEDIUM")
  B.Poignee("guide", "Guide", r, "TOP", 0, -150, LARGE, 190)
  local f = CreateFrame("Frame", nil, r)
  f:SetPoint("TOP", 0, -150) f:SetSize(LARGE, 190) f:SetAlpha(0) f:Hide()
  B.cadreGuide = f
  local c, peint = B.Boussole(f) c:SetPoint("TOP")
  local function texte(taille, graisse, a, b, d)
    local t = B.Texte(f, taille, "CENTER", graisse) t:SetWidth(LARGE) t:SetTextColor(a, b, d) t:SetShadowColor(0, 0, 0, 1) t:SetShadowOffset(1, -1)
    if t.SetMaxLines then t:SetMaxLines(2) end
    return t
  end
  local function contour(t, taille, graisse) t:SetFont(graisse and B.POLICE:gsub("Medium", graisse) or B.POLICE, taille * B.CORPS, B.CONTOURJEU) end
  local dist = texte(21, "SemiBold", 1, 1, 1) contour(dist, 21, "SemiBold")
  local lignes = {}
  for i = 1, LIGNES do lignes[i] = texte(i == 1 and 17 or 15, nil, i == 1 and 1 or .8, i == 1 and 1 or .86, i == 1 and 1 or .9) contour(lignes[i], i == 1 and 17 or 15) end
  local suite = texte(14, nil, .8, .86, .9) contour(suite, 14)
  local eclat = B.Lumiere(f, "lueur", LARGE * 1.3, 90, B.OR, 1, "BACKGROUND") eclat:SetAlpha(0)

  local retour, fait = B.Bouton(f, 76, 26, "Retour", function() G.Retour() end), B.Bouton(f, 76, 26, "Fait", function() G.Fait() end, true)
  retour:SetPoint("RIGHT", c, "LEFT", -22, 0) fait:SetPoint("LEFT", c, "RIGHT", 22, 0)
  retour:SetAlpha(0) fait:SetAlpha(0) retour:Hide() fait:Hide()

  local function hexa(t) return ("|cff%02x%02x%02x"):format(t[1] * 255, t[2] * 255, t[3] * 255) end
  local OR, GLACE = hexa(B.OR), hexa(B.GLACE)
  local function dit(l)
    local t = l.text
    if l.need and l.have and l.need ~= 0 and not t:find("%d+%s*/%s*%d+") then t = ("%s %s%s/%s%s|r"):format(t, GLACE, l.have, l.need, l.unit or "") end
    return t
  end
  local montree, b
  -- Guillemets collés à leur mot : jamais seuls au bout ou au début d'une ligne.
  local function pose(t, s) t:SetText((s:gsub("« ", "«\194\160"):gsub(" »", "\194\160»"))) end
  -- Hauteur occupée, pour que la zone de souris suive les textes.
  local function ecrit()
    local e = G.Etat()
    if not G.Actif() or not e then return end
    local l = {}
    local apres
    if e.finished then
      l[1] = "Guide « " .. e.guide .. " » terminé."
      apres = "Clic ici : choisir la suite."
    else
      for _, x in ipairs(e.lines) do l[#l + 1] = dit(x) end
      for _, x in ipairs(e.also) do l[#l + 1] = "|cffccdbe6En chemin :|r " .. dit(x) end
      if e.next and e.lines[1] and e.next ~= e.lines[1].text then apres = "Ensuite : " .. e.next end
    end
    local y = c:IsShown() and 87 or 4
    dist:ClearAllPoints() dist:SetPoint("TOP", 0, -y)
    if (dist:GetText() or "") ~= "" then y = y + 27 end
    for i, t in ipairs(lignes) do
      t:SetShown(l[i] ~= nil)
      if l[i] then
        pose(t, i == LIGNES and #l > LIGNES and "|cffccdbe6et " .. #l - LIGNES + 1 .. " autres, au survol|r" or l[i])
        t:ClearAllPoints() t:SetPoint("TOP", 0, -y) y = y + (t:GetStringHeight() or 16) + 5
      end
    end
    suite:SetShown(apres ~= nil)
    if apres then pose(suite, apres) suite:ClearAllPoints() suite:SetPoint("TOP", 0, -y) y = y + (suite:GetStringHeight() or 14) + 5 end
    f:SetHeight(y)
    if b then b:SetSize(e.finished and LARGE or 82, e.finished and y or 82) end
    -- Étape franchie : la nouvelle consigne s'éclaire un instant.
    local cle = (e.guide or "") .. ":" .. tostring(e.i or "fin")
    if montree and montree ~= cle and B.db.anims then
      eclat:ClearAllPoints() eclat:SetPoint("CENTER", lignes[1])
      B.Tween(f, "m_e", 1, 0, 1.1, function(_, v) eclat:SetAlpha(v * .4 * (B.LUEUR or 1)) end)
      B.Tween(f, "m_t", 0, 1, .35, function(_, v) for _, t in ipairs(lignes) do t:SetAlpha(v) end suite:SetAlpha(v) end)
    end
    montree = cle
  end
  local function detail()
    local e, p = G.Etat(), G.Plan()
    if not e or not p then return end
    GameTooltip:SetOwner(f, "ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("TOPRIGHT", f, "TOPLEFT", -14, 0)
    GameTooltip:SetText(p.title, 1, 1, 1)
    if e.finished then GameTooltip:AddLine("Terminé", B.OR[1], B.OR[2], B.OR[3])
    else
      GameTooltip:AddLine("Étape " .. e.index .. " sur " .. e.total .. (e.zone and " · " .. e.zone or ""), .7, .78, .84)
      for _, x in ipairs(e.lines) do GameTooltip:AddLine(dit(x), 1, 1, 1, true) end
      for _, x in ipairs(e.also) do GameTooltip:AddLine("En chemin : " .. dit(x), .85, .9, .94, true) end
      for _, x in ipairs(e.notes) do GameTooltip:AddLine(x, B.OR[1], B.OR[2], B.OR[3], true) end
      if e.next then GameTooltip:AddLine("Ensuite : " .. e.next, .7, .78, .84, true) end
    end
    GameTooltip:AddLine("Clic : les guides", .7, .78, .84) GameTooltip:AddLine("Clic droit : actions", .7, .78, .84)
    GameTooltip:Show()
  end
  -- Seule la boussole prend la souris : le monde reste cliquable derrière les textes.
  b = CreateFrame("Button", nil, f)
  b:SetSize(82, 82) b:SetPoint("TOP") b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", B.Garde("guide, clic", function(_, bouton)
    if bouton == "RightButton" then
      MenuUtil.CreateContextMenu(b, function(_, m)
        local p = G.Plan()
        if not p then return end
        m:CreateTitle(p.title)
        m:CreateButton("Étape faite", function() G.Fait() end)
        m:CreateButton("Étape précédente", function() G.Retour() end)
        m:CreateButton("Choisir un autre guide", function() B.PageGuides() end)
        m:CreateButton("Arrêter le guide", function() G.Arrete() end)
      end)
    elseif B.PageGuides then B.PageGuides(G.Plan() and G.Plan().id) end
  end))
  b:SetScript("OnEnter", B.Garde("guide, survol", detail))
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)

  G.Abonne(function() ecrit() end)
  B.echelles[#B.echelles + 1] = function() ecrit() end
  local o, tic, couvert, sur, tenu, zone, vs = 0, 9, false, false, 0, nil, 0
  local function cap()
    local e = G.Etat()
    local x, y, reste, px, py = G.Cap()
    local face = GetPlayerFacing and GetPlayerFacing()
    local s
    local _, v = G.But()
    if not e or e.finished then s = ""
    elseif v and v.now then s = OR .. v.text .. "|r"
    elseif UnitOnTaxi("player") then s = "|cffccdbe6En vol|r"
    elseif not px then
      if e.target and not UnitPosition("player") then s = "|cffccdbe6Pas de position ici|r"
      elseif e.target then s = "|cffccdbe6Autre continent" .. (e.zone and " : " .. e.zone or "") .. "|r" else s = "" end
    else
      local but = G.But()
      local arrive = reste <= math.max(6, math.min(but.r, 15))
      if e.hunt and not v and reste <= 40 then s = GLACE .. "Zone de chasse|r · " .. e.hunt arrive = true
      elseif arrive then s = GLACE .. "Sur place|r"
      else s = reste >= 1000 and ("%.1f km"):format(reste / 1000):gsub("%.", ",") or ("%d m"):format(math.floor(reste + .5)) end
      if v and v.text then s = s .. "  " .. OR .. v.text .. "|r" end
      if B.Connu(face) and face then
        local a = (math.atan2(y - py, x - px) - face + math.pi) % (2 * math.pi) - math.pi
        peint(a, reste, arrive)
        return s
      end
    end
    peint()
    return s
  end
  local avant, boussole
  f:SetScript("OnUpdate", B.Garde("guide, image", function(_, dt)
    local s = cap()
    if s ~= avant or c:IsShown() ~= boussole then
      local vide = (s == "") ~= ((avant or "") == "")
      avant = s dist:SetText(s)
      if vide or c:IsShown() ~= boussole then boussole = c:IsShown() ecrit() end
    end
  end))
  local veille = CreateFrame("Frame")
  veille:SetScript("OnUpdate", B.Garde("guide, présence", function(_, dt)
    local actif = G.Actif() and G.Etat() ~= nil
    if not actif and o == 0 then return end
    tic = tic + dt
    if tic > .1 then
      if tic > 5 or not zone or zone > .5 then zone = 0 ecrit() end
      tic, zone, couvert, sur = 0, zone + .1, B.Couvert(f), f:IsShown() and f:IsMouseOver(8, -8, -8, 8)
    end
    local but = actif and not couvert and not B.roueVue and B.Vise("guide", 1, sur) or 0
    if InCombatLockdown() and not sur then but = math.min(but, B.db.guideCombat) end
    o = B.Vers(o, but, dt, but > o and 6 or 12)
    if o < .01 and but == 0 then o = 0 end
    f:SetShown(o > 0)
    f:SetAlpha(o * B.Opacite("guide") * (1 - (B.dialogueVu or 0)))
    vs = B.Vers(vs, sur and 1 or 0, dt, 12)
    for _, x in ipairs({ retour, fait }) do x:SetShown(vs > .03) x:SetAlpha(vs) end
  end))
end }
-- Le cadre du guide affiché, pour ce qui se range autour.
function B.CadreGuide()
  if B.cadreGuide and B.cadreGuide:IsShown() then return B.cadreGuide end
  if BigiToolsGuideFrame and BigiToolsGuideFrame:IsShown() then return BigiToolsGuideFrame end
end
