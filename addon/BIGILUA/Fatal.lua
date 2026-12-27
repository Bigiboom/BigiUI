local _, B = ...
-- Dégâts à venir : la part de vie que les effets sur la durée du joueur vont encore retirer à l'ennemi, marquée au bout de sa barre.
-- La vie d'un ennemi est cachée aux addons. L'addon calcule donc seulement ses propres dégâts, et le jeu fait la comparaison en dessinant.
local connu = B.Connu
local actifs, visees = {}, {}

-- Lecture des descriptions ----------------------------------------------------
local INSECABLE, FINE = "\194\160", "\226\128\175"
-- « 1 132 » devient 1132, et « de 34 à 36 » un seul nombre : le rang de chaque nombre reste celui de la description d'origine.
local function nombres(texte)
  texte = texte:gsub(INSECABLE, " "):gsub(FINE, " ")
  for _ = 1, 2 do texte = texte:gsub("(%d)[ .](%d%d%d)%f[%D]", "%1%2") end
  texte = texte:gsub("(%d+) à %d+", "%1")
  local l = {}
  for n in texte:gmatch("%d+[.,]?%d*") do l[#l + 1] = tonumber((n:gsub(",", "."):gsub("%.$", ""))) end
  return l, texte
end
local function puissance(ecole)
  -- Une école combinée compte pour la première des siennes.
  for i = 2, 7 do if bit.band(ecole, 2 ^ (i - 1)) > 0 then local v = GetSpellBonusDamage(i) return connu(v) and v or 0 end end
  return 0
end
-- Rend le total, la durée et le nombre de coups d'un sort, ou rien s'il n'est pas un effet sur la durée.
function B.LitDuree(id, points)
  local d = B.DUREES[id]
  if not d then return end
  local pas, duree, ecole, base, part, rang, rangDuree, genre = unpack(d)
  local texte = C_Spell.GetSpellDescription(id)
  local l, clair = {}, ""
  if connu(texte) and type(texte) == "string" then l, clair = nombres(texte) end
  if genre == "f" then
    -- Finisseur : une ligne par point de combo.
    local mieux
    for p, m, t in clair:gmatch("(%d+)%s*points?%s*:%s*(%d+)%D-(%d+)%s*s") do
      if tonumber(p) <= math.max(1, points or 5) then mieux = { tonumber(m), tonumber(t) } end
    end
    if not mieux then return end
    return mieux[1], mieux[2], math.floor(mieux[2] / pas + .5), pas, ecole, genre
  end
  local t = l[rangDuree]
  if t and t >= duree * .5 and t <= duree * 2 then duree = t end
  local coups = math.max(1, math.floor(duree / pas + .5))
  local v = l[rang]
  if v and genre:find("p") then v = v * coups end
  -- Un nombre très loin de la table du jeu n'est pas le bon : la valeur de base le remplace.
  if v and base > 0 and (v < base * .5 or v > base * 8) then v = nil end
  v = v or base
  if v <= 0 then return end
  -- Description sans la puissance des sorts : elle s'ajoute ici. Avec, le nombre affiché la contient déjà.
  local plus = part * puissance(ecole)
  if base > 0 and v - base < plus * .5 then v = v + plus end
  return v, duree, coups, pas, ecole, genre
end
-- Ce qu'il reste à prendre d'un effet, au coup près.
local function reste(d, t)
  local faits = math.max(0, math.min(d.coups, math.floor((t - d.debut) / d.pas + .02)))
  if not d.genre:find("m") then return d.total * (d.coups - faits) / d.coups end
  -- Plaie d'agonie : demi-dégâts au premier tiers, une fois et demie au dernier.
  local s = 0
  for i = faits + 1, d.coups do s = s + (i <= d.coups / 3 and .5 or i <= d.coups * 2 / 3 and 1 or 1.5) end
  return d.total * s / d.coups
end
B.ResteDuree = reste

-- Dessin ------------------------------------------------------------------------
-- Barre inversée accrochée au bout de la vie : elle couvre ce qui va partir. Aucune valeur n'est lue, tout est ancré.
local MARGE = 10000
function B.Repere(barre, l, h)
  local r = {}
  local cache = CreateFrame("Frame", nil, barre) cache:SetAllPoints(barre) cache:SetClipsChildren(true) cache:SetFrameLevel(barre:GetFrameLevel() + 1)
  local vie = barre:GetStatusBarTexture()
  local b = CreateFrame("StatusBar", nil, cache)
  b:SetStatusBarTexture(B.BLANC) b:SetStatusBarColor(.05, .02, .03) b:SetReverseFill(true) b:SetSize(l, h)
  b:SetPoint("TOPRIGHT", vie, "TOPRIGHT") b:SetPoint("BOTTOMRIGHT", vie, "BOTTOMRIGHT")
  b:SetMinMaxValues(0, 1) b:SetValue(0)
  local t = b:GetStatusBarTexture() t:SetAlpha(.62)
  if barre.masque then B.Decoupe(t, barre.masque) end
  if barre.bout then B.Decoupe(t, barre.bout) end
  -- Le trait marque la vie qu'il restera.
  local trait = b:CreateTexture(nil, "OVERLAY") trait:SetColorTexture(1, .78, .42) trait:SetWidth(2)
  trait:SetPoint("TOPLEFT", t, "TOPLEFT") trait:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT")
  if barre.masque then B.Decoupe(trait, barre.masque) end
  local braise = B.Lumiere(b, "lueur", 26, h * 2.4, { 1, .6, .25 }, .5, "OVERLAY", -1) braise:SetPoint("CENTER", trait)
  -- Le crâne n'entre dans sa fenêtre que si les dégâts atteignent la vie : le jeu compare, l'addon ne connaît pas la réponse.
  local k = math.max(14, math.min(24, h))
  local fen = CreateFrame("Frame", nil, barre) fen:SetSize(k, k) fen:SetPoint("LEFT", barre, "LEFT", math.max(4, h * .35), 0) fen:SetClipsChildren(true) fen:SetFrameLevel(barre:GetFrameLevel() + 6)
  local m = CreateFrame("StatusBar", nil, fen) m:SetStatusBarTexture(B.BLANC) m:SetSize(MARGE, k) m:SetPoint("RIGHT") m:GetStatusBarTexture():SetAlpha(0)
  m:SetMinMaxValues(0, 1) m:SetValue(0)
  local crane = B.Image(m, "crane", k, "OVERLAY") crane:SetPoint("RIGHT", m:GetStatusBarTexture(), "RIGHT") crane:SetVertexColor(1, .84, .55)
  r.barre, r.mort, r.crane, r.cache, r.fen = b, m, crane, cache, fen
  function r.Met(u, degats)
    if not degats or degats <= 0 then cache:Hide() fen:Hide() return end
    local v, max = B.Sante(u)
    b:SetMinMaxValues(0, max) b:SetValue(degats)
    m:SetMinMaxValues(0, v) m:SetValue(degats)
    cache:Show() fen:Show()
    crane:SetAlpha(.72 + .28 * math.sin(GetTime() * 5))
  end
  r.Met()
  return r
end

-- Suivi ----------------------------------------------------------------------------
-- Une cible se reconnaît à son identifiant quand le jeu le donne, sinon à sa barre de nom, sinon c'est « la cible ».
-- Ennemi portant ce nom, quand le sort est parti ailleurs que sur la cible (macro au survol ou sur le focus). Rend false s'il n'a pas de barre.
local cleDe
local function cleDuNom(nom)
  local function porte(u) local s = UnitName(u) return not connu(s) or s == nom or type(s) == "string" and s ~= "" and nom:sub(1, #s + 1) == s .. "-" end
  if not connu(nom) or type(nom) ~= "string" or nom == "" then return UnitExists("target") and cleDe("target") or false end
  if UnitExists("target") and porte("target") then return cleDe("target") end
  for u in pairs(B.plaquesActives or {}) do local s = UnitName(u) if connu(s) and s == nom then return cleDe(u) end end
  return false
end
function cleDe(u)
  local g = UnitGUID(u)
  if connu(g) then return g end
  if u ~= "target" then return u end
  for n in pairs(B.plaquesActives or {}) do local meme = UnitIsUnit(n, "target") if connu(meme) and meme then return n end end
  return "target"
end
-- Hors combat, le jeu dit combien d'effets du joueur porte l'ennemi. Moins que d'effets suivis : il s'en est débarrassé en rentrant chez lui. En combat, ce nombre est refusé.
local function verifie(u, l, t)
  if InCombatLockdown() or not C_UnitAuras.GetUnitAuraInstanceIDs then return end
  local ok, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, u, "HARMFUL|PLAYER")
  if not ok or not connu(ids) or type(ids) ~= "table" then return end
  local sur = {}
  -- Le temps que l'effet arrive et que le jeu l'annonce, il garde le bénéfice du doute. Une canalisation au sol ne pose rien sur l'ennemi.
  for nom, d in pairs(l) do if not d.genre:find("c") and t - d.debut > (d.vole and 2.6 or .8) then sur[#sur + 1] = nom end end
  if #sur <= #ids then return end
  table.sort(sur, function(a, b) return l[a].debut > l[b].debut end)
  for i = 1, #sur - #ids do l[sur[i]] = nil end
end
function B.DegatsAVenir(u)
  local l, s, t = actifs[cleDe(u)], 0, GetTime()
  if l then verifie(u, l, t) end
  for nom, d in pairs(l or {}) do if t >= d.fin then l[nom] = nil else s = s + reste(d, t) end end
  if l and not next(l) then actifs[cleDe(u)] = nil end
  return s
end

B.modules[#B.modules + 1] = { "dégâts à venir", function()
  local cible = B.cadreCible
  local rc = cible and B.Repere(cible.vie, B.db.cadreLarge, B.db.cadreVieHaut)
  local e = CreateFrame("Frame")
  local garde = 0
  local function peint()
    if rc then rc.Met("target", UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target") and B.DegatsAVenir("target") or nil) end
    for u, c in pairs(B.plaquesActives or {}) do
      local v = B.DegatsAVenir(u)
      if v > 0 and not c.repere then c.repere = B.Repere(c.vie, B.db.plaqueLarge - 4, B.db.plaqueHaut - 4) end
      if c.repere then c.repere.Met(u, v) end
    end
  end
  B.FatalPeint = peint
  -- Raté, résisté ou insensible autour du lancer : l'effet n'a pas pris. Le jeu l'annonce parfois juste avant la confirmation du lancer.
  -- 1 : tous les effets. 0 : les coups physiques seulement, un sort ne s'esquive pas.
  local RATES = { RESIST = 1, IMMUNE = 1, REFLECT = 1, EVADE = 1, MISS = 1, DODGE = 0, PARRY = 0, DEFLECT = 0 }
  local AVANT, APRES, VOL = .25, .3, 2.2
  local COURT = { [1] = .15, raid = .1 }
  local echecs = {}
  -- Boule de feu, Explosion pyrotechnique, Morsure de serpent, Flèche noire, Éclair de givrefeu : le résultat n'arrive qu'à l'impact.
  local VOLANTS = { 133, 11366, 1978, 3674, 401502 }
  local function vole(nom) for _, id in ipairs(VOLANTS) do if C_Spell.GetSpellName(id) == nom then return true end end return false end
  -- L'événement ne dit pas qui a lancé : l'école et le moment désignent l'effet. En raid, où les échecs des autres sont nombreux, seul le même instant compte.
  -- Vu en jeu : un sort d'ombre raté est annoncé « MISS » avec l'école physique. Cette école ne prouve donc rien.
  local function concerne(d, action, ecole)
    if d.ecole == 1 then return not connu(ecole) or ecole <= 1 end
    return RATES[action] == 1 and (not connu(ecole) or ecole <= 1 or bit.band(d.ecole, ecole) > 0)
  end
  -- L'arrivée d'un effet sur l'ennemi, 0,1 s au plus après le lancer, prouve que le sort a pris. Un effet retiré à tort revient alors.
  -- Passé ce délai, l'effet qui arrive vient d'un autre sort ou d'un autre joueur.
  local PRISE = .3
  local retires, aurasVues, attente = {}, {}, 0
  local x = CreateFrame("Frame")
  local function retire(cle, nom, d) retires[cle] = retires[cle] or {} retires[cle][nom] = d d.retire = GetTime() end
  local function arrive(u)
    local cle, t = cleDe(u), GetTime()
    -- Le même effet est annoncé pour la cible et pour sa barre de nom.
    if aurasVues[cle] == t then return end
    aurasVues[cle] = t
    local quoi, ou
    for _, l in ipairs({ actifs[cle] or {}, retires[cle] or {} }) do
      for _, d in pairs(l) do
        if not d.touche and t - (d.retire or d.debut) <= (d.vole and not d.retire and VOL + .3 or PRISE) then
          -- Le sort instantané le plus récent d'abord, puis le plus ancien de ceux qui volent.
          if not quoi or quoi.vole and not d.vole or quoi.vole == d.vole and (d.vole and d.debut < quoi.debut or not d.vole and d.debut > quoi.debut) then quoi, ou = d, l end
        end
      end
    end
    if not quoi then return end
    quoi.touche, quoi.retire = true, nil
    if ou == retires[cle] then
      ou[quoi.nom] = nil
      actifs[cle] = actifs[cle] or {}
      actifs[cle][quoi.nom] = quoi
      garde = 0
    end
  end
  local function pose(id, cle, points, lance)
    local total, duree, coups, pas, ecole, genre = B.LitDuree(id, points)
    if not total then return end
    local nom, t = C_Spell.GetSpellName(id) or id, GetTime()
    local d = { nom = nom, debut = t, fin = t + coups * pas + .3, total = total, coups = coups, pas = pas, ecole = ecole, genre = genre, vole = vole(nom) }
    attente = math.max(attente, t + VOL + .3) x:RegisterEvent("UNIT_AURA")
    if retires[cle] then retires[cle][nom] = nil end
    -- L'échec déjà annoncé doit suivre le départ du sort, sinon il appartient au coup précédent.
    local delai = ecole == 1 and COURT[1] or IsInRaid() and COURT.raid or AVANT
    for i, r in ipairs(echecs) do
      if r.cle == cle and not r.pris and not d.vole and t - r.t <= delai and (not lance or r.t >= lance) and concerne(d, r.action, r.ecole) then table.remove(echecs, i) retire(cle, nom, d) e:Show() return end
    end
    actifs[cle] = actifs[cle] or {}
    -- Un effet relancé puis raté laisse le précédent en place.
    d.avant = actifs[cle][nom]
    if d.avant then d.avant.avant = nil end
    actifs[cle][nom] = d
    garde = 0 e:Show()
  end
  local function coup(u, action, ecole)
    if not connu(action) or action ~= "WOUND" and RATES[action] == nil then return end
    local cle, t = cleDe(u), GetTime()
    local l, choisi = actifs[cle], nil
    if action == "WOUND" then
      -- Touché : un échec qui suit vient d'un autre sort. Avec un effet précédent encore en place, le coup peut venir de lui et ne prouve rien.
      for _, d in pairs(l or {}) do if d.vole and not d.avant and connu(ecole) and bit.band(d.ecole, ecole) > 0 then d.touche = true end end
      return
    end
    for i = #echecs, 1, -1 do
      local r = echecs[i]
      -- Le même échec arrive deux fois, pour la cible et pour sa barre de nom.
      if r.cle == cle and r.t == t and r.action == action and r.u ~= u then return end
      if t - r.t > .5 then table.remove(echecs, i) end
    end
    for nom, d in pairs(l or {}) do
      -- Un coup blanc esquivé arrive au même moment qu'un saignement : la fenêtre est plus courte.
      local delai = d.ecole == 1 and COURT[1] or IsInRaid() and COURT.raid or d.vole and VOL or APRES
      if not d.touche and t - d.debut <= delai and concerne(d, action, ecole) and (not choisi or d.debut > l[choisi].debut) then choisi = nom end
    end
    if choisi then
      local d = l[choisi]
      l[choisi] = d.avant
      retire(cle, choisi, d)
      garde = 0
    end
    echecs[#echecs + 1] = { cle = cle, u = u, action = action, ecole = ecole, t = t, pris = choisi ~= nil }
  end
  e:Hide()
  e:SetScript("OnUpdate", B.Garde("dégâts à venir", function(_, dt)
    garde = garde - dt
    if garde > 0 then return end
    garde = .1
    -- Les ennemis partis avant la fin de l'effet ne laissent rien derrière eux.
    local t = GetTime()
    for cle, l in pairs(actifs) do
      for nom, d in pairs(l) do if t >= d.fin then l[nom] = nil end end
      if not next(l) then actifs[cle] = nil end
    end
    peint()
    if t > attente then x:UnregisterEvent("UNIT_AURA") retires, aurasVues = {}, {} end
    if not next(actifs) and t > attente then e:Hide() end
  end))
  for _, n in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_CHANNEL_STOP" }) do x:RegisterUnitEvent(n, "player") end
  for _, n in ipairs({ "UNIT_COMBAT", "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_ENTERING_WORLD" }) do x:RegisterEvent(n) end
  x:SetScript("OnEvent", B.Garde("dégâts à venir", function(_, n, u, a, b, c, ecole)
    if n == "UNIT_SPELLCAST_SENT" then
      -- La cible peut changer avant la fin de l'incantation : elle est retenue dès le départ.
      if connu(b) and connu(c) and B.DUREES[c] then
        local p = GetComboPoints and GetComboPoints("player", "target")
        visees[b] = { cle = cleDuNom(a), points = connu(p) and p or 5, t = GetTime() }
      end
    elseif n == "UNIT_SPELLCAST_SUCCEEDED" then
      if not connu(a) or not connu(b) or not B.DUREES[b] then return end
      local v = visees[a] visees[a] = nil
      if v then if v.cle then pose(b, v.cle, v.points, v.t) end elseif UnitExists("target") and UnitCanAttack("player", "target") then pose(b, cleDe("target"), 5) end
      for k, o in pairs(visees) do if GetTime() - o.t > 15 then visees[k] = nil end end
    elseif n == "UNIT_SPELLCAST_CHANNEL_STOP" then
      -- Canalisation interrompue ou finie : plus rien à venir d'elle.
      for _, l in pairs(actifs) do for nom, d in pairs(l) do if d.genre:find("c") then l[nom] = nil end end end
      garde = 0
    elseif n == "UNIT_COMBAT" then
      if connu(u) and (u == "target" or u:find("^nameplate")) then coup(u, a, ecole) end
    elseif n == "UNIT_AURA" then
      -- La liste des effets ajoutés est cachée en combat, mais elle est absente quand rien n'arrive.
      if connu(u) and (u == "target" or u:find("^nameplate")) and type(a) == "table" then
        local ajout = a.addedAuras
        if issecretvalue and issecretvalue(ajout) or type(ajout) == "table" then arrive(u) end
      end
    -- Une barre de nom sert ensuite à un autre ennemi.
    elseif n == "NAME_PLATE_UNIT_REMOVED" then actifs[u], retires[u] = nil, nil
    elseif n == "NAME_PLATE_UNIT_ADDED" then if next(actifs) then garde = 0 end
    elseif n == "PLAYER_ENTERING_WORLD" then for k in pairs(actifs) do actifs[k] = nil end retires, aurasVues = {}, {} peint()
    else actifs.target, retires.target = nil, nil peint() end
  end))
end }
