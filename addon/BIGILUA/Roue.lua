local _, B = ...
local AB = C_ActionBar
local COTE, TAILLE = 720, 46
local roue, bouton, tete, icones, disques, textes, compte = nil, nil, nil, {}, {}, {}, 0
local bornes = {}

-- Une place de la roue : un emplacement de barre, un écran ({ clic, image, nom }) en mode manette, ou un sort tiré d'un menu ({ clic, icone, nom }).
local function famille(slot)
  local t, id = GetActionInfo(slot)
  if t == "flyout" then return id >= 248 and id <= 251 and "Portails" or "Sorts" end
  if t == "item" then return "Objets" elseif t == "macro" then return "Macros" elseif t == "summonmount" or t == "companion" then return "Montures" end
  local n = t == "spell" and C_Spell.GetSpellName(id) or ""
  if n:find("^Portail") or n:find("^Portal") or n:find("^Téléportation") or n:find("^Teleport") then return "Portails" end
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

local function pastille(liste, n)
  local ic = liste[n]
  if ic then return ic end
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
  -- Nom de l'action, du côté extérieur de la couronne.
  ic.nom_ = B.Texte(ic, 16) ic.nom_:SetWordWrap(false) ic.nom_:Hide()
  liste[n] = ic
  return ic
end
local function garnit(ic, contenu, base, glyphe)
  local ecran = type(contenu) == "table" and contenu or nil
  ic.slot, ic.ecran, ic.base, ic.s = contenu, ecran, base, base
  local dessin = ecran and ecran.image
  ic.g:SetSize(glyphe, glyphe) ic.g:SetShown(dessin ~= nil) ic.t:SetShown(dessin == nil)
  if dessin then ic.g:SetTexture(B.IMG .. dessin) else ic.t:SetTexture(ecran and ecran.icone or not ecran and B.IconeAction(contenu) or nil) end
  ic:Show()
end
local function nomDe(c)
  if c.ecran then return c.ecran.nom end
  return B.NomAction(c.slot) or ""
end
-- À l'étape 2, chaque action porte son nom : rien à deviner à partir de l'icône.
local function nomme(etage)
  for i = 1, compte do
    local c = icones[i]
    local v = etage and etage > 0 and c.f == etage and B.db.manetteRoueNoms
    c.nom_:SetShown(v and true or false)
    if v then
      c.nom_:SetText(nomDe(c)) c.nom_:ClearAllPoints()
      if math.abs(c.x) < 20 then c.nom_:SetJustifyH("CENTER") c.nom_:SetSize(240, 20) c.nom_:SetPoint(c.y > 0 and "BOTTOM" or "TOP", c, c.y > 0 and "TOP" or "BOTTOM", 0, c.y > 0 and 8 or -8)
      else local d = c.x > 0 c.nom_:SetJustifyH(d and "LEFT" or "RIGHT") c.nom_:SetSize(200, 20) c.nom_:SetPoint(d and "LEFT" or "RIGHT", c, d and "RIGHT" or "LEFT", d and 12 or -12, 0) end
    end
  end
end
local function attribue(n, ic)
  bouton:SetAttribute("x" .. n, ic.x)
  bouton:SetAttribute("y" .. n, ic.y)
  bouton:SetAttribute("f" .. n, ic.f)
  bouton:SetAttribute("s" .. n, not ic.ecran and ic.slot or nil)
  bouton:SetAttribute("c" .. n, ic.ecran and ic.ecran.clic or nil)
end

