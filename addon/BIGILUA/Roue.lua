local _, B = ...
local AB = C_ActionBar
local COTE, TAILLE = 720, 46
local roue, bouton, tete, icones, textes, compte = nil, nil, nil, {}, {}, 0
local bornes = {}

-- Une place de la roue : un emplacement de barre, ou un écran ({ clic, image, nom }) en mode manette.
local function famille(slot)
  local t, id = GetActionInfo(slot)
  if t == "item" then return "Objets" elseif t == "macro" then return "Macros" elseif t == "summonmount" or t == "companion" then return "Montures" end
  local n = t == "spell" and C_Spell.GetSpellName(id) or ""
  if n:find("^Portail") or n:find("^Téléportation") then return "Portails" end
  return "Sorts"
end

-- Combien d'icônes tiennent dans une part d'angle a, couronne par couronne.
local R0, DR, PAS = 118, 50, 49
local function places(a, k) return math.max(1, math.floor(a * (R0 + (k - 1) * DR) / PAS + .001)) end
local function tient(n, a, couronnes)
  local t = 0
  for k = 1, couronnes do t = t + places(a, k) end
  return t >= n
end

-- La roue contient tout ce qui est posé sur les barres sans avoir de touche, une seule fois chacun.
function B.RoueRemplit()
  if not roue then return end
  if InCombatLockdown() then B.roueARefaire = true return end
  local pris, vus, fam, ordre = {}, {}, {}, {}
  -- À la manette : les écrans d'abord, puis ce que la croix ne montre pas.
  if B.manette then
    local e = B.Manette.Ecrans()
    if #e > 0 then fam["Écrans"], ordre[1] = e, "Écrans" end
    B.Manette.Pris(vus)
  else for _, p in pairs(B.pages or {}) do for _, e in pairs(p) do
    pris[e.slot] = true
    local t, id = GetActionInfo(e.slot)
    if t then vus[t .. ":" .. tostring(id)] = true end
  end end end
  for _, b in ipairs(B.BARRES) do
    for s = b[2], b[2] + 11 do
      if not pris[s] and AB.HasAction(s) then
        local t, id = GetActionInfo(s)
        local cle = tostring(t) .. ":" .. tostring(id)
        if not vus[cle] then
          vus[cle] = true
          local f = famille(s)
          if not fam[f] then fam[f] = {} ordre[#ordre + 1] = f end
          table.insert(fam[f], s)
        end
      end
    end
  end
  -- Les familles d'une ou deux icônes sont regroupées.
  local petites = {}
  for _, f in ipairs(ordre) do if #fam[f] < 3 then petites[#petites + 1] = f end end
  if #petites > 1 then
    local divers, garde = {}, {}
    for _, f in ipairs(ordre) do
      if #fam[f] < 3 then for _, s in ipairs(fam[f]) do divers[#divers + 1] = s end fam[f] = nil else garde[#garde + 1] = f end
    end
    fam.Divers, garde[#garde + 1] = divers, "Divers"
    ordre = garde
  end
  -- Le moins de couronnes possible, et à chaque famille l'angle dont elle a besoin.
  local ecart, angles, couronnes, somme = #ordre > 1 and .22 or 0, {}, 0, nil
  repeat
    couronnes, somme = couronnes + 1, 0
    for i, f in ipairs(ordre) do
      local a = .05
      while a < 6.28 and not tient(#fam[f], a, couronnes) do a = a + .02 end
      angles[i], somme = math.max(a, PAS / R0), somme + math.max(a, PAS / R0) + ecart
    end
  until somme <= 2 * math.pi or couronnes == 5
  compte = 0
  for _, i in ipairs(icones) do i:Hide() end
  for _, t in ipairs(textes) do t:Hide() end
  -- La place qui reste élargit chaque famille : la roue fait le tour complet.
  local libre = 2 * math.pi - #ordre * ecart
  for i = 1, #ordre do angles[i] = angles[i] * libre / (somme - #ordre * ecart) end
  local a0 = math.pi / 2 + (angles[1] or 0) / 2
  for k, f in ipairs(ordre) do
    local centre, l, i, c = a0 - angles[k] / 2, fam[f], 1, 1
    a0 = a0 - angles[k] - ecart
    while i <= #l do
      local rayon = R0 + (c - 1) * DR
      local n = math.min(#l - i + 1, places(angles[k], c))
      for j = 0, n - 1 do
        local a = centre - (j - (n - 1) / 2) * PAS / rayon
        compte = compte + 1
        local ic = icones[compte]
        if not ic then
          ic = CreateFrame("Frame", nil, roue)
          ic.t = ic:CreateTexture(nil, "ARTWORK")
          ic.t:SetAllPoints()
          ic.t:SetTexCoord(.07, .93, .07, .93)
          B.Rond(ic.t)
          ic.fd = B.Image(ic, "rond", nil, "BACKGROUND") ic.fd:SetAllPoints() ic.fd:SetVertexColor(.03, .045, .062, .94)
          ic.g = B.Image(ic, "user", 22, "ARTWORK") ic.g:SetPoint("CENTER")
          ic.a = B.Image(ic, "anneau", nil, "OVERLAY")
          ic.a:SetPoint("TOPLEFT", -3, 3)
          ic.a:SetPoint("BOTTOMRIGHT", 3, -3)
          ic.n = B.Texte(ic, 13, "RIGHT")
          ic.n:SetPoint("BOTTOMRIGHT", 3, -2)
          icones[compte] = ic
        end
        ic.x, ic.y, ic.slot, ic.s, ic.f = math.cos(a) * rayon, math.sin(a) * rayon, l[i + j], TAILLE, k
        local ecran = type(ic.slot) == "table" and ic.slot or nil
        ic.ecran = ecran
        ic.g:SetShown(ecran ~= nil) ic.t:SetShown(ecran == nil)
        if ecran then ic.g:SetTexture(B.IMG .. ecran.image) else ic.t:SetTexture(AB.GetActionTexture(ic.slot)) end
        ic:Show()
        bouton:SetAttribute("x" .. compte, ic.x)
        bouton:SetAttribute("y" .. compte, ic.y)
        bouton:SetAttribute("s" .. compte, not ecran and ic.slot or nil)
        bouton:SetAttribute("c" .. compte, ecran and ecran.clic or nil)
      end
      i, c = i + n, c + 1
    end
    local rt = R0 + (c - 2) * DR + 38
    local t = textes[k] or B.Texte(roue, 18, "CENTER", "SemiBold")
    textes[k] = t
    t:SetText(f)
    t:ClearAllPoints()
    t:SetPoint("CENTER", roue, "CENTER", math.cos(centre) * (rt + 24), math.sin(centre) * rt)
    t:Show()
  end
  -- Une ligne de points sépare les familles : chaque direction appartient à une seule.
  for _, p in ipairs(bornes) do p:Hide() end
  if #ordre > 1 then
    local a, n = math.pi / 2 + (angles[1] or 0) / 2 + ecart / 2, 0
    for k = 1, #ordre do
      for j = 0, 6 do
        n = n + 1
        local p = bornes[n] or B.Image(roue, "rond", 4) bornes[n] = p
        local d = R0 - 34 + j * ((couronnes - 1) * DR + 56) / 6
        p:SetVertexColor(.7, .8, .86, .34) p:ClearAllPoints() p:SetPoint("CENTER", roue, "CENTER", math.cos(a) * d, math.sin(a) * d) p:Show()
      end
      a = a - angles[k] - ecart
    end
  end
  bouton:SetAttribute("compte", compte)
  roue.rayon = R0 + (couronnes - 1) * DR + 12
  bouton:SetAttribute("rayon", roue.rayon)
  B.familles = ordre
  B.Note("roue", compte .. " actions, " .. #ordre .. " familles, " .. couronnes .. " couronnes")
end

function B.RoueTouche()
  if InCombatLockdown() then return end
  ClearOverrideBindings(tete)
  SetOverrideBindingClick(tete, true, B.db.roue, "BIGILUARoue", "LeftButton")
  local pad = B.manette and B.Manette.ToucheRoue()
  if pad then SetOverrideBindingClick(tete, true, pad, "BIGILUARoue", "LeftButton") end
end

B.modules[#B.modules + 1] = { "roue", function()
  local racine = B.Racine("BIGILUARacineRoue", "tailleRoue")
  tete = CreateFrame("Frame", "BIGILUATeteRoue", racine, "SecureHandlerBaseTemplate")
  roue = CreateFrame("Frame", "BIGILUACadreRoue", racine, "SecureHandlerBaseTemplate")
  roue:SetSize(COTE, COTE)
  roue:SetPoint("CENTER")
  roue:SetFrameStrata("DIALOG")
  roue:SetClampedToScreen(true)
  roue:EnableMouse(false)
  roue:Hide()
  local fond = B.Image(roue, "halo", 900, "BACKGROUND")
  fond:SetPoint("CENTER")
  fond:SetVertexColor(.01, .02, .04, .9)
  roue.nom = B.Texte(roue, 18, "CENTER")
  roue.nom:SetPoint("CENTER")
  roue.nom:SetWidth(160)
  roue.aide = B.Texte(roue, 14, "CENTER") roue.aide:SetPoint("CENTER", 0, -26) roue.aide:SetWidth(170) roue.aide:SetTextColor(.72, .79, .84)

  bouton = CreateFrame("Button", "BIGILUARoue", racine, "SecureActionButtonTemplate")
  bouton:SetSize(1, 1)
  bouton:SetPoint("BOTTOMLEFT")
  bouton:RegisterForClicks("AnyDown", "AnyUp")
  bouton:SetAttribute("useOnKeyDown", false) -- l'action part au relâchement
  tete:SetFrameRef("roue", roue)
  -- Appui : la roue s'ouvre sous la souris. Relâchement : l'action visée part. Tout est en code sécurisé, donc valable en combat.
  tete:WrapScript(bouton, "OnClick", [[
    local roue = owner:GetFrameRef("roue")
    self:SetAttribute("type", nil)
    if down then
      roue:ClearAllPoints()
      -- À la manette, la roue s'ouvre au centre de l'écran et se vise au stick droit.
      if self:GetAttribute("manette") then roue:SetPoint("CENTER", "$screen", "CENTER", 0, 0) else roue:SetPoint("CENTER", "$cursor") end
      roue:Show()
      return
    end
    local mx, my, large, garde = nil, nil, 28 * 28, nil
    if self:GetAttribute("manette") then
      local e = GetGamePadState()
      local b = e and e.sticks and e.sticks[self:GetAttribute("stick") or 2]
      if b and b.len > .35 then mx, my, large = b.x * self:GetAttribute("rayon"), b.y * self:GetAttribute("rayon"), 1000000 else garde = self:GetAttribute("garde") end
    else
      mx, my = roue:GetMousePosition()
      if mx then mx, my = (mx - .5) * ]] .. COTE .. [[, (my - .5) * ]] .. COTE .. [[ end
    end
    if garde then mx, my = self:GetAttribute("x" .. garde), self:GetAttribute("y" .. garde) end
    if roue:IsShown() and mx then
      local mieux, choix = large, nil
      for i = 1, self:GetAttribute("compte") or 0 do
        local dx, dy = mx - self:GetAttribute("x" .. i), my - self:GetAttribute("y" .. i)
        local d = dx * dx + dy * dy
        if d < mieux then mieux, choix = d, i end
      end
      local ecran = choix and self:GetAttribute("c" .. choix)
      if ecran then
        self:SetAttribute("type", "macro")
        self:SetAttribute("macrotext", ecran)
      elseif choix then
        self:SetAttribute("type", "action")
        self:SetAttribute("action", self:GetAttribute("s" .. choix))
      end
    end
    roue:Hide()
  ]])
  roue.pas_ = {} for k = 1, 5 do local p = B.Image(roue, "rond", 5 + k) p:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3], .35 + k * .12) p:Hide() roue.pas_[k] = p end
  roue:SetScript("OnShow", function(s) s.t = GetTime() for i = 1, compte do icones[i].n:SetText(not icones[i].ecran and AB.IsConsumableAction(icones[i].slot) and AB.GetActionDisplayCount(icones[i].slot) or "") end if InCombatLockdown() then B.Note("roue en combat", "ouverte") end end)
  roue:SetScript("OnUpdate", B.Garde("dessin de la roue", function(s, dt)
    local mx, my = B.Souris(s)
    mx, my = mx - COTE / 2, my - COTE / 2
    local large = 28 * 28
    if B.manette then
      local x, y, l = B.Manette.Stick()
      if l > .35 then mx, my, large = x * s.rayon, y * s.rayon, 1e6 else mx, my, large = 0, 0, 1 end
    end
    local o = 1 - (1 - math.min(1, (GetTime() - (s.t or 0)) / .18)) ^ 3
    s:SetAlpha(o)
    local mieux, vise, rang = large, nil, nil
    for i = 1, compte do local c = icones[i] local d = (mx - c.x) ^ 2 + (my - c.y) ^ 2 if d < mieux then mieux, vise, rang = d, c, i end end
    if B.manette then
      if vise and vise ~= s.avant then B.Manette.Vibre(.3, .015) end
      s.avant = vise
      -- Le stick revient souvent au centre un instant avant le bouton : hors combat, le dernier choix tient un quart de seconde.
      if vise then s.quand = GetTime() end
      if not InCombatLockdown() then
        local g = vise and rang or GetTime() - (s.quand or -9) < .25 and s.gardeC or nil
        if g ~= s.gardeC then s.gardeC = g bouton:SetAttribute("garde", g) end
        if not vise and g then vise = icones[g] end
      end
    end
    for i = 1, compte do
      local c = icones[i]
      c.s = B.Vers(c.s, c == vise and 64 or TAILLE, dt, 20)
      c:SetSize(c.s, c.s)
      c:ClearAllPoints()
      c:SetPoint("CENTER", s, "CENTER", c.x * (.6 + .4 * o), c.y * (.6 + .4 * o))
      c:SetFrameLevel(s:GetFrameLevel() + (c == vise and 9 or 2))
      -- La famille visée reste claire, les autres s'effacent.
      c.al = B.Vers(c.al or 1, (not vise or vise.f == c.f) and 1 or .6, dt, 14)
      c:SetAlpha(c.al)
      c.a:SetAlpha(c == vise and 1 or .22)
    end
    -- Un trajet de points relie le centre à l'action visée : la direction se lit sans chercher l'icône.
    for k = 1, 5 do
      local p = s.pas_[k]
      if vise then
        local d = math.sqrt(vise.x ^ 2 + vise.y ^ 2)
        local t = (62 + (d - 104) * (k - 1) / 4) / math.max(1, d)
        p:ClearAllPoints() p:SetPoint("CENTER", s, "CENTER", vise.x * t, vise.y * t)
      end
      p:SetShown(vise ~= nil)
    end
    for k in ipairs(B.familles) do textes[k]:SetAlpha((not vise or vise.f == k) and 1 or .3) end
    local n = ""
    if vise and vise.ecran then n = vise.ecran.nom elseif vise then
      local t, id = GetActionInfo(vise.slot)
      n = t == "spell" and C_Spell.GetSpellName(id) or t == "item" and C_Item.GetItemNameByID(id) or AB.GetActionText(vise.slot) or ""
    end
    s.nom:SetText(n)
    s.aide:SetText(B.manette and (vise and "Relâcher pour choisir" or "Incliner le stick pour viser") or "")
  end))
  -- Le stick droit vise au lieu de tourner la caméra tant que la roue est ouverte.
  roue:EnableGamePadStick(true)
  roue:SetScript("OnGamePadStick", function(_, stick) return stick ~= "Camera" end)
  roue:HookScript("OnHide", function(s) s.gardeC, s.avant, s.quand = nil, nil, nil if not InCombatLockdown() then bouton:SetAttribute("garde", nil) end end)
  local e = CreateFrame("Frame")
  e:RegisterEvent("PLAYER_REGEN_ENABLED")
  e:RegisterEvent("PLAYER_ENTERING_WORLD")
  e:SetScript("OnEvent", B.Garde("roue", function(_, n) if B.roueARefaire or n == "PLAYER_ENTERING_WORLD" then B.roueARefaire = false B.RoueRemplit() end end))
  B.RoueRemplit()
  B.RoueTouche()
end }
