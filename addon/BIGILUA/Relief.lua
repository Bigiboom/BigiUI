-- Hauteur exacte du terrain, pour poser un tracé sur le sol.
-- Les addons BIGILUA_Relief_* portent 129 × 129 hauteurs par bloc de 533,33 m (outils/relief.mjs), chargés à l'arrivée sur leur continent.
-- Les cartes de marche de BigiTools connaissent en plus les ponts et les bâtiments, par marches de deux mètres.
local _, B = ...
local floor, byte = math.floor, string.byte
local L, BLOC, PAS = 129, 1600 / 3, 128
local ADDONS = { [0] = "BIGILUA_Relief_EK", [1] = "BIGILUA_Relief_Kalimdor", [2991] = "BIGILUA_Relief_Zephras" }
local blocs, file, essaye, nombre = {}, {}, {}, 0

-- Remplacé par les tests hors du jeu.
function B.deplie(s)
  local E = C_EncodingUtil
  if not (E and E.DecompressString and Enum.CompressionMethod) then return nil end
  local ok, r = pcall(E.DecompressString, s, Enum.CompressionMethod.Zlib)
  return ok and r or nil
end

local function charge(c)
  if essaye[c] or not ADDONS[c] or InCombatLockdown() then return end
  essaye[c] = true
  local f = C_AddOns and C_AddOns.LoadAddOn
  if f then pcall(f, ADDONS[c]) end
end

-- Chargé pendant l'écran de chargement : le premier tracé ne fige pas l'image.
local arrivee = CreateFrame("Frame")
arrivee:RegisterEvent("PLAYER_ENTERING_WORLD")
arrivee:SetScript("OnEvent", function()
  if not B.db or not B.db.trainee then return end
  local _, _, _, c = UnitPosition("player")
  if B.Connu(c) then charge(c) end
end)

-- Quelques lignes d'un bloc : chaque hauteur est prévue par ses voisines, seul l'écart est rangé.
local function lignes(b, n)
  local h, s = b.h, b.s
  for y = b.y, math.min(L, b.y + n) - 1 do
    local o, gauche, coin = y * L, 0, 0
    for x = 0, L - 1 do
      local i = o + x
      local e = byte(s, i + 1) + 256 * byte(s, L * L + i + 1)
      e = e % 2 == 1 and -(e + 1) / 2 or e / 2
      local haut = y > 0 and h[i - L] or 0
      gauche = e + gauche + haut - coin
      coin, h[i] = haut, gauche
    end
  end
  b.y = b.y + n
  if b.y >= L then b.s, b.pret = nil, true end
end

local ouvrier = CreateFrame("Frame")
ouvrier:Hide()
ouvrier:SetScript("OnUpdate", function(f)
  local b = file[1]
  if not b then f:Hide() return end
  lignes(b, 22)
  if b.pret then table.remove(file, 1) end
end)

