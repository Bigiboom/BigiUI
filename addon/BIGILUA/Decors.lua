local _, B = ...
-- Un lieu par écran, une ambiance par spécialisation. Images : outils/lieux, converties par outils/peints.py ; la carte vient d'outils/decors.py.
-- x, y : place dans l'image, en fraction de sa largeur et de sa hauteur. foyers : lumières qui vacillent { x, y, taille, couleur, force }.
local FEU, BOUGIE = { 1, .5, .18 }, { 1, .74, .4 }
local LIEUX = {
  feu = { grains = "braise", c = { 1, .56, .26 }, foyers = { { .625, .33, 620, FEU, .4 }, { .7, .86, 900, FEU, .16 } } },
  givre = { grains = "neige", c = { .56, .88, 1 }, brume = { .4, .9, .85, .16 }, etoile = true },
  arcane = { couloir = { 60, 190 }, acteurs = { "page", 5, 10, 22, 26, { .85, .7, 1 } }, grains = "monte", c = { .78, .6, 1 }, foyers = { { .652, .44, 760, { .6, .4, 1 }, .3 } }, tourne = { .652, .44, 640, { .8, .66, 1 }, .16 } },
  sacre = { grains = "poussiere", c = { 1, .84, .5 }, foyers = { { .655, .42, 900, { 1, .8, .45 }, .2 } } },
  ombre = { grains = "monte", c = { .74, .5, 1 }, brume = { .4, .2, .8, .2 }, tourne = { .647, .4, 900, { .6, .3, 1 }, .2 } },
  nature = { grains = "luciole", c = { .64, .92, .46 }, brume = { .5, .9, .4, .12 } },
  orage = { grains = "pluie", c = { .5, .76, 1 }, brume = { .4, .55, .8, .2 }, eclair = true },
  sang = { grains = "braise", c = { 1, .46, .34 }, brume = { .8, .25, .15, .14 } },
  acier = { grains = "poussiere", c = { .72, .84, .94 }, brume = { .55, .7, .85, .2 }, foyers = { { .664, .9, 330, FEU, .4 } } },
  lune = { grains = "luciole", c = { .62, .76, 1 }, brume = { .4, .55, 1, .16 }, etoile = true },
  ruse = { grains = "poussiere", c = { .5, .94, .7 }, brume = { .2, .9, .6, .2 } },
  gangre = { grains = "braise", c = { .62, 1, .3 }, brume = { .4, 1, .15, .16 }, foyers = { { .78, .76, 700, { .5, 1, .15 }, .22 } } },
  savane = { couloir = { 760, 960 }, acteurs = { "oiseau", 7, 66, 5, 32, { .12, .04, .05 }, true }, grains = "poussiere", c = { 1, .7, .38 }, foyers = { { .635, .63, 700, BOUGIE, .16 } } },
  cretes = { couloir = { 760, 960 }, acteurs = { "oiseau", 7, 60, 6, 34, { .04, .08, .1 }, true }, grains = "poussiere", c = { .6, .84, .88 }, brume = { .7, .8, .85, .2 } },
  forge = { grains = "braise", c = { 1, .62, .32 }, foyers = { { .523, .66, 900, FEU, .2 }, { .523, .76, 380, FEU, .26 } } },
  couture = { grains = "poussiere", c = { 1, .78, .62 }, foyers = { { .526, .46, 900, { 1, .66, .5 }, .16 } } },
  alchimie = { grains = "monte", c = { .56, .95, .7 }, foyers = { { .526, .76, 620, { .4, 1, .6 }, .3 } }, brume = { .3, .9, .6, .12 } },
  coffre = { grains = "poussiere", c = { 1, .8, .42 }, foyers = { { .78, .85, 620, { 1, .76, .36 }, .24 } } },
  poste = { couloir = { 90, 240 }, acteurs = { "lettre", 9, 70, 26, 46, { 1, .93, .86 } }, grains = "plume", c = { 1, .74, .62 }, brume = { 1, .75, .75, .16 } },
  portail = { grains = "monte", c = { .66, .68, 1 }, foyers = { { .664, .48, 700, { .45, .5, 1 }, .34 } }, tourne = { .664, .48, 520, { .75, .8, 1 }, .5 } },
  ciel = { grains = "poussiere", c = { .62, .76, 1 }, foyers = { { .787, .85, 380, FEU, .4 } }, etoile = true },
  prairie = { couloir = { 700, 940 }, acteurs = { "oiseau", 6, 74, 8, 30, { .1, .2, .24 }, true }, grains = "plume", c = { .7, .88, .46 }, brume = { 1, 1, .9, .1 } },
  camp = { grains = "braise", c = { 1, .7, .42 }, foyers = { { .652, .86, 760, FEU, .3 }, { .652, .84, 200, BOUGIE, .42 } }, etoile = true },
  biblio = { couloir = { 70, 210 }, acteurs = { "page", 9, 14, 30, 40, { .95, .86, .74 } }, grains = "poussiere", c = { .8, .66, 1 }, foyers = { { .664, .44, 700, { .7, .5, 1 }, .2 }, { .31, .6, 240, BOUGIE, .3 }, { .845, .6, 240, BOUGIE, .3 } } },
  carte = { grains = "poussiere", c = { .5, .9, .74 }, brume = { .4, .9, .75, .1 }, foyers = { { .821, .3, 220, { 1, .8, .4 }, .7 } } },
  marche = { grains = "poussiere", c = { 1, .74, .42 }, foyers = { { .63, .43, 420, BOUGIE, .22 }, { .86, .48, 420, BOUGIE, .24 }, { .65, .8, 800, FEU, .14 } } },
}
-- force : clarté du lieu. À réduire pour les écrans chargés en texte.
local ECRANS = { grimoire = { "biblio", .55 }, journal = { "carte", .42 }, guides = { "carte", .42 }, carte = { "carte", .42 }, metiers = { "forge", .62 }, groupes = { "portail", .42 }, social = { "ciel", .85 }, collections = { "prairie", .8 }, pause = { "camp", .95 },
  marchand = { "marche", .66 }, maitre = { "biblio", .6 }, courrier = { "poste", .66 }, banque = { "coffre", .5 } }
