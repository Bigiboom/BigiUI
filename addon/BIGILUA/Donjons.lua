local _, B = ...
-- Donjons : combien d'entrées dans l'heure, quels verrous sur quel personnage, et le journal de chaque passage.
-- Le jeu refuse une nouvelle instance au-delà d'un certain nombre par heure, sans dire quand la suivante s'ouvre.
local connu = B.Connu
local HEURE, GARDE = 3600, 200
local D = {}
B.Donjons = D
local function lieu()
  local d = BIGILUA_DB
  if type(d.donjons) ~= "table" then d.donjons = {} end
  if type(d.donjons.journal) ~= "table" then d.donjons.journal = {} end
  if type(d.donjons.verrous) ~= "table" then d.donjons.verrous = {} end
  return d.donjons
end
local function royaume() local r = GetRealmName and GetRealmName() return connu(r) and r or "" end
local run -- passage en cours

-- Entrées de la dernière heure, tous personnages du royaume : la limite est commune au compte.
function D.Heure()
  local ici, t, l = royaume(), time(), {}
  for _, x in ipairs(lieu().journal) do if type(x.d) == "number" and (x.ou or ici) == ici and t - x.d < HEURE and x.d <= t then l[#l + 1] = x.d end end
  table.sort(l)
  -- Secondes avant qu'une place se libère, seulement quand la limite est atteinte.
  local max = B.db.donjonsLimite
  return #l, max, #l >= max and math.max(0, HEURE - (t - l[#l - max + 1])) or nil
end
function D.Journal() return lieu().journal end
function D.Verrous()
  local l, t = {}, time()
  for qui, v in pairs(lieu().verrous) do if type(v) == "table" then for _, x in ipairs(v) do if type(x.fin) == "number" and x.fin > t then l[#l + 1] = { qui = qui, nom = x.nom, fin = x.fin, fait = x.fait, total = x.total, taille = x.taille } end end end end
  local moi = B.CleProfil()
  table.sort(l, function(a, b) if (a.qui == moi) ~= (b.qui == moi) then return a.qui == moi end if a.qui ~= b.qui then return a.qui < b.qui end return a.fin < b.fin end)
  return l
end
function D.Duree(s)
  s = math.max(0, math.floor(s))
  if s >= 86400 then return math.floor(s / 86400) .. " j " .. math.floor(s % 86400 / 3600) .. " h" end
  if s >= 3600 then return math.floor(s / 3600) .. " h " .. ("%02d"):format(math.floor(s % 3600 / 60)) end
  return s >= 60 and math.floor(s / 60) .. " min" or s .. " s"
end
function D.Oublie() lieu().journal = { run } end

B.modules[#B.modules + 1] = { "donjons", function()
  local xp, xpMax, argent, vu -- derniers relevés
  local reinit = {} -- donjons réinitialisés depuis le dernier passage
  local function dedans() local la, genre = IsInInstance() return la and (genre == "party" or genre == "raid") end
  local function dit()
    local n, max, attente = D.Heure()
    if not B.db.donjonsAvis or not B.Avis or run and run.raid then return end
    B.Avis(attente and "Instances : " .. n .. " sur " .. max .. ", place libre dans " .. D.Duree(attente) or "Instance " .. n .. " sur " .. max .. " dans l'heure")
  end
  local function neuf(nom, id, raid, copie)
    local j = lieu().journal
    run = { nom = nom, id = id, raid = raid or nil, qui = B.CleProfil(), ou = royaume(), d = time(), f = time(), xp = 0, or_ = 0, morts = 0, niv = UnitLevel("player"), copie = copie }
    table.insert(j, 1, run)
    while #j > GARDE do table.remove(j) end
    reinit[nom] = nil
    dit()
  end
  local function entre()
    if not dedans() then
      if run then run.f = time() run = nil end
      return
    end
    local nom, genre, _, _, _, _, _, id = GetInstanceInfo()
    if not connu(nom) or not nom or not connu(id) then return end
    xp, xpMax, argent = UnitXP("player"), UnitXPMax("player"), GetMoney()
    if run and run.id == id then return end
    -- Retour dans la même instance, après une mort ou une déconnexion : le passage reprend. Le numéro de copie tranche ensuite.
    for _, x in ipairs(lieu().journal) do
      if x.qui == B.CleProfil() and x.id == id then
        if not reinit[nom] and time() - (x.f or 0) < 1800 then run = x return end
        break
      end
    end
    neuf(nom, id, genre == "raid")
  end
  -- Chaque créature porte le numéro de la copie du donjon : un numéro différent est une nouvelle instance.
  local function copie(u)
    if not run then return end
    local g = UnitGUID(u)
    if not connu(g) or type(g) ~= "string" then return end
    local genre, _, _, id, c = strsplit("-", g)
    if genre ~= "Creature" and genre ~= "Vehicle" or tonumber(id) ~= run.id or not c then return end
    if run.copie and run.copie ~= c then
      run.f = vu or run.f
      neuf(run.nom, run.id, run.raid, c)
    else run.copie = c end
    vu = time()
  end
  local function verrous()
    local n, l = GetNumSavedInstances and GetNumSavedInstances() or 0, {}
    for i = 1, connu(n) and n or 0 do
      local nom, _, reste, _, pris, prolonge, _, _, taille, _, total, fait = GetSavedInstanceInfo(i)
      if connu(nom) and nom and connu(reste) and type(reste) == "number" and reste > 0 and (pris or prolonge) then l[#l + 1] = { nom = nom, fin = time() + reste, fait = connu(fait) and fait or nil, total = connu(total) and total or nil, taille = taille } end
    end
    lieu().verrous[B.CleProfil()] = #l > 0 and l or nil
  end
  -- « %s a été réinitialisé. » : le modèle du jeu, dans sa langue.
  local modele = INSTANCE_RESET_SUCCESS and "^" .. INSTANCE_RESET_SUCCESS:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1"):gsub("%%s", "(.+)") .. "$"
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "UPDATE_INSTANCE_INFO", "PLAYER_XP_UPDATE", "PLAYER_MONEY", "PLAYER_DEAD", "PLAYER_LOGOUT", "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "CHAT_MSG_SYSTEM", "BOSS_KILL", "ENCOUNTER_END" }) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde("donjons", function(_, n, a)
    if n == "PLAYER_ENTERING_WORLD" or n == "ZONE_CHANGED_NEW_AREA" then
      entre()
      if n == "PLAYER_ENTERING_WORLD" and RequestRaidInfo then RequestRaidInfo() end
    elseif n == "UPDATE_INSTANCE_INFO" then verrous()
    elseif n == "CHAT_MSG_SYSTEM" then local quoi = modele and connu(a) and a and a:match(modele) if quoi then reinit[quoi] = true end
    elseif n == "ENCOUNTER_END" or n == "BOSS_KILL" then if RequestRaidInfo then RequestRaidInfo() end
    elseif not run then return
    elseif n == "PLAYER_XP_UPDATE" then
      local v, m = UnitXP("player"), UnitXPMax("player")
      if connu(v) and connu(xp) and xp then run.xp = run.xp + (v >= xp and m == xpMax and v - xp or xpMax - xp + v) end
      xp, xpMax = v, m
    elseif n == "PLAYER_MONEY" then local v = GetMoney() if argent then run.or_ = run.or_ + v - argent end argent = v
    elseif n == "PLAYER_DEAD" then run.morts = run.morts + 1
    elseif n == "PLAYER_LOGOUT" then run.f = time()
    elseif n == "NAME_PLATE_UNIT_ADDED" then copie(a) else copie("target") end
  end))
  -- Le jeu peut s'arrêter sans prévenir : la fin du passage avance avec lui.
  C_Timer.NewTicker(15, B.Garde("donjons", function() if run and dedans() then run.f = time() end end))
  if IsLoggedIn and IsLoggedIn() then entre() end
end }

-- Fenêtre : à gauche l'heure en cours et les verrous, à droite les passages.
B.ModuleFenetre("journal des donjons", function()
  if B.Eteint("donjons") then return end
  local G, f = B.GLACE, nil
  local function court(q) return (tostring(q):match("^[^%-]+") or q) end
  local function maj(_, neuf)
    local n, max, attente = D.Heure()
    f.n:SetText(n .. " / " .. max)
    f.a:SetText(attente and "Place libre dans " .. D.Duree(attente) or n == 0 and "Aucune instance dans l'heure" or "instances dans l'heure")
    if attente then f.a:SetTextColor(B.OR[1], B.OR[2], B.OR[3]) else f.a:SetTextColor(.78, .85, .89) end
    f.jauge:SetValue(math.min(1, n / max))
    local v = D.Verrous()
    f.verrous.Donne(v, neuf) f.sans:SetShown(#v == 0)
    local l, tx, tt = {}, 0, 0
    for _, x in ipairs(D.Journal()) do if type(x.d) == "number" and type(x.f) == "number" then l[#l + 1] = x tx, tt = tx + (x.xp or 0), tt + x.f - x.d end end
    f.passages.Donne(l, neuf) f.rien:SetShown(#l == 0)
    f.total:SetText(#l > 0 and #l .. (#l > 1 and " passages, " or " passage, ") .. D.Duree(tt) .. (tx > 0 and ", " .. BreakUpLargeNumbers(tx) .. " XP" or "") or "")
  end
  f = B.Fen({ cle = "passages", titre = "Donjons", l = 1010, h = 620, y = 20, maj = B.Garde("donjons", maj), evs = { "UPDATE_INSTANCE_INFO" }, ouvre = function() if RequestRaidInfo then RequestRaidInfo() end end })
  C_Timer.NewTicker(10, f.Rafraichit) -- le compte de l'heure et l'attente avancent, fenêtre ouverte
  local dos = CreateFrame("Frame", nil, f) dos:SetPoint("TOPLEFT", -34, 26) dos:SetPoint("BOTTOMRIGHT", 34, -30) dos:SetFrameLevel(math.max(1, f:GetFrameLevel() - 1)) dos:EnableMouse(true)
  local om = dos:CreateTexture(nil, "BACKGROUND", nil, -8) om:SetTexture(B.IMG .. "nuit") om:SetPoint("TOPLEFT", -60, 46) om:SetPoint("BOTTOMRIGHT", 60, -70) om:SetVertexColor(0, 0, 0, .8)
  B.Carte(dos, 14, .03, .045, .062, .96) B.Bord(dos, 14, 1, 1, 1, .1)
  local lum = B.Lumiere(dos, "lueur", 700, 420, G, .16, "BACKGROUND", 3) lum:SetPoint("CENTER", dos, "TOPLEFT", 200, -20)
  local function titre(s, x, y) local t = B.Texte(f, 21, "LEFT", "Light") t:SetPoint("TOPLEFT", x, y) t:SetText(s) return t end
  f.n = B.Texte(f, 46, "LEFT", "Light") f.n:SetPoint("TOPLEFT", 0, -64)
  f.a = B.Texte(f, 16, "LEFT") f.a:SetPoint("TOPLEFT", 2, -122)
  local cadre = CreateFrame("Frame", nil, f) cadre:SetSize(300, 5) cadre:SetPoint("TOPLEFT", 0, -150)
  f.jauge = B.Barre(cadre, G) f.jauge:SetAllPoints() f.jauge:SetMinMaxValues(0, 1)
  titre("Verrous", 0, -186)
  f.verrous = B.Liste(f, 310, 360, 54, function(r)
    r.t = B.Texte(r, 17, "LEFT") r.t:SetPoint("TOPLEFT", 2, -6) r.t:SetSize(210, 22) r.t:SetWordWrap(false)
    r.q = B.Texte(r, 14, "LEFT") r.q:SetPoint("TOPLEFT", 2, -29) r.q:SetSize(210, 18) r.q:SetWordWrap(false)
    r.f = B.Texte(r, 15, "RIGHT") r.f:SetPoint("TOPRIGHT", -8, -8)
    r.b = B.Texte(r, 14, "RIGHT") r.b:SetPoint("TOPRIGHT", -8, -29) r.b:SetTextColor(.66, .74, .8)
  end, function(r, d)
    r.t:SetText(d.nom) r.q:SetText(court(d.qui)) if d.qui == B.CleProfil() then r.q:SetTextColor(G[1], G[2], G[3]) else r.q:SetTextColor(.68, .76, .81) end
    r.f:SetText(D.Duree(d.fin - time())) r.b:SetText(d.total and d.total > 0 and d.fait and d.fait .. " / " .. d.total or "")
  end) f.verrous:SetPoint("TOPLEFT", 0, -220)
  f.sans = B.Texte(f, 16, "LEFT") f.sans:SetPoint("TOPLEFT", 2, -226) f.sans:SetWidth(300) f.sans:SetTextColor(.74, .81, .85) f.sans:SetText("Aucun verrou. Chaque personnage est relevé à sa connexion.")
  titre("Passages", 350, -64)
  f.total = B.Texte(f, 15, "RIGHT") f.total:SetPoint("TOPRIGHT", -8, -70) f.total:SetTextColor(.7, .78, .83)
  f.passages = B.Liste(f, 660, 490, 54, function(r)
    r.t = B.Texte(r, 18, "LEFT") r.t:SetPoint("TOPLEFT", 2, -5) r.t:SetSize(300, 23) r.t:SetWordWrap(false)
    r.q = B.Texte(r, 14, "LEFT") r.q:SetPoint("TOPLEFT", 2, -29) r.q:SetSize(300, 18) r.q:SetWordWrap(false) r.q:SetTextColor(.68, .76, .81)
    r.f = B.Texte(r, 18, "RIGHT") r.f:SetPoint("TOPRIGHT", -260, -5)
    r.m = B.Texte(r, 14, "RIGHT") r.m:SetPoint("TOPRIGHT", -260, -29) r.m:SetTextColor(1, .55, .48)
    r.x = B.Texte(r, 17, "RIGHT") r.x:SetPoint("TOPRIGHT", -8, -5)
    r.o = B.Texte(r, 14, "RIGHT") r.o:SetPoint("TOPRIGHT", -8, -29)
  end, function(r, d)
    local s = d.f - d.d
    r.t:SetText(d.nom or "") r.q:SetText(court(d.qui) .. (d.niv and "  niveau " .. d.niv or "") .. "   " .. date("%d/%m à %H:%M", d.d))
    r.f:SetText(D.Duree(s)) r.m:SetText((d.morts or 0) > 0 and d.morts .. (d.morts > 1 and " morts" or " mort") or "")
    r.x:SetText((d.xp or 0) > 0 and BreakUpLargeNumbers(d.xp) .. " XP" .. (s > 300 and "  |cffa9b8c1" .. BreakUpLargeNumbers(math.floor(d.xp / s * 3600)) .. " /h|r" or "") or "")
    local o = d.or_ or 0 r.o:SetText(o == 0 and "" or (o < 0 and "- " or "") .. B.Argent(math.abs(o)))
  end) f.passages:SetPoint("TOPLEFT", 350, -100)
  f.rien = B.Texte(f, 17, "LEFT") f.rien:SetPoint("TOPLEFT", 352, -110) f.rien:SetTextColor(.78, .85, .89) f.rien:SetText("Le prochain donjon s'inscrira ici : durée, expérience, or et morts.")
  function B.PageDonjons() f.temoin:SetShown(not f.temoin:IsShown()) end
end)
