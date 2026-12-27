local _, B = ...
-- Navigation à la manette dans les fenêtres de l'addon : un anneau glisse d'un élément à l'autre selon leur place à l'écran.
-- Les touches ne sont prises que hors combat, tant qu'une de ces fenêtres est ouverte, puis rendues au jeu.
local M = B.Manette
local abs, max, min = math.abs, math.max, math.min
local ACTIF = { Button = true, CheckButton = true, ItemButton = true, EditBox = true, Slider = true }
local proprio, anneau, legende, prises = nil, nil, nil, {}
local ouvertes, noeuds = {}, {}
local cible = nil -- { n = cadre, s = liste, d = donnée, r = racine }
local lie, pose, rendre, repete = false, nil, false, nil

local function sur(f, ...) if not f then return end local ok, a, b, c, d = pcall(f, ...) if ok then return a, b, c, d end end
local function rect(f)
  local ok, l, b, w, h = pcall(f.GetRect, f)
  if not ok or not B.Connu(l) or not B.Connu(h) then return end
  local e = f:GetEffectiveScale()
  return l * e, b * e, (l + w) * e, (b + h) * e
end
local function visible(f) while f do if not f:IsShown() then return false end f = f:GetParent() end return true end
local function descend(f, a) while f do if f == a then return true end f = f:GetParent() end return false end