local ALIAS = { ["métiers"] = "metiers", ["maître"] = "maitre" }
-- Trois arbres par classe, dans l'ordre du jeu : lieu, teinte du lieu, couleur de l'arbre.
local SPES = {
  MAGE = { { "arcane" }, { "feu" }, { "givre" } }, WARRIOR = { { "sang" }, { "feu", { 1, .72, .7 }, { 1, .4, .3 } }, { "acier" } }, PALADIN = { { "sacre" }, { "acier", { 1, .92, .76 }, { .95, .86, .66 } }, { "savane", { 1, .9, .8 }, { 1, .66, .4 } } },
  HUNTER = { { "savane" }, { "cretes" }, { "nature" } }, ROGUE = { { "ruse" }, { "sang", { .9, .8, .9 }, { 1, .5, .42 } }, { "lune", { .85, .7, 1 }, { .74, .62, 1 } } }, PRIEST = { { "acier", { .95, .95, 1 }, { .8, .9, 1 } }, { "sacre" }, { "ombre" } },
  SHAMAN = { { "orage" }, { "feu", { 1, .85, .75 }, { 1, .62, .34 } }, { "nature", { .7, .95, 1 }, { .46, .9, .8 } } }, WARLOCK = { { "ombre", { .85, 1, .85 }, { .76, .6, 1 } }, { "gangre" }, { "feu", { 1, .8, .8 }, { 1, .5, .3 } } }, DRUID = { { "lune" }, { "savane", { 1, .85, .7 }, { 1, .64, .34 } }, { "nature" } },
}
-- Chaque métier a son lieu. Clé : identifiant du métier dans le jeu.
local ATELIERS = { [197] = { "couture", .6 }, [165] = { "couture", .55, { 1, .86, .74 } }, [393] = { "couture", .5, { .9, .86, .8 } }, [171] = { "alchimie", .62 }, [129] = { "alchimie", .55, { .9, 1, 1 } }, [182] = { "nature", .6 }, [333] = { "arcane", .6 }, [185] = { "camp", .7 }, [356] = { "lune", .6 }, [186] = { "cretes", .6 } }
function B.Atelier(p) return p and (ATELIERS[p.parentProfessionID or 0] or ATELIERS[p.professionID or 0]) or ECRANS.metiers end
function B.Spe(i)
  local s = SPES[select(2, UnitClass("player"))] or SPES.MAGE
  s = s[(i - 1) % 3 + 1]
  return { s[1], .72, s[2] }, s[3] or LIEUX[s[1]].c
