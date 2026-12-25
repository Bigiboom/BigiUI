C_Reputation = C_Reputation or {} C_Reputation.GetWatchedFactionData = function() return SUIVIE end
-- Les cas durs : tout est plein, tout est long. PLEIN() charge le faux jeu, VIDE() le vide.
local LONG = { "Grande formule de l'élixir de puissance supérieure des arcanes", "Heaume de plaques du seigneur de guerre des Profondeurs de Rochenoire", "Bâton", "Œuf d'écailleux", "Robe cérémonielle d'archimage du Kirin Tor brodée de fil d'argent" }
function PLEIN()
  for _, s in ipairs({ 0, 1, 2, 3, 4, 6, 7, 8, 9 }) do for i = 1, s >= 6 and 20 or 16 do SACS[s][i] = { iconFileID = s * 16 + i * 3, stackCount = i % 3 == 0 and 200 or i % 2 == 0 and 20 or 1, quality = (s + i) % 6, itemID = s * 100 + i, itemName = LONG[i % 5 + 1], isLocked = i == 5 } end end
  C_Container.GetContainerNumFreeSlots = function() return 0 end C_Container.CalculateTotalNumberOfFreeBagSlots = function() return 0 end
  for i = 1, 300 do RECETTES[i] = { nom = LONG[i % 5 + 1] .. " " .. i, cat = i % 3 + 1, dif = i % 4, n = i % 7 == 0 and 0 or i % 40, comp = i % 7 + 1 } end
  for i = 27, 480 do local m = {} for k, v in pairs(MEMBRES[i % 25 + 2]) do m[k] = v end m.memberId, m.guid, m.name, m.zone = i, "g" .. i, "Wwwwwwwwwwww" .. "-Conseil des Ombres", "Montagnes des Hurlorage de Rochenoire" MEMBRES[i] = m end
  for i = 7, 60 do GR[i] = { "Wwwwwwwwwwww", i % 5 + 1, { 210, 211, 212, 213 }, "Cherche des joueurs calmes et ponctuels pour finir toute la série de quêtes ce soir, pas de premier venu", i % 2, i % 3 == 0 and 1 or 0, i % 4, i % 7 } end
  for i = 8, 220 do MONT[i] = { LONG[i % 5 + 1] .. " " .. i, i % 3 == 0 } end
  for i = 12, 90 do VENTE[i] = LONG[i % 5 + 1] end
  for i = 6, 50 do COURRIER[i] = { de = "Wwwwwwwwwwww", objet = LONG[i % 5 + 1], argent = i * 1000, cr = i % 9 == 0 and 60000 or 0, reste = i % 30 + .3, lu = i % 2 == 0, repond = true, corps = string.rep("Voici une très longue lettre qui n'en finit pas. ", 30), pieces = {} } for k = 1, i % 13 do COURRIER[i].pieces[k] = { i + k, 20, k % 5 } end end
  for i = #QUETES + 1, 40 do QUETES[i] = i % 8 == 0 and { title = "Montagnes des Hurlorage de Rochenoire", isHeader = true, isCollapsed = false } or { title = LONG[i % 5 + 1], questID = i, level = 60 } end
end
function VIDE()
  for s = 0, 9 do if SACS[s] then SACS[s] = {} end end
  C_Container.GetContainerNumFreeSlots = function() return 16 end
  for _, t in ipairs({ RECETTES, GR, MONT, VENTE, COURRIER, QUETES, BN }) do for k in pairs(t) do t[k] = nil end end
end
C_NewItems = { IsNewItem = function(s, i) return s == 0 and i < 4 end, RemoveNewItem = function() end }
C_Item.IsUsableItem = C_Item.IsUsableItem or function(id) return id % 2 == 0, false end
C_Item.GetItemInfo = C_Item.GetItemInfo or function() end