-- Fenêtres ouvertes ------------------------------------------------------------------
-- Toutes celles qui sont à l'écran se parcourent ensemble : marchand et sacs, par exemple. La dernière ouverte reçoit l'anneau.
local function candidates()
  local l = {}
  local function ajoute(cle, cadre, ferme, plus) if cadre then l[#l + 1] = { cle = cle, cadre = cadre, ferme = ferme, plus = plus } end end
  local scene = false
  for cle, f in pairs(B.fenetres) do
    if f.temoin:IsShown() then scene = scene or f.o.scene ~= nil ajoute(cle, f, function() f.temoin:Hide() end, f) end
  end
  if BIGILUACarte and BIGILUACarte:IsShown() then ajoute("petiteCarte", BIGILUACarte, function() B.CarteFerme() end) end
  if BIGILUAPlacer and BIGILUAPlacer:IsShown() then ajoute("placer", BIGILUAPlacerCommandes, function() BIGILUAPlacer:Hide() end)
  elseif B.fenetre and B.fenetre:IsShown() then ajoute("reglages", B.fenetre, function() B.fenetre:Hide() end, B.fenetre) end
  if BIGILUAAccueil and BIGILUAAccueil:IsShown() then ajoute("accueil", BIGILUAAccueil, function() BIGILUAAccueil:Hide() end) end
  local q = BIGILUAQuete
  if q and q:IsShown() and (q.but or 1) == 1 then ajoute("quete", q, function() q:Hide() end) end
  for i = 1, 9 do local w = _G["BIGILUAMessage" .. i] if w and w:IsShown() and w.but ~= 0 then ajoute("message" .. i, w, function() if w.Ferme then w.Ferme() else w:Hide() end end, w) end end
  if B.LanceurCadre then
    local c, deplie, liste = B.LanceurCadre()
    if liste then ajoute("outilsListe", liste, function() liste:Hide() end) end
    if deplie and M.outils then ajoute("outils", c, function() M.outils = false B.LanceurFerme() end) end
  end
  return l, scene
end
local AVEC = { banque = "Déposer", marchand = "Vendre", courrier = "Joindre" }
local function releve()
  local l, scene = candidates()
  local vues = {}
  for _, c in ipairs(l) do
    vues[c.cle] = true
    local deja
    for _, o in ipairs(ouvertes) do if o.cle == c.cle then deja = o end end
    if deja then deja.cadre, deja.ferme, deja.plus = c.cadre, c.ferme, c.plus else
      c.neuve, c.quand = true, GetTime()
      -- Les sacs s'ouvrent avec la banque, le marchand ou le courrier : la fenêtre du personnage rencontré garde l'anneau.
      local h = ouvertes[#ouvertes]
      if c.cle == "sacs" and h and AVEC[h.cle] and c.quand - h.quand < 1 then c.neuve = nil table.insert(ouvertes, #ouvertes, c) else ouvertes[#ouvertes + 1] = c end
    end
  end
  for i = #ouvertes, 1, -1 do if not vues[ouvertes[i].cle] then table.remove(ouvertes, i) end end
  M.scene = scene
end
local function scene(f) return f and type(f.o) == "table" and f.o.scene end
local function haute() return ouvertes[#ouvertes] end

-- Éléments ------------------------------------------------------------------------
local LE, HE = 1920, 1080
local function accepte(e, genre)
  if not sur(e.IsMouseEnabled, e) then return false end
  if ACTIF[genre] then
    if genre ~= "EditBox" and genre ~= "Slider" and sur(e.IsEnabled, e) == false then return false end
    -- Un titre de rubrique n'a rien à cliquer.
    if genre == "Button" and not (e:GetScript("OnClick") or e:GetScript("OnEnter") or e:GetScript("OnMouseUp") or e:GetScript("OnMouseDown") or e:GetAttribute("type") or e:GetAttribute("type1")) then return false end
    -- Une barre de titre ne sert qu'à déplacer la fenêtre à la souris.
    if e:GetScript("OnDragStart") and not e:GetScript("OnEnter") then return false end
    return true
  end
  return e:GetScript("OnEnter") ~= nil
end
local function parcours(f, r, clip, alpha, liste, l)
  for _, e in ipairs({ f:GetChildren() }) do
    if not e:IsForbidden() and e:IsShown() then
      local a = alpha * (B.Connu(e:GetAlpha()) and e:GetAlpha() or 1)
      if a > .12 then
        local genre = e:GetObjectType()
        local g, b, d, h = rect(e)
        local c = clip
        if g and (genre == "ScrollFrame" or sur(e.DoesClipChildren, e)) then c = clip and { max(clip[1], g), max(clip[2], b), min(clip[3], d), min(clip[4], h) } or { g, b, d, h } end
        if g and d - g > 9 and h - b > 9 and d - g < LE * (ACTIF[genre] and .8 or .5) and h - b < HE * .6 and accepte(e, genre) then
          local x, y = (g + d) / 2, (b + h) / 2
          -- Au moins les deux tiers d'une ligne doivent dépasser du bord de sa liste.
          local z = clip or { 0, 0, LE, HE }
          local vu = (min(d, z[3]) - max(g, z[1])) / (d - g) > .6 and (min(h, z[4]) - max(b, z[2])) / (h - b) > .66
          if vu and x > 0 and x < LE and y > 0 and y < HE then l[#l + 1] = { n = e, g = g, b = b, d = d, h = h, x = x, y = y, r = r, s = liste, genre = genre } end
        end
        parcours(e, r, c, a, e.rangs and e.Donne and e or liste, l)
      end
    end
  end
end
local PLAN = { BACKGROUND = 0, LOW = 1, MEDIUM = 2, HIGH = 3, DIALOG = 4, FULLSCREEN = 5, FULLSCREEN_DIALOG = 6, TOOLTIP = 7 }
local function rang(f) return (PLAN[f:GetFrameStrata() or "MEDIUM"] or 2) * 1e4 + (f:GetFrameLevel() or 0) end
local function collecte()
  local e = UIParent:GetEffectiveScale()
  LE, HE = UIParent:GetWidth() * e, UIParent:GetHeight() * e
  local l = {}
  for _, r in ipairs(ouvertes) do parcours(r.cadre, r, nil, 1, nil, l) end
  if M.scene and BIGILUADecor then parcours(BIGILUADecor, { cle = "decor", cadre = BIGILUADecor, fixe = true }, nil, 1, nil, l) end
  -- Un élément caché sous une autre fenêtre ne se vise pas.
  if #ouvertes > 1 then
    local caches = {}
    for _, r in ipairs(ouvertes) do local g, b, d, h = rect(r.cadre) if g and not (d - g > LE * .9) then caches[#caches + 1] = { r, rang(r.cadre), g, b, d, h } end end
    for i = #l, 1, -1 do
      local n = l[i]
      for _, c in ipairs(caches) do if c[1] ~= n.r and c[2] > rang(n.r.cadre) and n.x > c[3] and n.x < c[5] and n.y > c[4] and n.y < c[6] then table.remove(l, i) break end end
    end
  end
  noeuds = l
  return l
end
local function trouve(cadre) for _, n in ipairs(noeuds) do if n.n == cadre then return n end end end

-- Viser ---------------------------------------------------------------------------
local function quitte()
  local n = cible and cible.n
  if not n then return end
  cible.n = nil
  if B.LachePrise then B.LachePrise() end
  sur(n:GetScript("OnLeave"), n)
  if n.voile then B.Allume(n, 0) end
  GameTooltip:Hide()
end
-- Le bouton que « Valider » doit cliquer : le relais sécurisé posé par l'élément, sinon l'élément lui-même.
local function relie()
  if not lie or pose or InCombatLockdown() then return end
  local n, but = cible and cible.n, nil
  if n then
    local p = BIGILUAPrise
    if p and p:IsShown() then but = p elseif n.Click and n:GetObjectType() ~= "EditBox" then but = n end
  end
  if prises.PAD1.but ~= but then for _, k in ipairs({ "PAD1", "PAD3" }) do prises[k].but = but prises[k]:SetAttribute("clickbutton", but) end end
end
local function memoire(r) return r and r.memo end
-- Une liste recrée ses données à chaque mise à jour : la même ligne se reconnaît à son rang et à son nom.
local function pareil(a, b)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  local nom = a.nom or a.name
  return nom ~= nil and nom == (b.nom or b.name) and a.i == b.i and a.rachat == b.rachat
end
local function vise(n)
  if not n then return end
  -- Le même cadre peut montrer autre chose qu'avant : sa bulle est alors relue.
  if cible and cible.n == n.n and (not n.s or pareil(cible.d, n.n.donnee)) then
    cible.g, cible.b, cible.dr, cible.h = n.g, n.b, n.d, n.h
    if n.s then cible.d = n.n.donnee if n.r then n.r.memo = { n.n, cible.d, n.s } end end
    return
  end
  quitte()
  local donnee = n.s and n.n.donnee
  cible = { n = n.n, s = n.s, d = donnee, r = n.r, g = n.g, b = n.b, dr = n.d, h = n.h, depuis = GetTime() }
  if n.r then n.r.memo = { n.n, donnee, n.s } end
  sur(n.n:GetScript("OnEnter"), n.n)
  if n.n.voile then B.Allume(n.n, 1) end
  local p = BIGILUAPrise
  if p and p:IsShown() then sur(p:GetScript("OnEnter"), p) end
  if not B.db.manetteBulle then GameTooltip:Hide()
  elseif n.r and n.r.cle == "quete" and GameTooltip:IsShown() then
    -- Sous la barre de quête : les autres récompenses restent lisibles.
    GameTooltip:SetAnchorType("ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("TOPLEFT", n.n, "BOTTOMLEFT", 0, -22)
  elseif GameTooltip:IsShown() and (GameTooltip.GetAnchorType and GameTooltip:GetAnchorType() or ""):find("CURSOR") then
    -- L'infobulle prévue sous la souris suit l'anneau.
    GameTooltip:SetAnchorType("ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("BOTTOMLEFT", n.n, "TOPRIGHT", 8, 4)
  end
  relie()
end
-- Premier élément d'une fenêtre : le dernier visé, l'action principale d'une quête, le premier d'une liste, sinon le plus haut à gauche.
local function premier(r)
  if r.cle == "reglages" and not r.memo then
    -- Les réglages s'ouvrent sur leur page courante, dans la liste de gauche.
    local nom
    for _, p in ipairs(B.Catalogue()) do if p.cle == B.pageFenetre then nom = p.nom end end
    for _, n in ipairs(noeuds) do if n.r == r and n.n.fond and n.n.i and type(n.n.t) == "table" and n.n.t:GetText() == nom then return n end end
  end
  local m = memoire(r)
  if m then for _, n in ipairs(noeuds) do if n.r == r and (m[2] ~= nil and pareil(n.n.donnee, m[2]) or m[2] == nil and n.n == m[1]) then return n end end end
  local mieux, score = nil, 1e9
  local f = r.cadre
  for _, n in ipairs(noeuds) do
    if n.r == r then
      local s = (HE - n.y) + n.x * .35
      if n.n == f.oui then s = f.oui.eteint and 5e4 or -1e5 elseif r.cle == "quete" and n.n.sorte == "choice" then s = s - 2e4
      elseif n.s or r.cle == "sacs" and n.genre == "ItemButton" then s = s - 1e4 elseif n.genre == "EditBox" then s = s + (r.cle:find("^message") and -2e4 or 4e3) end
      local p = n.n:GetParent()
      if p and p.boutons and p.Va then s = s + 6e3 end
      if n.d - n.g < 40 and n.h - n.b < 40 and not n.s then s = s + 3e3 end
      -- Les liens du bas de l'écran passent en dernier.
      if n.y < HE * .07 then s = s + 9e3 end
      if s < score then mieux, score = n, s end
    end
  end
  return mieux
end
local function proche(x, y, dans)
  local mieux, score = nil, 1e9
  for _, n in ipairs(noeuds) do if not dans or n.r == dans then local s = (n.x - x) ^ 2 + (n.y - y) ^ 2 if s < score then mieux, score = n, s end end end
  return mieux
end
local function defileur(n)
  local f = n
  while f and f ~= UIParent do if f:GetScript("OnMouseWheel") then return f end f = f:GetParent() end
end
-- Voisin dans une direction : le plus proche en face, puis le moins décalé de côté.
local function voisin(dx, dy, dans)
  local c = cible
  if not c or not c.n then return end
  local cx, cy = (c.g + c.dr) / 2, (c.b + c.h) / 2
  local mieux, score = nil, 1e9
  local z = dy ~= 0 and defileur(c.n)
  local ferme = z and z.max and true or false
  for _, n in ipairs(noeuds) do
    if n.n ~= c.n and (not dans or n.s == dans or n.zone == dans) then
      local loin, ecart, biais
      if dx ~= 0 then loin = dx > 0 and n.g - c.dr or dx < 0 and c.g - n.d ecart = max(0, n.b - c.h, c.b - n.h) biais = abs(n.y - cy)
        if (n.x - cx) * dx <= 2 then loin = nil end
      else loin = dy > 0 and n.b - c.h or dy < 0 and c.b - n.h ecart = max(0, n.g - c.dr, c.g - n.d) biais = abs(n.x - cx)
        if (n.y - cy) * dy <= 2 then loin = nil end
      end
      -- Un réglage contient ses propres boutons : la direction entre et sort de la ligne.
      if n.g >= c.g - 1 and n.d <= c.dr + 1 and n.b >= c.b - 1 and n.h <= c.h + 1 then loin = dx > 0 and (n.g - c.g) * .1 or nil ecart, biais = 0, 0
      elseif c.g >= n.g - 1 and c.dr <= n.d + 1 and c.b >= n.b - 1 and c.h <= n.h + 1 then loin = dx < 0 and 60 or nil ecart, biais = 0, 0 end
      -- Chevauchement franc : ce n'est pas « à côté ».
      if loin and loin > -.45 * (dx ~= 0 and min(c.dr - c.g, n.d - n.g) or min(c.h - c.b, n.h - n.b)) then
        -- Trop de côté : ce n'est plus la direction demandée. Au bout d'une page qui défile, l'anneau y reste.
        local s = (ecart > max(0, loin) * 1.2 + 6 and (ferme and 1e9 or 2e3) or 0) + max(0, loin) + ecart * 2.4 + biais * .3 + (n.n:GetParent() == c.n:GetParent() and 0 or 8) + (n.r ~= c.r and 40 or 0)
        if s < score then mieux, score = n, s end
      end
    end
  end
  return mieux
end

-- Défiler -------------------------------------------------------------------------
-- Une liste avance jusqu'à la donnée voulue, même si sa ligne n'est pas encore à l'écran.
local function dansListe(dy)
  local c = cible
  local s = c and c.s
  if not s or type(c.d) ~= "table" then return end
  local k
  -- Une ligne attendue compte déjà : la répétition n'attend pas le défilement.
  local de = c.voulu and c.voulu[1] or c.d
  for i, d in ipairs(s.donnees) do if pareil(d, de) then k = i break end end
  if not k then return end
  local col, haut, pas = 0, c.n:GetHeight(), nil
  local y0
  for _, r in ipairs(s.rangs) do if r.donnee then local y = r:GetTop() if not y0 then y0 = y end if abs(y - y0) < 2 then col = col + 1 elseif not pas then pas = abs(y - y0) end end end
  col, pas = max(1, col), pas or haut
  local v = k - dy * col
  if v < 1 then return end
  if v > #s.donnees then if math.ceil(#s.donnees / col) > math.ceil(k / col) then v = #s.donnees else return end end
  local li, h = math.floor((v - 1) / col), s:GetHeight()
  -- Une ligne d'avance reste visible, pour savoir qu'il y a une suite.
  s.but = max(0, min(s.but, li * pas - pas * .5))
  s.but = max(s.but, min((li + 1) * pas - h + pas * .5, math.ceil(#s.donnees / col) * pas - h))
  s.but = max(0, s.but)
  return s.donnees[v]
end
-- Sans défileur au-dessus de l'anneau : le plus grand de la fenêtre.
local function chercheDefileur(r)
  local f = cible and cible.n and defileur(cible.n)
  if f then return f end
  local mieux, aire = nil, 0
  local function va(p) for _, e in ipairs({ p:GetChildren() }) do if not e:IsForbidden() and e:IsShown() then
    if e:GetScript("OnMouseWheel") then local g, b, d, h = rect(e) local a = g and (d - g) * (h - b) or 0 if a > aire then mieux, aire = e, a end end
    va(e) end end end
  if r then va(r.cadre) end
  return mieux
end
local function surCarte() local r = haute() return r and (r.cle == "carte" or r.cle == "petiteCarte") and B.CarteGlisse ~= nil end
local function defile(sens)
  if surCarte() and B.CarteZoom then B.CarteZoom(-sens) return end
  local f = chercheDefileur(haute())
  if not f then return end
  local s = f.Donne and f or nil
  if s then s.but = max(0, s.but + sens * s:GetHeight() * .7) else for _ = 1, 3 do sur(f:GetScript("OnMouseWheel"), f, -sens) end end
  M.recale = GetTime() + .2
end

-- Dans une page qui défile, l'élément visé garde de la place devant lui : la suite se voit avant d'y arriver.
local function degage(n)
  local z = n and not n.s and defileur(n.n)
  if not z or not z.max or z.max < 1 or not z.but or z.Donne then return end
  local _, b, _, h = rect(z)
  if not b then return end
  local e = z:GetEffectiveScale()
  local marge = min(120, (h - b) / e / 4)
  local bas, haut = z.y + (b - n.b) / e + marge, z.y - (n.h - h) / e - marge
  local v = bas > z.but and min(z.max, bas) or z.but
  if haut < v then v = max(0, haut) end
  if abs(v - z.but) > 1 then sur(z:GetScript("OnMouseWheel"), z, (z.but - v) / 60) end
end

-- Gestes ---------------------------------------------------------------------------
local function curseur(n, dx)
  local a, b = n:GetMinMaxValues()
  local p = sur(n.GetValueStep, n) or 0
  if not B.Connu(p) or p <= 0 then p = (b - a) / 20 end
  n:SetValue(max(a, min(b, n:GetValue() + dx * p)))
end
local function bute(dx, dy) if anneau then anneau.bx, anneau.by = dx * 9, dy * 9 end M.Vibre(.3, .02) end
local function bouge(dx, dy)
  if pose then return end
  collecte()
  if not cible or not cible.n then vise(premier(haute() or {}) or proche(LE / 2, HE / 2)) return end
  if cible.n:GetObjectType() == "Slider" and dx ~= 0 then curseur(cible.n, dx) return end
  local a = trouve(cible.n)
  if a then cible.g, cible.b, cible.dr, cible.h = a.g, a.b, a.d, a.h end
  if dy ~= 0 and cible.s then
    local d = dansListe(dy)
    if d then
      for _, n in ipairs(noeuds) do if n.s == cible.s and pareil(n.n.donnee, d) then vise(n) return end end
      cible.voulu = { d, GetTime() + .4 }
      return
    end
  end
  local n = voisin(dx, dy)
  -- Dans un texte qui défile, l'élément suivant peut être plus bas : la zone avance avant d'en sortir.
  if dy ~= 0 and not cible.s then
    local z = defileur(cible.n)
    if z and z.max and z.but and (not n or not descend(n.n, z)) and (dy < 0 and z.but < z.max - 1 or dy > 0 and z.but > 1) then
      sur(z:GetScript("OnMouseWheel"), z, dy)
      M.recale, M.apres = GetTime() + .18, { dx, dy, z }
      return
    end
  end
  if n then vise(n) degage(n) else bute(dx, dy) end
end
local function onglet(sens)
  local r = haute()
  local f = r and r.plus
  if r and r.cle == "reglages" and B.Catalogue then
    local l, ici = B.Catalogue(), 1
    for i, p in ipairs(l) do if p.cle == B.pageFenetre then ici = i end end
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) r.memo = nil quitte() cible = nil B.Fenetre(l[(ici - 1 + sens) % #l + 1].cle)
    return
  end
  if r then r.memo, M.neuf = nil, true end
  -- Une fenêtre peut fournir ses propres onglets : cadre.Onglet(sens).
  if f and f.Onglet then f.Onglet(sens) M.recale = GetTime() + .1 return end
  local s = f and (f.segments or type(f.onglets) == "table" and f.onglets.Va and f.onglets)
  if s and s.IsShown and not s:IsShown() then s = nil end
  if not s and M.scene and scene(f) and BIGILUADecor then
    -- Pas d'onglet dans cet écran : on passe à l'écran voisin.
    local function va(p) for _, e in ipairs({ p:GetChildren() }) do if e.Va and e.boutons then return e end local x = va(e) if x then return x end end end
    s = va(BIGILUADecor)
  end
  if s and s.boutons then
    local n = #s.boutons
    if n > 1 then local i = ((s.choisi or 1) - 1 + sens) % n + 1 PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) s.Va(i) M.recale = GetTime() + .12 end
  elseif f and type(f.onglets) == "table" and #f.onglets > 1 then
    local l, ici = {}, 1
    for _, b in ipairs(f.onglets) do if b:IsShown() then l[#l + 1] = b if b.vif then ici = #l end end end
    if #l > 1 then ici = (r.onglet or ici) + sens ici = (ici - 1) % #l + 1 r.onglet = ici sur(l[ici]:GetScript("OnClick"), l[ici], "LeftButton") M.recale = GetTime() + .1 end
  end
end
local function ferme()
  local k = sur(GetCurrentKeyBoardFocus)
  if k then k:ClearFocus() return end
  if GetCursorInfo() then ClearCursor() return end
  local r = haute()
  if r and r.ferme then r.ferme() end
end

-- Ranger un sort ou un objet sur la croix, sans la souris.
local function saisit()
  local n = cible and cible.n
  if not n then return end
  local p = BIGILUAPrise
  local f = p and p:IsShown() and p:GetScript("OnDragStart") or n:GetScript("OnDragStart")
  if GetCursorInfo() then return true end
  if not f then return end
  sur(f, p and p:IsShown() and p or n, "LeftButton")
  return GetCursorInfo() ~= nil
end
local lieNormal, liePose
local function finPose() pose = nil M.Pose(false) ClearCursor() lieNormal() end
local function commencePose()
  if InCombatLockdown() or not saisit() then bute(0, 1) return end
  pose = GetTime()
  quitte()
  M.Pose(true) liePose()
end
local function posee(k)
  local l, groupe = M.CarteDevant(k)
  -- Sans gâchette, les quatre boutons de droite sont réservés par le jeu : B annule.
  if groupe == "topBar" and k > 4 then if k == 7 then finPose() end return end
  if l and l.slot then PlaceAction(l.slot) l.eclat = GetTime() M.Vibre(.6, .05) finPose() end
end

-- Touches ---------------------------------------------------------------------------
local function presse(k, bas)
  local n = cible and cible.n
  if bas then
    anneau.presse = GetTime()
    if n then
      local souris = n:GetScript("OnMouseDown")
      if souris then sur(souris, n, k == "PAD3" and "RightButton" or "LeftButton") C_Timer.After(.07, function() sur(n:GetScript("OnMouseUp"), n, k == "PAD3" and "RightButton" or "LeftButton") end) end
      if n:GetObjectType() == "EditBox" then if k == "PAD1" then n:SetFocus() end
      elseif not n.Click then sur(n:GetScript("OnMouseUp"), n, k == "PAD3" and "RightButton" or "LeftButton") end
    end
    M.recale = GetTime() + .08
    if n and k == "PAD1" then
      -- Une ligne de réglage sans action propre donne accès à son contrôle ; une récompense choisie mène à « Terminer ».
      if n.Maj and n.c and not n.clic then bouge(1, 0)
      elseif cible.r and cible.r.cle == "quete" and n.sorte == "choice" then
        local f = cible.r.cadre
        C_Timer.After(.16, B.Garde("récompense choisie", function() if lie and f.oui and f.oui:IsShown() and not f.oui.eteint then collecte() local o = trouve(f.oui) if o then vise(o) end end end))
      end
    end
  end
end
local GESTES = {
  PADDUP = function() bouge(0, 1) end, PADDDOWN = function() bouge(0, -1) end, PADDLEFT = function() bouge(-1, 0) end, PADDRIGHT = function() bouge(1, 0) end,
  PAD2 = ferme, PAD4 = commencePose, PADLSHOULDER = function() onglet(-1) end, PADRSHOULDER = function() onglet(1) end,
  PADLTRIGGER = function() defile(-1) end, PADRTRIGGER = function() defile(1) end,
}
local REPETE = { PADDUP = true, PADDDOWN = true, PADDLEFT = true, PADDRIGHT = true, PADLTRIGGER = true, PADRTRIGGER = true }
local RANGS = { PADDLEFT = 1, PADDUP = 2, PADDRIGHT = 3, PADDDOWN = 4, PAD3 = 5, PAD4 = 6, PAD2 = 7, PAD1 = 8 }
local function cree()
  proprio = CreateFrame("Frame", "BIGILUAPad", UIParent)
  for _, k in ipairs({ "PAD1", "PAD3" }) do
    -- Relais sécurisé : il clique l'élément visé, y compris un bouton réservé au jeu.
    local b = CreateFrame("Button", "BIGILUAPad_" .. k, UIParent, "SecureActionButtonTemplate")
    b:SetSize(1, 1) b:SetPoint("BOTTOMLEFT") b:EnableMouse(false)
    b:RegisterForClicks("AnyDown")
    b:SetAttribute("useOnKeyDown", true)
    b:SetAttribute("type", "click")
    b:SetScript("PostClick", B.Garde("valider à la manette", function() presse(k, true) end))
    prises[k] = b
  end
  for k, f in pairs(GESTES) do
    local b = CreateFrame("Button", "BIGILUAPad_" .. k, UIParent)
    b:SetSize(1, 1) b:SetPoint("BOTTOMLEFT") b:EnableMouse(false)
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetScript("OnClick", B.Garde("bouton " .. k, function(_, _, bas)
      if bas == false then if repete and repete.k == k then repete = nil end return end
      if REPETE[k] then repete = { k = k, f = f, t = GetTime() + .34 } end
      f()
    end))
    prises[k] = b
  end
  for k, i in pairs(RANGS) do
    local b = CreateFrame("Button", "BIGILUAPadPose_" .. k, UIParent)
    b:SetSize(1, 1) b:SetPoint("BOTTOMLEFT") b:EnableMouse(false)
    b:RegisterForClicks("AnyDown")
    b:SetScript("OnClick", B.Garde("ranger sur la croix", function() posee(i) end))
  end
end
lieNormal = function()
  if InCombatLockdown() then return end
  ClearOverrideBindings(proprio)
  for k in pairs(prises) do SetOverrideBindingClick(proprio, true, k, "BIGILUAPad_" .. k, k == "PAD3" and "RightButton" or "LeftButton") end
  lie, rendre = true, false
  prises.PAD1.but = false
  relie()
  -- Le journal dit si le jeu garde une de ces touches malgré la demande.
  local a = GetBindingAction("PAD1", true)
  if a and a ~= "" and not a:find("BIGILUAPad", 1, true) then B.Note("touches de la manette", "PAD1 reste sur " .. a) end
end
liePose = function()
  ClearOverrideBindings(proprio)
  for k in pairs(RANGS) do SetOverrideBindingClick(proprio, true, k, "BIGILUAPadPose_" .. k, "LeftButton") end
end
-- Une fenêtre du jeu qui se rafraîchit (marchand, courrier) repose ses propres touches : reprises aussitôt, sinon PAD1 agirait sur la fenêtre invisible.
local perdues, trop = 0, 0
local function garde(toutes)
  if not lie or rendre or InCombatLockdown() or GetTime() < trop then return end
  local prise = false
  for k in pairs(pose and RANGS or prises) do
    if toutes or k == "PAD1" or k == "PAD3" then
      local a = GetBindingAction(k, true)
      if not (a and a:find("BIGILUAPad", 1, true)) then prise = true break end
    end
  end
  if not prise then perdues = 0 return end
  perdues = perdues + 1
  if perdues > 20 then perdues, trop = 0, GetTime() + 5 return end -- le jeu refuse : pas d'essai à chaque image
  if pose then liePose() else lieNormal() end
end
local function libere()
  if InCombatLockdown() then return end
  ClearOverrideBindings(proprio) for _, k in ipairs({ "PAD1", "PAD3" }) do prises[k].but = nil prises[k]:SetAttribute("clickbutton", nil) end
end
-- Rend tout au jeu. Hors combat, on attend que les boutons soient relâchés : la fin d'un appui ne doit rien déclencher.
local function rend(vite)
  if not lie then return end
  if not vite then for k in pairs(prises) do if M.Enfoncee(k) then rendre = true return end end end
  lie, rendre, repete = false, false, nil
  if pose then pose = nil M.Pose(false) ClearCursor() end
  quitte() cible = nil
  libere()
end

-- Anneau et légende --------------------------------------------------------------------
local function dessineAnneau()
  local r = B.Racine("BIGILUARacinePad")
  r:SetFrameStrata("TOOLTIP")
  anneau = CreateFrame("Frame", "BIGILUAAnneau", r)
  anneau:SetSize(40, 40) anneau:SetFrameStrata("FULLSCREEN_DIALOG") anneau:SetFrameLevel(400) anneau:SetAlpha(0)
  anneau.halo = B.Lumiere(anneau, "lueur", 10, 10, B.GLACE, .3, "BACKGROUND")
  anneau.trait_ = B.Arrondi(anneau:CreateTexture(nil, "OVERLAY"), 44, "bord")
  anneau.trait_:SetPoint("TOPLEFT", -34, 34) anneau.trait_:SetPoint("BOTTOMRIGHT", 34, -34)
  anneau.trait_:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3])
  anneau.halo:SetPoint("TOPLEFT", -46, 46) anneau.halo:SetPoint("BOTTOMRIGHT", 46, -46)
  -- Ce que tient le curseur suit l'anneau, puisque la souris reste où elle était.
  local o = CreateFrame("Frame", nil, anneau) o:SetSize(38, 38) o:SetPoint("CENTER", anneau, "BOTTOMRIGHT", 2, -2) o:SetFrameLevel(410)
  o.i = o:CreateTexture(nil, "ARTWORK") o.i:SetAllPoints() o.i:SetTexCoord(.08, .92, .08, .92) B.Masque(o, true, o.i) B.Bord(o, 6, 1, 1, 1, .5) o:Hide()
  anneau.objet = o
  anneau.bx, anneau.by, anneau.o_ = 0, 0, 0
  legende = CreateFrame("Frame", nil, r)
  legende:SetSize(10, 34) legende:SetPoint("BOTTOM", 0, 42) legende:SetFrameStrata("FULLSCREEN_DIALOG") legende:SetFrameLevel(300) legende:SetAlpha(0)
  local n = legende:CreateTexture(nil, "BACKGROUND", nil, -8) n:SetTexture(B.IMG .. "nuit") n:SetPoint("TOPLEFT", -90, 34) n:SetPoint("BOTTOMRIGHT", 90, -34) n:SetVertexColor(.01, .015, .02, .85)
  legende.l_, legende.o_ = {}, 0
end
local function rubrique(i)
  local s = legende.l_[i]
  if s then return s end
  s = CreateFrame("Frame", nil, legende) s:SetSize(10, 26)
  s.a_ = M.Symbole(s, 24, "PAD1") s.b_ = M.Symbole(s, 24, "PAD1")
  s.t = B.Texte(s, 17, "LEFT") s.t:SetTextColor(.9, .95, .97)
  legende.l_[i] = s
  return s
end
local UTILISE = { sacs = "Utiliser", perso = "Utiliser", banque = "Retirer", talents = "Retirer un point" }
local VALIDE = { sacs = "Prendre", banque = "Prendre", talents = "Placer un point", marchand = "Acheter" }
local function ecritLegende()
  local r, l = haute(), {}
  local n = cible and cible.n
  if pose then
    l = { { "PADDUP", nil, "Choisir la place" }, { "PADLTRIGGER", "PADRTRIGGER", "Autre groupe" }, { "PAD2", nil, "Annuler (gâchettes relâchées)" } }
  elseif r then
    local genre = n and n:GetObjectType()
    local verbe = "Choisir"
    if genre == "EditBox" then verbe = "Écrire" elseif genre == "Slider" then verbe = nil elseif GetCursorInfo() then verbe = "Déposer"
    elseif r.cle == "quete" and n and n == r.cadre.oui then verbe = n.t and n.t:GetText() or verbe 
    elseif cible and cible.r and VALIDE[cible.r.cle] and (genre == "ItemButton" or cible.s or n and n:GetScript("OnDragStart") or cible.r.cle == "talents" and type(n.n) == "table" and n.n.ID) then verbe = VALIDE[cible.r.cle] end
    if genre == "Slider" then l[#l + 1] = { "PADDUP", nil, "Régler" } elseif n then l[#l + 1] = { "PAD1", nil, verbe } end
    local x = cible and cible.r and UTILISE[cible.r.cle]
    if x and cible.r.cle == "sacs" then for _, o in ipairs(ouvertes) do x = AVEC[o.cle] or x end end
    if x and (cible.r.cle == "banque" and n and not n:GetScript("OnDragStart") or cible.r.cle == "talents" and n and not (type(n.n) == "table" and n.n.ID)) then x = nil end
    if x and genre == "ItemButton" or x and cible.r.cle ~= "sacs" and genre == "Button" and (cible.r.cle ~= "perso" or BIGILUAPrise and BIGILUAPrise:IsShown()) then l[#l + 1] = { "PAD3", nil, x } end
    if n and genre ~= "EditBox" and cible.r and (cible.r.cle == "grimoire" or cible.r.cle == "sacs" or cible.r.cle == "collections") and (n:GetScript("OnDragStart") or BIGILUAPrise and BIGILUAPrise:IsShown() and BIGILUAPrise:GetScript("OnDragStart")) then l[#l + 1] = { "PAD4", nil, "Mettre sur la croix" } end
    local f = r.plus
    if surCarte() then l[#l + 1] = { "PADRSTICK", nil, "Déplacer" } l[#l + 1] = { "PADLTRIGGER", "PADRTRIGGER", "Zoom" }
    else
      if f and (f.segments and f.segments:IsShown() or f.Onglet or r.cle == "reglages" or type(f.onglets) == "table" and (f.onglets.Va or f.onglets[2] and f.onglets[2]:IsShown())) then l[#l + 1] = { "PADLSHOULDER", "PADRSHOULDER", r.cle == "reglages" and "Pages" or "Onglets" }
      elseif scene(f) and r.cle ~= "pause" and r.cle ~= "marchand" and r.cle ~= "courrier" and r.cle ~= "banque" then l[#l + 1] = { "PADLSHOULDER", "PADRSHOULDER", "Écrans" } end
      if M.defileur then l[#l + 1] = { "PADLTRIGGER", "PADRTRIGGER", "Défiler" } end
    end
    l[#l + 1] = { "PAD2", nil, GetCursorInfo() and "Reposer" or r.cle == "quete" and (r.cadre.non and r.cadre.non:IsShown() and r.cadre.non.t:GetText() or "Fermer") or "Fermer" }
  end
  local cle = M.Style()
  for _, x in ipairs(l) do cle = cle .. x[1] .. (x[3] or "") end
  if cle == legende.cle_ then return end
  legende.cle_ = cle
  local x = 0
  for i, d in ipairs(l) do
    local s = rubrique(i)
    s.a_.Met(d[1]) s.a_:SetPoint("LEFT") local w = s.a_:GetWidth()
    s.b_:SetShown(d[2] ~= nil)
    if d[2] then s.b_.Met(d[2]) s.b_:SetPoint("LEFT", w + 5, 0) w = w + 5 + s.b_:GetWidth() end
    s.t:SetText(d[3] or "") s.t:SetPoint("LEFT", w + 9, 0)
    w = w + 9 + (s.t:GetStringWidth() or 60)
    s:SetWidth(w) s:SetPoint("LEFT", x, 0) s:Show()
    x = x + w + 30
  end
  for i = #l + 1, #legende.l_ do legende.l_[i]:Hide() end
  legende:SetWidth(max(1, x - 30))
end

local horloge, oX, oY, oL, oH = 0, nil, nil, 40, 40
local function image(_, dt)
  local t = GetTime()
  horloge = horloge + dt
  -- Un écran de combat ne se navigue pas : le jeu interdit de changer les touches, et la croix sert à se battre.
  if horloge > .12 then
    horloge = 0
    releve()
    if #ouvertes > 0 and not InCombatLockdown() then if not lie or rendre then lieNormal() else garde(true) end elseif lie then rend() end
    if lie and not pose then
      collecte()
      local h = haute()
      M.defileur = h and chercheDefileur(h) ~= nil and not surCarte()
      if h and h.neuve then
        local n = premier(h)
        -- La fenêtre apparaît en fondu : ses onglets et ses liens du bas ne sont visés que si rien d'autre n'arrive.
        local p = n and n.n:GetParent()
        if n and (n.y >= HE * .07 and not (p and p.boutons and p.Va) or t - h.quand > .9) then h.neuve = nil vise(n) end
      end
    end
  end
  if rendre then rend() end
  garde()
  M.navigue = lie and not pose
  B.lanceurTenu = lie and M.outils or false
  if lie and repete and t >= repete.t then
    if M.Enfoncee(repete.k) then repete.t = t + 1 / (B.db.manetteVitesse or 9) repete.f() else repete = nil end
  end
  if lie and not pose then
    -- Stick droit : la carte glisse, ou la liste défile sans à-coup.
    local x, y, l = M.Stick()
    if l > .22 and not (BIGILUACadreRoue and BIGILUACadreRoue:IsShown()) then
      if surCarte() then B.CarteGlisse(x, y, dt)
      elseif abs(y) > .22 then
        local f = chercheDefileur(haute())
        if f and f.Donne then f.but = max(0, f.but - y * 900 * dt) M.recale = t + .15
        elseif f then M.roule = (M.roule or 0) + y * dt * 14 if abs(M.roule) >= 1 then sur(f:GetScript("OnMouseWheel"), f, M.roule > 0 and 1 or -1) M.roule = 0 M.recale = t + .15 end end
      end
    end
    local c = cible
    if c and c.n then
      -- La ligne visée suit sa donnée, même quand la liste réutilise ses lignes.
      if c.voulu then
        local fait
        for _, r in ipairs(c.s.rangs) do if pareil(r.donnee, c.voulu[1]) and r:IsShown() then collecte() fait = trouve(r) break end end
        if fait then vise(fait) elseif t > c.voulu[2] then c.voulu = nil end
      end
      c = cible
      if c.n and (not visible(c.n) or c.d ~= nil and c.n.donnee ~= c.d or M.recale and t >= M.recale) then
        local apres = M.recale and t >= M.recale and M.apres
        M.recale = nil
        collecte()
        local n
        if c.d ~= nil and c.s then for _, x in ipairs(noeuds) do if x.s == c.s and pareil(x.n.donnee, c.d) then n = x end end end
        if not n and visible(c.n) and (c.d == nil or pareil(c.n.donnee, c.d)) then n = trouve(c.n) end
        if apres then M.apres = nil if n then cible.g, cible.b, cible.dr, cible.h = n.g, n.b, n.d, n.h end n = voisin(apres[1], apres[2]) or n end
        if M.neuf then M.neuf = nil n = premier(haute() or {}) or n end
        n = n or proche((c.g + c.dr) / 2, (c.b + c.h) / 2, c.r and not c.r.fixe and c.r or nil) or proche((c.g + c.dr) / 2, (c.b + c.h) / 2)
        local attend = c.voulu
        if n then vise(n) if attend and pareil(cible.d, c.d) then cible.voulu = attend end else quitte() end
        relie()
      end
    elseif #noeuds > 0 and not (haute() and haute().neuve) then local h = haute() vise(h and premier(h) or noeuds[1]) end
    relie()
  end
  -- L'anneau glisse et s'étire vers l'élément visé.
  local n = lie and not pose and cible and cible.n
  local but = n and 1 or 0
  anneau.o_ = B.Vers(anneau.o_, but, dt, but == 1 and 16 or 20)
  if n then
    local g, b, d, h = rect(n)
    if g then
      local e = anneau:GetEffectiveScale()
      cible.g, cible.b, cible.dr, cible.h = g, b, d, h
      local x, y, w, k = (g + d) / 2 / e, (b + h) / 2 / e, (d - g) / e + 8, (h - b) / e + 8
      if not oX or anneau.o_ < .05 or not B.db.anims then oX, oY, oL, oH = x, y, w, k end
      oX, oY, oL, oH = B.Vers(oX, x, dt, 24), B.Vers(oY, y, dt, 24), B.Vers(oL, w, dt, 19), B.Vers(oH, k, dt, 19)
      local p = t - (anneau.presse or -9)
      local serre = p < .2 and math.sin(p / .2 * math.pi) * 6 or 0
      anneau.bx, anneau.by = B.Vers(anneau.bx, 0, dt, 15), B.Vers(anneau.by, 0, dt, 15)
      anneau:SetSize(max(8, oL - serre), max(8, oH - serre))
      anneau:ClearAllPoints()
      anneau:SetPoint("CENTER", anneau:GetParent(), "BOTTOMLEFT", oX + anneau.bx, oY + anneau.by)
    end
  end
  anneau:SetAlpha(anneau.o_)
  anneau.halo:SetAlpha(.13 + .05 * math.sin(t * 3.2))
  local genre, id, lien = GetCursorInfo()
  local image_ = genre and (genre == "item" and sur(C_Item.GetItemIconByID, id) or genre == "spell" and sur(C_Spell.GetSpellTexture, sur(select, 4, GetCursorInfo()) or id))
  M.tient = image_
  anneau.objet:SetShown(n and image_ and true or false)
  if image_ then anneau.objet.i:SetTexture(image_) end
  local v = lie and B.db.manetteLegende and 1 or 0
  legende.o_ = B.Vers(legende.o_, v, dt, 12)
  if v == 1 then ecritLegende() end
  legende:SetPoint("BOTTOM", 0, pose and 14 or 42)
  legende:SetAlpha(legende.o_ < .01 and 0 or legende.o_)
end

-- Appelé à chaque changement de mode ou de réglage.
local moteur
function M.Navigation()
  if not moteur then return end
  legende.cle_ = nil
  if B.manette then moteur:Show()
  else rend(true) ouvertes = {} M.navigue, M.outils, B.lanceurTenu = false, false, false anneau.o_, legende.o_ = 0, 0 anneau:SetAlpha(0) legende:SetAlpha(0) moteur:Hide() end
end
function M.PoseImage() return M.tient end
function M.Visee() return cible and cible.n, cible and cible.r and cible.r.cle, lie end

B.modules[#B.modules + 1] = { "navigation à la manette", function()
  if B.db.eteints.manette then return end
  cree()
  dessineAnneau()
  -- Ouvre la colonne du lanceur depuis la roue.
  local o = CreateFrame("Button", "BIGILUAPadOutils", UIParent)
  o:RegisterForClicks("AnyUp")
  o:SetScript("OnClick", function() if B.LanceurOuvre then M.outils = true B.LanceurOuvre() end end)
  moteur = CreateFrame("Frame")
  moteur:Hide()
  moteur:SetScript("OnUpdate", B.Garde("navigation à la manette", image))
  -- Le combat verrouille les touches juste après cet événement : elles sont rendues avant.
  moteur:RegisterEvent("PLAYER_REGEN_DISABLED") moteur:RegisterEvent("PLAYER_REGEN_ENABLED")
  moteur:SetScript("OnEvent", B.Garde("combat à la manette", function(_, n)
    -- Touches gardées malgré tout pendant le combat : rendues à la fin.
    if n == "PLAYER_REGEN_ENABLED" then if not lie then libere() end return end
    rend(true) M.navigue, B.lanceurTenu = false, false end))
  M.Navigation()
  if B.manette and B.RoueRemplit then B.RoueRemplit() end
end }