end
-- L'arbre où le personnage a mis le plus de points donne son ambiance.
function B.MaSpe()
  local ok, n = pcall(function()
    local config = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup() or 1)
    local arbre = C_Traits.GetConfigInfo(config).treeIDs[1]
    local g, ids, rang = C_Traits.GetGroupDisplayInfoByTreeID(arbre), {}, {}
    table.sort(g, function(a, b) return a.orderIndex < b.orderIndex end)
    for i, a in ipairs(g) do ids[i] = a.groupID rang[a.groupID] = i end
    local haut, qui = -1, 1
    for _, d in ipairs(C_Traits.GetGroupCurrencyInfo(config, ids)) do local v = d.currencyInfos[1] and d.currencyInfos[1].spent or 0 if v > haut or v == haut and rang[d.traitNodeGroupID] < qui then haut, qui = v, rang[d.traitNodeGroupID] end end
    return qui
  end)
  return ok and n or 1
end
-- L'ambiance d'un joueur : le premier lieu de sa classe. Sans classe connue, la nuit étoilée.
function B.Ambiance(code)
  local s = SPES[code or ""]
  if not s then return "ciel", { 1, 1, 1 }, LIEUX.ciel.c end
  s = code == "MAGE" and s[3] or s[1]
  return s[1], s[2] or { 1, 1, 1 }, s[3] or LIEUX[s[1]].c
end
local function uni() local d = B.db.decors if d == "theme" then d = B.theme.decors or "lieux" end return d == "uni" end
function B.Accent(nom) if uni() then return end local e = ECRANS[ALIAS[nom] or nom] return e and LIEUX[e[1]].c end
function B.Lieu(cle)
  local e = ECRANS[cle]
  if uni() then return e or { "uni" }, B.GLACE end
  if e then return e, LIEUX[e[1]].c end
  local s, c = B.Spe(B.MaSpe())
  -- Décor assombri derrière la grille de talents.
  if cle == "talents" then s[2] = .6 end
  return s, c
end