local function bloc(c, tx, ty)
  local cle = c * 10000 + tx * 100 + ty
  local b = blocs[cle]
  if b == nil then
    local R = BIGILUARelief and BIGILUARelief[c]
    if not R then charge(c) return nil end
    if nombre > 24 then wipe(blocs) wipe(file) nombre = 0 end
    local s = R[tx .. "_" .. ty]
    s = s and B.deplie(s)
    b = s and #s == 2 * L * L and { s = s, h = {}, y = 0 } or false
    blocs[cle], nombre = b, nombre + 1
    if b then file[#file + 1] = b ouvrier:Show() end
  end
  return b and b.pret and b.h or nil
end

-- Terrain seul ; nil tant que le bloc n'est pas lu.
function B.terrain(c, x, y)
  local u, v = 32 - y / BLOC, 32 - x / BLOC
  local tx, ty = floor(u), floor(v)
  local h = bloc(c, tx, ty)
  if not h then return nil end
  u, v = (u - tx) * PAS, (v - ty) * PAS
  local i, j = math.min(127, floor(u)), math.min(127, floor(v))
  u, v = u - i, v - j
  local o = j * L + i
  return ((h[o] * (1 - u) + h[o + 1] * u) * (1 - v) + (h[o + L] * (1 - u) + h[o + L + 1] * u) * v) / 4
end

-- Les deux sols possibles : le terrain, et l'ouvrage bâti nettement au-dessus s'il y en a un (pont, plancher, mais aussi cime ou rocher).
function B.sols(c, x, y)
  local t, N, ok, g = B.terrain(c, x, y), BigiToolsNav
  if N and N.ground then ok, g = pcall(N.ground, c, x, y) if not ok then g = nil end end
  if t and g and g - t < 3.5 then g = nil end
  return t, g
end
function B.sol(c, x, y)
  local t, g = B.sols(c, x, y)
  return t or g
end

-- Le relief est plus fin que les cartes de marche : il l'emporte quand les deux disent le même sol. En pente, les cartes s'en écartent
-- davantage (jusqu'à trois mètres mesurés) ; à plat, un écart d'un mètre et demi est déjà un plancher ou un ponton.
function B.solFin(c, x, y, h, t)
  t = t or B.terrain(c, x, y)
  if not t or not h then return h or t end
  local e = math.abs(t - h)
  if e < 1.2 then return t elseif e > 4 then return h end
  local a, b, d, f = B.terrain(c, x - 4, y), B.terrain(c, x + 4, y), B.terrain(c, x, y - 4), B.terrain(c, x, y + 4)
  if not (a and b and d and f) then return h end
  local px, py = (b - a) / 8, (f - d) / 8
  local pente = math.sqrt(px * px + py * py)
  if e >= 1.2 + 3 * pente then return h end
  -- Une terrasse au-dessus d'une pente reste plate : c'est un ouvrage. Le même sol, lui, penche comme le terrain.
  local N = BigiToolsNav
  if N and N.sol then
    local ma, mb, md, mf = N.sol(c, x - 4, y, h), N.sol(c, x + 4, y, h), N.sol(c, x, y - 4, h), N.sol(c, x, y + 4, h)
    if ma and mb and md and mf and math.sqrt(((mb - ma) / 8 - px) ^ 2 + ((mf - md) / 8 - py) ^ 2) > .6 * pente then return h end
  end
  return t
end

-- Hauteurs d'un tracé dont le chemin donne la sienne (pts[i][6]) : à chaque pas, le sol qui prolonge le précédent et reste près du chemin.
-- pause : appelée à chaque point, pour répartir le calcul sur plusieurs images.
-- z0 : hauteur du personnage. Aucun étage n'est deviné : ponts, tunnels et planchers viennent du chemin.
function B.poseChemin(c, pts, n, z0, pause)
  local N, avant, d0 = BigiToolsNav, z0 or pts[1][6], 0
  for i = 1, n do
    local p = pts[i]
    local vers, pente = p[6] or avant, (p[4] - d0) * .9
    local t, h, prix = B.terrain(c, p[1], p[2]), nil, 6
    local function essaie(s)
      if not s then return end
      local k = .5 * math.max(0, math.abs(s - avant) - pente) + math.abs(s - vers)
      if k < prix then h, prix = s, k end
    end
    -- Le terrain seul ne sert que hors des cartes de marche : sous une maison ou une terrasse, il passe sous le plancher.
    local s = N and N.sol and N.sol(c, p[1], p[2], vers)
    if s then essaie(s) essaie(N.sol(c, p[1], p[2], avant)) else essaie(t) end
    p[3] = h and h ~= t and B.solFin(c, p[1], p[2], h, t) or h or vers
    avant, d0 = p[3], p[4]
    if pause then pause() end
  end
end

-- Hauteurs d'un tracé : pts[i] = { x, y, hauteur, distance }. Entre terrain et ouvrage, la suite la plus régulière l'emporte :
-- un pont est suivi parce qu'on y monte à pied, une cime au-dessus du chemin ne l'est pas.
local A, G, coutT, coutG, deT, deG, choix = {}, {}, {}, {}, {}, {}, {}
local function pas(a, b, d)
  if not a or not b then return 6 end
  return math.max(0, math.abs(a - b) - d * .9)
end
function B.poseTrace(c, pts, n)
  local vu = false
  for i = 1, n do
    A[i], G[i] = B.sols(c, pts[i][1], pts[i][2])
    vu = vu or A[i] or G[i]
  end
  if not vu then return false end
  coutT[1], coutG[1] = A[1] and 0 or 1e6, G[1] and 2 or 1e6
  for i = 2, n do
    local d = pts[i][4] - pts[i - 1][4]
    local a, b = coutT[i - 1] + pas(A[i - 1], A[i], d), coutG[i - 1] + pas(G[i - 1], A[i], d)
    deT[i], coutT[i] = a <= b, math.min(a, b) + (A[i] and 0 or 50)
    a, b = coutT[i - 1] + pas(A[i - 1], G[i], d), coutG[i - 1] + pas(G[i - 1], G[i], d)
    deG[i], coutG[i] = a < b, math.min(a, b) + (G[i] and .05 or 1e6)
  end
  local terrain = coutT[n] <= coutG[n]
  for i = n, 1, -1 do
    choix[i] = terrain
    if terrain then terrain = deT[i] else terrain = deG[i] end
  end
  -- Sans hauteur : celle du point précédent. L'ouvrage est connu par marches de deux mètres : lissé sur cinq mètres.
  local z
  for i = 1, n do
    if choix[i] then z = A[i] or z else z = G[i] or z end
    A[i] = z or false
  end
  for i = n - 1, 1, -1 do A[i] = A[i] or A[i + 1] end
  for i = 1, n do
    local s, k = A[i], 1
    if not choix[i] then
      local d = pts[i][4]
      for sens = -1, 1, 2 do
        local j = i + sens
        while j >= 1 and j <= n and not choix[j] and math.abs(pts[j][4] - d) <= 5 do s, k, j = s + A[j], k + 1, j + sens end
      end
    end
    pts[i][3] = s / k
  end
  return true
end
