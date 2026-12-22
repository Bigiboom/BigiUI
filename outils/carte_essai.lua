
local function v2(x, y) return { x = x, y = y, GetXY = function() return x, y end } end
CreateVector2D = v2
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = v2(x, y) } end }
JOUEUR, REPERE, CADAVRE = { 2482, .717, .487 }, nil, nil
local function monde(m, x, y) local r = CARTES[m] and CARTES[m][5] if r then return r[1] + (r[2] - r[1]) * x, r[3] + (r[4] - r[3]) * y end end
local function dans(m, u, v) local r = CARTES[m] and CARTES[m][5] if m == 947 then return u, v end if r then return (u - r[1]) / (r[2] - r[1]), (v - r[3]) / (r[4] - r[3]) end end
C_Map = {
  GetMapInfo = function(m) local c = CARTES[m] return c and { mapID = m, name = c[1], parentMapID = c[2], mapType = c[3] } end,
  GetMapChildrenInfo = function() local l = {} for m, c in pairs(CARTES) do if m ~= 947 then l[#l + 1] = { mapID = m, name = c[1], parentMapID = c[2], mapType = c[3] } end end table.sort(l, function(a, b) return a.mapID < b.mapID end) return l end,
  GetMapRectOnMap = function(m) local r = CARTES[m] and CARTES[m][5] if r then return unpack(r) end end,
  GetMapArtID = function(m) return CARTES[m] and CARTES[m][4] end,
  GetMapArtLayers = function() return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } end,
  GetMapArtLayerTextures = function(m) return CARTES[m] and CARTES[m][7] or {} end,
  GetWorldPosFromMapPos = function(m, p) local r = CARTES[m][6] return r[1], v2(r[2] + (r[4] - r[2]) * p.y, r[3] + (r[5] - r[3]) * p.x) end,
  GetBestMapForUnit = function() return JOUEUR[1] end,
  GetPlayerMapPosition = function(m, u)
    if u ~= "player" and not u:find("^party") then return end
    local d = u == "player" and 0 or .03 * tonumber(u:match("%d"))
    if m == JOUEUR[1] then return v2(JOUEUR[2] - d, JOUEUR[3] + d) end
    local x, y = monde(JOUEUR[1], JOUEUR[2] - d, JOUEUR[3] + d) if not x then return end
    x, y = dans(m, x, y) if x and x > 0 and x < 1 and y > 0 and y < 1 then return v2(x, y) end
  end,
  GetMapInfoAtPosition = function(m, x, y)
    local u, w = monde(m, x, y) if m == 947 then u, w = x, y end
    local mieux, d = nil, 9
    for k, c in pairs(CARTES) do if c[3] == 3 and c[5] and not (k >= 1453 and k <= 1458) then local a, b = dans(k, u, w) if a > 0 and a < 1 and b > 0 and b < 1 then local q = (a - .5) ^ 2 + (b - .5) ^ 2 if q < d then mieux, d = k, q end end end end
    return mieux and C_Map.GetMapInfo(mieux)
  end,
  CanSetUserWaypointOnMap = function() return true end, GetUserWaypoint = function() return REPERE end, HasUserWaypoint = function() return REPERE ~= nil end,
  SetUserWaypoint = function(p) REPERE = p EV("USER_WAYPOINT_UPDATED") return true end, ClearUserWaypoint = function() REPERE = nil EV("USER_WAYPOINT_UPDATED") end,
}
C_MapExplorationInfo = { GetExploredMapTextures = function(m)
  local l = {} for i, p in ipairs(NS and NS.CartePieces[CARTES[m][4]] or {}) do if m == 2482 or i % 2 == 0 then l[#l + 1] = { textureWidth = p[1], textureHeight = p[2], offsetX = p[3], offsetY = p[4], fileDataIDs = p[5] } end end return l end }
C_TaxiMap = { GetTaxiNodesForMap = function(m) if m == 2482 then return { { nodeID = 1, position = v2(.64, .3), name = "Sommet d'Éternité, Mont Hyjal", atlasName = "TaxiNode_Alliance", faction = 2, isUndiscovered = false }, { nodeID = 2, position = v2(.24, .62), name = "Repos du deuil, Mont Hyjal", faction = 2, isUndiscovered = true } } end return {} end }
C_QuestLine = { RequestQuestLinesForMap = function() end, GetAvailableQuestLines = function(m) return m == 2482 and { { questID = 900, questName = "Les braises du sommet", x = .7, y = .3 } } or {} end }
C_AreaPoiInfo = { GetAreaPOIForMap = function() return {} end, GetAreaPOIInfo = function() end }
C_DeathInfo = C_DeathInfo or {} C_DeathInfo.GetCorpseMapPosition = function(m) if CADAVRE and m == 2482 then return v2(.5, .5) end end
SUIVI = nil
C_SuperTrack = { SetSuperTrackedQuestID = function(q) SUIVI = q end, GetSuperTrackedQuestID = function() return SUIVI end, SetSuperTrackedUserWaypoint = function(v) SUIVI = v and "repere" or nil end }
function GetPlayerFacing() return .9 end
function GetInstanceInfo() if DONJON then return "Cavernes des Lamentations", "party", 1, "Normal", 5, 0, false, DONJON end return "Kalimdor", "none", 0, "", 0, 0, false, 1 end
POSES = { [1] = { 2482, .64, .42 }, [2] = { 2482, .3, .6 }, [3] = { 1448, .5, .4 } }
C_QuestLog.GetQuestsOnMap = function(m) local l = {} for q, p in pairs(POSES) do if p[1] == m then l[#l + 1] = { questID = q, x = p[2], y = p[3] } end end return l end
Enum.UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5, Orphan = 6 }