local GRAINS = {
  poussiere = { n = 26, vx = 0, vy = 14, dv = 12, t = 5, dt = 9, a = .2 }, monte = { n = 38, vx = 0, vy = 34, dv = 40, t = 5, dt = 11, a = .34 }, braise = { n = 46, vx = 14, vy = 70, dv = 110, t = 4, dt = 8, a = .7, vif = 7 },
  neige = { n = 60, vx = -16, vy = -46, dv = -60, t = 6, dt = 10, a = .5, blanc = true }, pluie = { n = 60, vx = -170, vy = -1150, dv = -500, t = 2, dt = 1, a = .3, long = 46 }, luciole = { n = 30, vx = 5, vy = 5, dv = 10, t = 9, dt = 12, a = .75, vif = 1.6 }, plume = { n = 30, vx = 46, vy = 7, dv = 14, t = 6, dt = 12, a = .4, blanc = true },
}
-- Construit les couches dans le décor commun. Rend une fonction appelée à chaque image : (dt, présence de 0 à 1).
function B.Paysage(decor)
  local cadre = CreateFrame("Frame", nil, decor) cadre:SetAllPoints() cadre:SetFrameLevel(2) cadre:SetAlpha(0)
  -- Le coin de la minicarte reste ouvert sur le jeu.
  local trou = cadre:CreateMaskTexture() B.ImageMasque(trou, B.IMG .. "trou", "CLAMP", "CLAMP") trou:SetAllPoints()
  -- Ordre fixe : lieu 2 et 3, ce qui vit devant 4, voiles 5, lumières 6, écran 10, navigation 40.
  local devant = CreateFrame("Frame", nil, cadre) devant:SetAllPoints() devant:SetFrameLevel(4)
  local couches = {}
  for i = 1, 2 do
    local c = CreateFrame("Frame", nil, cadre) c:SetAllPoints() c:SetFrameLevel(2) c:SetAlpha(0) c:Hide()
    c.im = c:CreateTexture(nil, "BACKGROUND", nil, -8) B.Decoupe(c.im, trou)
    c.lum, c.nues, c.v, c.but, c.age = {}, {}, 0, 0, 9
    for k = 1, 3 do c.lum[k] = B.Lumiere(c, "lueur", 1, 1, FEU, 1, "BACKGROUND", -6) B.Decoupe(c.lum[k], trou) end
    for k = 1, 3 do c.nues[k] = B.Lumiere(c, "nuee", 1300 + k * 200, 330 + k * 60, FEU, 1, "BACKGROUND", -5) B.Decoupe(c.nues[k], trou) c.nues[k].x = k * 760 - 700 end
    c.roue = B.Lumiere(c, "spirale", 1, 1, FEU, 1, "BACKGROUND", -5)
    couches[i] = c
  end
  local flash = B.Lumiere(devant, "lueur", 2600, 1700, { .7, .85, 1 }, 1, "BACKGROUND", -4) flash:SetPoint("CENTER", cadre, "TOPLEFT", 1290, -330) flash:SetAlpha(0) B.Decoupe(flash, trou)
  local filante = B.Lumiere(devant, "fuite", 300, 3, { 1, 1, 1 }, 1, "BACKGROUND", -4) filante:SetAlpha(0) filante:SetRotation(2.75)
  local grains = {}
  for i = 1, 60 do local g = B.Lumiere(devant, "point", 1, 1, B.GLACE, 1, "ARTWORK", 1) g.x, g.y, g.k, g.f = math.random() * 1920, math.random() * 1080, math.random(), math.random() * 6.28 g:SetAlpha(0) grains[i] = g end
  -- Ce qui traverse le lieu : lettres au vent, oiseaux, pages. { image, nombre, vitesse, montée, taille, couleur, battement }
  local troupe = {}
  for i = 1, 9 do local a = devant:CreateTexture(nil, "ARTWORK", nil, 0) B.Decoupe(a, trou) a.x, a.y, a.k, a.f = math.random() * 1500 + 500, 260 + math.random() * 720, math.random(), math.random() * 6.28 a:SetAlpha(0) troupe[i] = a end
  local elan, sx, sy = 0, 0, 0
  local la, t, px, py, orage, etoile, genre = 1, 0, 0, 0, 4, 3, GRAINS.poussiere
  local actuel, bas_, haut__ = nil, 260, 980
  -- « doux » : on était déjà là, seule la lumière change.
  local force
  function B.FondLieu(e, sens, c, doux)
    -- Fond uni : la couleur du thème, sans lieu ni particules.
    if uni() then
      actuel = nil
      if c and decor.Teinte then decor.Teinte(c) end
      local k = couches[la]
      k.d, k.age, k.but, k.v = nil, 9, 1, 1
      k.im:SetTexture(B.BLANC) k.im:SetVertexColor(B.FOND[1] * .9, B.FOND[2] * .9, B.FOND[3] * .9)
      for _, t in ipairs(k.lum) do t:Hide() end for _, t in ipairs(k.nues) do t:Hide() end k.roue:Hide() k:Show()
      return
    end
    if c and decor.Teinte then decor.Teinte(c) end
    -- Même lieu : seule sa clarté peut changer d'un écran à l'autre.
    if actuel and actuel[1] == e[1] and actuel[3] == e[3] then
      local k, w = e[2] * B.db.decorForce, e[3] or { 1, 1, 1 }
      if k ~= force then force = k couches[la].im:SetVertexColor(k * w[1], k * w[2], k * w[3]) end
      return
    end
    actuel = e
    local d = LIEUX[e[1]]
    couches[la].but = 0
    la = 3 - la
    c = couches[la]
    c.d, c.age, c.but, c.sens = d, B.db.anims and not doux and 0 or 9, 1, sens or 0
    local k, w = e[2] * B.db.decorForce, e[3] or { 1, 1, 1 }
    force = k
    c.im:SetTexture([[Interface\AddOns\BIGILUA\Decors\]] .. e[1]) c.im:SetVertexColor(k * w[1], k * w[2], k * w[3])
    for i, l in ipairs(c.lum) do local q = d.foyers and d.foyers[i] l:SetShown(q ~= nil) if q then l:SetVertexColor(q[4][1], q[4][2], q[4][3]) l:SetSize(q[3], q[3]) end end
    for _, n in ipairs(c.nues) do n:SetShown(d.brume ~= nil) if d.brume then n:SetVertexColor(d.brume[1], d.brume[2], d.brume[3]) end end
    c.roue:SetShown(d.tourne ~= nil) if d.tourne then local r = d.tourne c.roue:SetVertexColor(r[4][1], r[4][2], r[4][3]) c.roue:SetSize(r[3], r[3]) end
    genre = GRAINS[d.grains]
    elan = B.db.anims and not doux and 1 or 0
    local q = d.acteurs
    -- Bande verticale réservée, pour ne pas passer derrière du texte.
    local couloir = d.couloir or { 260, 980 } bas_, haut__ = couloir[1], couloir[2]
    for _, a in ipairs(troupe) do a.y = bas_ + math.random() * (haut__ - bas_) end
    for i, a in ipairs(troupe) do a:SetAlpha(0) if q and i <= q[2] then a:SetTexture(B.IMG .. q[1]) a:SetVertexColor(q[6][1], q[6][2], q[6][3]) end end
    local bl = genre.blanc
    for i, g in ipairs(grains) do g.s = genre.t + genre.dt * g.k * g.k g.vy = genre.vy + genre.dv * g.k g:SetSize(g.s, genre.long or g.s) g:SetVertexColor(bl and 1 or d.c[1], bl and .97 or d.c[2], bl and .94 or d.c[3]) if i > genre.n then g:SetAlpha(0) end end
    c:Show()
  end
  return function(dt, s)
    cadre:SetAlpha(s)
    if s <= 0 then return end
    local vif = B.db.anims
    if vif then t = t + dt end
    local x, y = GetCursorPosition()
    local e = UIParent:GetEffectiveScale()
    if vif then px = B.Vers(px, x / math.max(1, UIParent:GetWidth() * e) * 2 - 1, dt, 3) py = B.Vers(py, y / math.max(1, UIParent:GetHeight() * e) * 2 - 1, dt, 3) end
    for i, c in ipairs(couches) do
      if c.v ~= c.but or c.but > 0 then
        c.v = B.Vers(c.v, c.but, dt, c.but > 0 and 7 or 4)
        if math.abs(c.v - c.but) < .004 then c.v = c.but end
        c.age = c.age + dt
        -- Zoom d'entrée, puis oscillation lente.
        local a = 1 - B.Sortie(c.age / 1.5)
        local z = 1.05 + .010 * math.sin(t * .21) + .09 * a
        local w, h = 1920 * z, 1080 * z
        local ox, oy = -px * 15 + (c.sens or 0) * 90 * a, -py * 9
        c.im:SetSize(w, h) c.im:SetPoint("CENTER", ox, oy)
        c:SetFrameLevel(i == la and 3 or 2)
        c:SetAlpha(c.v)
        local d = c.d
        if d then
          for k, q in ipairs(d.foyers or {}) do
            local f = q[4] == FEU and .74 + .12 * math.sin(t * 7.3 + k) + .09 * math.sin(t * 13.7 + k * 2) + .05 * math.sin(t * 23.1) or .85 + .15 * math.sin(t * 1.3 + k * 2)
            c.lum[k]:SetPoint("CENTER", cadre, "CENTER", ox + (q[1] - .5) * w, oy + (.5 - q[2]) * h) c.lum[k]:SetAlpha(q[5] * f)
          end
          if d.brume then for k, n in ipairs(c.nues) do
            n.x = n.x + (vif and dt or 0) * (9 + 7 * k) if n.x > 2700 then n.x = -780 end
            n:SetPoint("CENTER", cadre, "BOTTOMLEFT", n.x - px * (18 + 12 * k), 90 + k * 95 + 14 * math.sin(t * .3 + k)) n:SetAlpha(d.brume[4] * math.min(1, math.max(0, (n.x + 780) / 600), math.max(0, (2700 - n.x) / 600)))
          end end
          if d.tourne then local r = d.tourne c.roue:SetPoint("CENTER", cadre, "CENTER", ox + (r[1] - .5) * w, oy + (.5 - r[2]) * h) c.roue:SetRotation(-t * .35) c.roue:SetAlpha(r[5] * (.8 + .2 * math.sin(t * .9))) end
        end
        if c.v == 0 then c:Hide() end
      end
    end
    local d = couches[la].d
    if not vif or not d then return end
    if d.eclair then orage = orage - dt if orage < 0 then orage = 3.5 + math.random() * 5 B.Tween(flash, "m_e", 0, 1, .75, function(_, v) flash:SetAlpha(math.max(0, 1 - v * 5, v > .24 and .7 * (1 - (v - .24) * 1.6) or 0) * .55) end) end end
    if d.etoile then etoile = etoile - dt if etoile < 0 then etoile = 4 + math.random() * 6 local x0, y0 = 900 + math.random() * 700, -60 - math.random() * 170 B.Tween(filante, "m_e", 0, 1, .8, function(_, v) filante:SetPoint("CENTER", cadre, "TOPLEFT", x0 - 560 * v, y0 - 232 * v) filante:SetAlpha(math.sin(v * math.pi) * .8) end) end end
    -- Particules accélérées à l'arrivée.
    elan = math.max(0, elan - dt / 1.4)
    local souffle = 1 + 7 * elan * elan
    x, y = x / (UIParent:GetWidth() * e) * 1920, y / (UIParent:GetHeight() * e) * 1080
    local vx, vy = (x - sx) / math.max(dt, .001), (y - sy) / math.max(dt, .001)
    sx, sy = x, y
    local q = d.acteurs
    if q then for i = 1, q[2] do
      local a = troupe[i]
      local v = .6 + .8 * a.k
      a.x = a.x + q[3] * v * dt * (1 + 2 * elan) a.y = a.y + (q[4] * v * .4 + math.sin(t * .8 + a.f) * q[4]) * dt
      if a.x > 2000 then a.x, a.y = 380, bas_ + math.random() * (haut__ - bas_) end
      if a.y > haut__ + 30 then a.y = bas_ elseif a.y < bas_ - 30 then a.y = haut__ end
      local s = q[5] * (.5 + .9 * a.k)
      if q[7] then a:SetSize(s, s * (.16 + .34 * math.abs(math.sin(t * (4 + 2 * a.k) + a.f)))) a:SetRotation(.1 * math.sin(t + a.f)) else a:SetSize(s, s * (.45 + .3 * math.abs(math.sin(t * .9 * v + a.f)))) a:SetRotation(.5 * math.sin(t * .7 + a.f)) end
      a:SetPoint("CENTER", cadre, "BOTTOMLEFT", a.x - px * (10 + 26 * a.k), a.y - py * 12 + (haut__ < 400 and 620 or 0) * elan * elan * a.k)
      a:SetAlpha((q[7] and .85 or .62) * math.min(1, math.max(0, (a.x - 380) / 420), math.max(0, (2000 - a.x) / 200)) * (1 - elan * .6))
    end end
    for i = 1, genre.n do
      local g = grains[i]
      -- Les particules proches s'écartent de la souris.
      local ex, ey = g.x - x, g.y - y
      local dd = ex * ex + ey * ey
      if dd < 22500 then local p = 1 - math.sqrt(dd) / 150 g.ux, g.uy = (g.ux or 0) + (ex * 5 + math.max(-900, math.min(900, vx)) * .9) * p * dt * 3, (g.uy or 0) + (ey * 5 + math.max(-900, math.min(900, vy)) * .9) * p * dt * 3 end
      if g.ux then local fr = math.exp(-dt * 2.2) g.ux, g.uy = g.ux * fr, g.uy * fr g.x, g.y = g.x + g.ux * dt, g.y + g.uy * dt end
      g.x = g.x + (genre.vx * souffle + math.sin(t * .7 + g.f) * 12) * dt g.y = g.y + g.vy * souffle * dt
      if g.y > 1100 then g.y, g.x = -20, math.random() * 1920 elseif g.y < -40 then g.y, g.x = 1110, math.random() * 2100 end
      if g.x > 1960 then g.x = -30 elseif g.x < -40 then g.x = 1950 end
      g:SetPoint("CENTER", cadre, "BOTTOMLEFT", g.x - px * (8 + 30 * g.k), g.y - py * (4 + 16 * g.k))
      -- Moins de particules à gauche, côté texte.
      g:SetAlpha(genre.a * (.55 + .45 * math.sin(t * (genre.vif or 1.1) + g.f)) * (.35 + .65 * math.min(1, g.x / 1100)))
    end
  end
end