-- À la manette : une couronne de familles, puis une couronne d'actions. Douze directions au plus, donc trente degrés pour chacune.
local RP, PARTS = 172, 12
local function parEtages(ordre, fam)
  local noms, listes = {}, {}
  for _, f in ipairs(ordre) do
    for d = 1, #fam[f], PARTS do
      local l = {}
      for i = d, math.min(#fam[f], d + PARTS - 1) do l[#l + 1] = fam[f][i] end
      noms[#noms + 1], listes[#listes + 1] = d == 1 and f or f .. " " .. (d - 1) / PARTS + 1, l
    end
  end
  compte = 0
  for k, l in ipairs(listes) do
    local a = math.pi / 2 - (k - 1) * 2 * math.pi / #listes
    local d = pastille(disques, k)
    d.x, d.y, d.f = math.cos(a) * RP, math.sin(a) * RP, k
    garnit(d, noms[k] == "Écrans" and { image = "grille" } or l[1], 92, 38)
    bouton:SetAttribute("fx" .. k, d.x) bouton:SetAttribute("fy" .. k, d.y)
    local t = textes[k] or B.Texte(roue, 18, "CENTER", "SemiBold")
    textes[k] = t t:SetText(noms[k]) t:ClearAllPoints() t:SetPoint("TOP", d, "BOTTOM", 0, -6) t:Show()
    for i, contenu in ipairs(l) do
      local b = math.pi / 2 - (i - 1) * 2 * math.pi / #l
      compte = compte + 1
      local ic = pastille(icones, compte)
      ic.x, ic.y, ic.f = math.cos(b) * RP, math.sin(b) * RP, k
      garnit(ic, contenu, 68, 30)
      attribue(compte, ic)
    end
  end
  for _, p in ipairs(bornes) do p:Hide() end
  roue.rayon = RP
  bouton:SetAttribute("compte", compte) bouton:SetAttribute("rayon", RP)
  bouton:SetAttribute("fcompte", #listes) bouton:SetAttribute("etages", true)
  B.familles = noms
  B.Note("roue", compte .. " actions, " .. #listes .. " familles, en deux étapes")
end

-- La roue contient tout ce qui est posé sur les barres sans avoir de touche, une seule fois chacun.
function B.RoueRemplit()
  if not roue then return end
  if InCombatLockdown() then B.roueARefaire = true return end
  local pris, vus, fam, ordre, doubles = {}, {}, {}, {}, {}
  -- À la manette : les écrans d'abord, puis ce que la croix ne montre pas.
  if B.manette then
    local e = B.Manette.Ecrans()
    if #e > 0 then fam["Écrans"], ordre[1] = e, "Écrans" end
    B.Manette.Pris(vus)
  else for _, p in pairs(B.pages or {}) do for _, e in pairs(p) do
    pris[e.slot] = true
    local cle = B.CleAction(e.slot)
    if cle then vus[cle] = true end
  end end end
  for _, b in ipairs(B.BARRES) do
    for s = b[2], b[2] + 11 do
      if not pris[s] and AB.HasAction(s) then
        local cle, t, id = B.CleAction(s)
        cle = cle or "nil"
        if not vus[cle] then
          vus[cle] = true
          local f = famille(s)
          if not fam[f] then fam[f] = {} ordre[#ordre + 1] = f end
          -- Un menu de sorts : chacun de ses sorts prend sa place dans la roue.
          local l = t == "flyout" and B.SortsVolet and B.SortsVolet(id) or {}
          if #l == 0 then table.insert(fam[f], s) end
          for _, d in ipairs(l) do
            local k = "spell:" .. d.sort
            if not vus[k] then vus[k] = true table.insert(fam[f], { clic = "/cast " .. d.nom, icone = C_Spell.GetSpellTexture(d.vu), nom = d.nom, depuis = s }) end
          end
        else doubles[s] = true end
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
  -- La fenêtre des réglages montre ce contenu et permet de le changer.
  B.roueContenu, B.roueDoubles = {}, doubles
  for _, f in ipairs(ordre) do
    local l, mis = {}, {}
    for _, s in ipairs(fam[f]) do if type(s) == "table" then s = s.depuis end if s and not mis[s] then mis[s] = true l[#l + 1] = s end end
    if #l > 0 then table.insert(B.roueContenu, { nom = f, l = l }) end
  end
  if B.RoueChange then B.RoueChange() end
  -- Contenu inchangé : rien n'est refait, et une roue ouverte le reste. Un simple changement de touche ne la ferme pas.
  local signe = { tostring(B.manette), B.db.manetteRoueVue }
  for _, f in ipairs(ordre) do
    signe[#signe + 1] = f
    for _, s in ipairs(fam[f]) do
      if type(s) == "table" then signe[#signe + 1] = s.clic else signe[#signe + 1] = s .. tostring((B.CleAction(s))) end
    end
  end
  signe = table.concat(signe, ";")
  if signe == roue.signe_ then return end
  roue.signe_ = signe
  for _, l in ipairs({ icones, disques, textes }) do for _, i in ipairs(l) do i:Hide() end end
  -- Refaite pendant qu'elle est ouverte, la roue se ferme : ce qui était visé a changé de place.
  roue:Hide()
  bouton:SetAttribute("etage", nil) bouton:SetAttribute("garde", nil)
  if B.manette and B.db.manetteRoueVue ~= "dense" and #ordre > 0 then return parEtages(ordre, fam) end
  bouton:SetAttribute("etages", nil)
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
        local ic = pastille(icones, compte)
        ic.x, ic.y, ic.f = math.cos(a) * rayon, math.sin(a) * rayon, k
        garnit(ic, l[i + j], TAILLE, 22)
        attribue(compte, ic)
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

-- Première connexion : une touche déjà choisie par le joueur pour autre chose n'est pas prise. T n'a que « Attaquer la cible » au départ.
local function touchePrise(k) local a = GetBindingAction(k) or "" return a ~= "" and not (k == B.DEFAUTS.roue and a == "ATTACKTARGET") and not a:find("BIGILUARoue", 1, true) end
local neuve = -math.huge -- heure de la toute première connexion ; la touche reste vérifiée pendant une minute
local function premiereTouche()
  if GetTime() - neuve > 60 or B.db.roue ~= B.DEFAUTS.roue or not touchePrise(B.db.roue) then return end
  for _, m in ipairs({ "", "SHIFT-", "CTRL-", "ALT-" }) do for _, k in ipairs({ "H", "G", "Y", "T", "U", "J", "N", "F6", "F7", "F8" }) do
    if not touchePrise(m .. k) then B.db.roue = m .. k B.Note("roue", "T est déjà prise : touche " .. m .. k) return end
  end end
end
-- Les raccourcis du joueur peuvent arriver après la connexion : la touche est revue à ce moment-là.
local function verifieTouche() local avant = B.db.roue premiereTouche() if B.db.roue ~= avant then B.RoueTouche() end end
function B.RoueTouche()
  if not roue or InCombatLockdown() then return end
  roue:Hide()
  ClearOverrideBindings(tete)
  -- Un sort ou un objet est survolé : la touche l'ajoute à la roue au lieu de l'ouvrir.
  SetOverrideBindingClick(tete, true, B.db.roue, B.roueSurvol and "BIGILUARoueAjout" or "BIGILUARoue", "LeftButton")
  local pad = B.manette and B.Manette.ToucheRoue()
  B.roueBouton = pad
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
  -- Appui : la roue s'ouvre sous la souris. Au clavier, elle reste tant que la touche est tenue, chaque clic lance une action, et relâcher la ferme.
  -- À la manette, relâcher lance l'action visée. Tout est en code sécurisé, donc valable en combat.
  tete:WrapScript(bouton, "OnClick", [[
    local roue = owner:GetFrameRef("roue")
    self:SetAttribute("type", nil)
    local etages = self:GetAttribute("etages")
    if down then
      -- Deuxième appui : la famille choisie est déjà affichée.
      if etages and roue:IsShown() then return end
      self:SetAttribute("neuf", nil)
      self:SetAttribute("etage", etages and (self:GetAttribute("fcompte") == 1 and 1 or 0) or nil)
      roue:ClearAllPoints()
      -- À la manette, la roue s'ouvre au centre de l'écran et se vise au stick droit.
      if self:GetAttribute("manette") then roue:SetPoint("CENTER", "$screen", "CENTER", 0, 0) else roue:SetPoint("CENTER", "$cursor") end
      roue:Show()
      return
    end
    if not self:GetAttribute("manette") then roue:Hide() return end
    local mx, my, large, garde = nil, nil, 1000000, nil
    local e = GetGamePadState()
    local b = e and e.sticks and e.sticks[self:GetAttribute("stick") or 2]
    if b and b.len > .35 then mx, my = b.x * self:GetAttribute("rayon"), b.y * self:GetAttribute("rayon") elseif not PlayerInCombat() then garde = self:GetAttribute("garde") end
    local etage = self:GetAttribute("etage")
    if etages and not etage then roue:Hide() return end
    local cx, cy = "x", "y"
    if etage == 0 then cx, cy = "fx", "fy" end
    if garde then mx, my = self:GetAttribute(cx .. garde), self:GetAttribute(cy .. garde) end
    -- Stick resté dans la direction de la famille : ce premier appui ne compte pas, l'action placée là n'a pas été choisie.
    if etage and etage > 0 and self:GetAttribute("neuf") then
      self:SetAttribute("neuf", nil)
      if mx and roue:IsShown() and mx * self:GetAttribute("vx") + my * self:GetAttribute("vy") > .87 * self:GetAttribute("rayon") * (mx * mx + my * my) ^ .5 then return end
    end
    if roue:IsShown() and mx then
      local mieux, choix = large, nil
      for i = 1, self:GetAttribute(etage == 0 and "fcompte" or "compte") or 0 do
        if not etage or etage == 0 or self:GetAttribute("f" .. i) == etage then
          local dx, dy = mx - self:GetAttribute(cx .. i), my - self:GetAttribute(cy .. i)
          local d = dx * dx + dy * dy
          if d < mieux then mieux, choix = d, i end
        end
      end
      -- Famille choisie : la roue reste ouverte et montre ses actions.
      if etage == 0 and choix then
        self:SetAttribute("garde", nil)
        self:SetAttribute("etage", choix)
        local l = (mx * mx + my * my) ^ .5
        self:SetAttribute("vx", mx / l * self:GetAttribute("rayon")) self:SetAttribute("vy", my / l * self:GetAttribute("rayon"))
        self:SetAttribute("neuf", true)
        return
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
  -- Le clic : un bouton invisible couvre la roue et lance l'action sous la souris, sans la fermer.
  local clic = CreateFrame("Button", "BIGILUARoueClic", roue, "SecureActionButtonTemplate")
  clic:SetAllPoints(roue)
  clic:RegisterForClicks("LeftButtonUp")
  clic:SetAttribute("useOnKeyDown", false)
  -- Le bouton droit tourne toujours la caméra.
  if clic.SetPassThroughButtons and not InCombatLockdown() then pcall(clic.SetPassThroughButtons, clic, "RightButton", "MiddleButton", "Button4", "Button5") end
  tete:SetFrameRef("bouton", bouton)
  tete:WrapScript(clic, "OnClick", [[
    self:SetAttribute("type", nil)
    local liste = owner:GetFrameRef("bouton")
    if liste:GetAttribute("manette") then return end
    local mx, my = owner:GetFrameRef("roue"):GetMousePosition()
    if not mx then return end
    mx, my = (mx - .5) * ]] .. COTE .. [[, (my - .5) * ]] .. COTE .. [[
    local mieux, choix = 28 * 28, nil
    for i = 1, liste:GetAttribute("compte") or 0 do
      local dx, dy = mx - liste:GetAttribute("x" .. i), my - liste:GetAttribute("y" .. i)
      local d = dx * dx + dy * dy
      if d < mieux then mieux, choix = d, i end
    end
    if not choix then return end
    local texte = liste:GetAttribute("c" .. choix)
    if texte then
      self:SetAttribute("type", "macro")
      self:SetAttribute("macrotext", texte)
    else
      self:SetAttribute("type", "action")
      self:SetAttribute("action", liste:GetAttribute("s" .. choix))
    end
  ]])
  local function quantites() for i = 1, compte do icones[i].n:SetText(not icones[i].ecran and AB.IsConsumableAction(icones[i].slot) and AB.GetActionDisplayCount(icones[i].slot) or "") end end
  -- Clic reçu : l'icône s'enfonce et s'éclaire, une onde en part, une coche reste jusqu'à la fermeture.
  -- Une série d'améliorations se suit ainsi sans relire la roue.
  local function marque(c)
    if not c.onde then
      c.eclair = B.Image(c, "rond", nil, "OVERLAY") c.eclair:SetAllPoints() c.eclair:SetDrawLayer("OVERLAY", 3)
      c.onde = B.Image(c, "anneau", nil, "OVERLAY") c.onde:SetPoint("CENTER") c.onde:SetDrawLayer("OVERLAY", 4) c.onde:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3])
      c.fait = CreateFrame("Frame", nil, c) c.fait:SetSize(20, 20) c.fait:SetPoint("CENTER", c, "TOPRIGHT", -6, -6)
      local r = B.Image(c.fait, "rond", 20, "ARTWORK") r:SetPoint("CENTER") r:SetVertexColor(.03, .045, .062, .96)
      local v = B.Image(c.fait, "check", 13, "OVERLAY") v:SetPoint("CENTER") v:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3])
    end
    c.s = c.base * .9
    B.Tween(c, "m_clic", 0, 1, .42, function(_, v) c.eclair:SetAlpha(.75 * (1 - v) ^ 2) local l = c.base * (1.3 + 1.1 * v) c.onde:SetSize(l, l) c.onde:SetAlpha(1 - v) end)
    c.fait:Show() B.Tween(c.fait, "m_pose", .4, 1, .22, function(f_, v) f_:SetScale(v) end)
  end
  -- Une potion bue change le nombre affiché.
  clic:SetScript("PostClick", B.Garde("clic de la roue", function()
    local c = roue.vise_
    if c then marque(c) end
    C_Timer.After(.4, B.Garde("clic de la roue", quantites))
  end))
  -- Touche lâchée hors du jeu : le relâchement n'arrive jamais, la roue resterait devant la souris.
  local function tenue()
    if not IsKeyDown then return end
    local k = B.db.roue:match("([^%-]+)$") or B.db.roue
    local ok, v = pcall(IsKeyDown, k)
    return ok and v or false
  end
  roue.pas_ = {} for k = 1, 5 do local p = B.Image(roue, "rond", 5 + k) p:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3], .35 + k * .12) p:Hide() roue.pas_[k] = p end
  roue:SetScript("OnShow", function(s) B.roueVue = true s.t, s.vu_, s.occ_ = GetTime(), nil, B.Occupe() for _, c in ipairs(icones) do if c.fait then c.fait:Hide() end end for _, l in ipairs({ icones, disques }) do for _, i in ipairs(l) do if i.slot and not i.ecran then i.t:SetTexture(B.IconeAction(i.slot)) end end end quantites() s.tenue_ = nil if InCombatLockdown() then B.Note("roue en combat", "ouverte") end end)
  roue:SetScript("OnUpdate", B.Garde("dessin de la roue", function(s, dt)
    local mx, my = B.Souris(s)
    mx, my = mx - COTE / 2, my - COTE / 2
    local large = 28 * 28
    -- Même source que le bouton sécurisé : en combat, un changement de mode ou de stick n'a pas encore atteint la roue.
    local pad = bouton:GetAttribute("manette")
    if not pad then
      if tenue() then s.tenue_ = true elseif s.tenue_ and not InCombatLockdown() then s:Hide() return end
    end
    if pad then
      local x, y, l = B.Manette.Stick()
      if l > .35 then mx, my, large = x * s.rayon, y * s.rayon, 1e6 else mx, my, large = 0, 0, 1 end
    end
    local et = pad and bouton:GetAttribute("etage") or nil
    if et ~= s.et_ then s.occ_ = B.Occupe() s.et_, s.t, s.avant, s.gardeC, s.quand = et, GetTime(), nil, nil, nil nomme(et) end
    local liste = et == 0 and disques or icones
    local nombre = et == 0 and #B.familles or compte
    local function la(c) return not et or et == 0 or c.f == et end
    local o = 1 - (1 - math.min(1, (GetTime() - (s.t or 0)) / .18)) ^ 3
    s:SetAlpha(o)
    local mieux, vise, rang = large, nil, nil
    for i = 1, nombre do local c = liste[i] local d = la(c) and (mx - c.x) ^ 2 + (my - c.y) ^ 2 or 9e9 if d < mieux then mieux, vise, rang = d, c, i end end
    s.vise_ = vise
    if pad then
      if vise and vise ~= s.avant then B.Manette.Vibre(.3, .015) end
      s.avant = vise
      if et and et > 0 and not InCombatLockdown() then
        -- Un quart de seconde suffit pour lire ; une roue oubliée ou couverte par une fenêtre se ferme.
        if GetTime() - s.t > .25 and bouton:GetAttribute("neuf") then bouton:SetAttribute("neuf", nil) end
        if vise then s.vu_ = GetTime() end
        if B.Occupe() and not s.occ_ or GetTime() - math.max(s.vu_ or 0, s.t) > 8 then s:Hide() return end
      end
      -- Le stick revient souvent au centre un instant avant le bouton : hors combat, le dernier choix tient un quart de seconde.
      if vise then s.quand = GetTime() end
      if not InCombatLockdown() then
        local g = vise and rang or GetTime() - (s.quand or -9) < .25 and s.gardeC or nil
        if g ~= s.gardeC then s.gardeC = g bouton:SetAttribute("garde", g) end
        if not vise and g then vise = liste[g] end
      end
    end
    if et then
      for k in ipairs(B.familles) do disques[k]:SetShown(et == 0) end
      if et == 0 then for i = 1, compte do icones[i]:Hide() end end
    end
    for i = 1, nombre do
      local c = liste[i]
      c:SetShown(la(c))
      c.s = B.Vers(c.s, c.base * (c ~= vise and 1 or et and 1.2 or 1.39), dt, 20)
      c:SetSize(c.s, c.s)
      c:ClearAllPoints()
      c:SetPoint("CENTER", s, "CENTER", c.x * (.6 + .4 * o), c.y * (.6 + .4 * o))
      c:SetFrameLevel(s:GetFrameLevel() + (c == vise and 9 or 2))
      -- La famille visée reste claire, les autres s'effacent.
      c.al = B.Vers(c.al or 1, (et or not vise or vise.f == c.f) and 1 or .6, dt, 14)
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
    for k in ipairs(B.familles) do textes[k]:SetAlpha(et and et > 0 and 0 or (not vise or vise.f == k) and 1 or et and .7 or .3) end
    local n = ""
    if et == 0 then n = vise and B.familles[vise.f] or "" elseif vise then n = nomDe(vise) end
    s.nom:SetText(n)
    -- Combat : l'action placée dans la direction de la famille demande une confirmation. Même calcul que le bouton sécurisé : le stick, pas l'icône.
    local ax, ay = mx, my if vise and ax == 0 and ay == 0 then ax, ay = vise.x, vise.y end
    local deux = vise and et and et > 0 and bouton:GetAttribute("neuf") and ax * bouton:GetAttribute("vx") + ay * bouton:GetAttribute("vy") > .87 * s.rayon * (ax ^ 2 + ay ^ 2) ^ .5
    s.aide:SetText(not pad and (vise and "Clic : lancer" or "") or not vise and (et and et > 0 and #B.familles > 1 and "Stick au centre, appuyer : fermer" or "Incliner le stick pour viser") or et == 0 and "Relâcher pour ouvrir" or deux and "Appuyer deux fois" or et and #B.familles > 1 and "Appuyer pour choisir" or "Relâcher pour choisir")
  end))
  -- Le stick droit vise au lieu de tourner la caméra tant que la roue est ouverte.
  roue:EnableGamePadStick(true)
  roue:SetScript("OnGamePadStick", function(_, stick) return stick ~= "Camera" end)
  roue:HookScript("OnHide", function(s) B.roueVue = nil s.gardeC, s.avant, s.quand = nil, nil, nil if not InCombatLockdown() then bouton:SetAttribute("garde", nil) end end)
  -- Mort, véhicule ou barre imposée : la roue se ferme, en combat aussi.
  local veille = CreateFrame("Frame", "BIGILUAVeilleRoue", racine, "SecureHandlerStateTemplate")
  veille:SetFrameRef("roue", roue) veille:SetFrameRef("bouton", bouton)
  veille:SetAttribute("_onstate-ferme", [[
    if newstate == "oui" then self:GetFrameRef("roue"):Hide() self:GetFrameRef("bouton"):SetAttribute("etage", nil) end
  ]])
  RegisterStateDriver(veille, "ferme", "[@player,dead][vehicleui][overridebar][possessbar]oui;non")
  local e = CreateFrame("Frame")
  e:RegisterEvent("PLAYER_REGEN_ENABLED")
  e:RegisterEvent("PLAYER_REGEN_DISABLED")
  e:RegisterEvent("PLAYER_ENTERING_WORLD")
  -- Sans le module Lames, personne d'autre ne signale un sort posé ou une touche changée.
  local prevu
  if B.Eteint("lames") then e:RegisterEvent("ACTIONBAR_SLOT_CHANGED") end
  if B.Eteint("lames") or not B.db.vu then e:RegisterEvent("UPDATE_BINDINGS") end
  -- Sort appris : un menu de sorts déjà dans la roue le reçoit.
  for _, n in ipairs({ "SPELLS_CHANGED", "SPELL_FLYOUT_UPDATE" }) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde("roue", function(_, n)
    if n == "UPDATE_BINDINGS" then if InCombatLockdown() then B.roueARefaire = true else verifieTouche() end if not B.Eteint("lames") then return end end
    if n == "ACTIONBAR_SLOT_CHANGED" or n == "UPDATE_BINDINGS" or n == "SPELLS_CHANGED" or n == "SPELL_FLYOUT_UPDATE" then
      if InCombatLockdown() then B.roueARefaire = true elseif not prevu then prevu = true C_Timer.After(.5, B.Garde("roue", function() prevu = false if InCombatLockdown() then B.roueARefaire = true else B.RoueRemplit() end end)) end
      return
    end
    -- Juste avant le verrou du combat : le dernier choix retenu ne doit pas survivre, il ne pourrait plus être effacé.
    if n == "PLAYER_REGEN_DISABLED" then if not InCombatLockdown() then roue.gardeC = nil bouton:SetAttribute("garde", nil) end return end
    if B.roueARefaire or n == "PLAYER_ENTERING_WORLD" then B.roueARefaire = false premiereTouche() B.RoueRemplit() B.RoueTouche() end end))
  B.RoueRemplit()
  if not B.db.vu then neuve = GetTime() end
  premiereTouche()
  B.RoueTouche()
end }
