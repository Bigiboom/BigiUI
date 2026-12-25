-- Pêche, rappels, donjons, barres : ce que ces modules demandent au client. Au repos, rien ne s'affiche : le personnage est à l'auberge.
REPOS, MONTE, CAMOUFLE, MAIN_, APPAT_, OBJETS_SAC, AURAS_, CONNUS_ = true, false, false, nil, nil, {}, {}, {}
function IsResting() return REPOS end function IsMounted() return MONTE end function IsStealthed() return CAMOUFLE end function UnitInVehicle() return false end
strsplit = strsplit or function(s, t) local l = {} for x in (t .. s):gmatch("(.-)%" .. s) do l[#l + 1] = x end return unpack(l) end
do
  local nom = C_Spell.GetSpellName
  NOMS_PRATIQUES = { [7620] = "Pêche", [1459] = "Intelligence des arcanes", [23028] = "Illumination des arcanes", [6117] = "Armure du mage", [7302] = "Armure de glace", [168] = "Armure de givre" }
  C_Spell.GetSpellName = function(i) return not issecretvalue(i) and NOMS_PRATIQUES[i] or nom(i) end
  local info = C_Spell.GetSpellInfo
  C_Spell.GetSpellInfo = function(x) if type(x) == "string" and CONNUS_[x] then return { spellID = CONNUS_[x], name = x } end for _, n in pairs(NOMS_PRATIQUES) do if n == x then return end end return info and info(x) end
  local lien, idv = GetInventoryItemLink, GetInventoryItemID
  function GetInventoryItemID(u, i) if i == 16 and MAIN_ then return MAIN_ end return idv(u, i) end
  function GetInventoryItemLink(u, i) if i == 16 then return "|Hitem:" .. (MAIN_ or 517) .. "|h[" .. (MAIN_ == 6256 and "Canne à pêche" or "Bâton du givre éternel") .. "]|h" end return lien(u, i) end
  local inst = C_Item.GetItemInfoInstant
  C_Item.GetItemInfoInstant = function(i) if i == 6256 then return i, "Arme", "Canne", "INVTYPE_2HWEAPON", 1, 2, 20 elseif i == 517 then return i, "Arme", "Bâton", "INVTYPE_2HWEAPON", 1, 2, 10 end if inst then return inst(i) end end
  local arme = GetWeaponEnchantInfo
  function GetWeaponEnchantInfo() if APPAT_ then return true, APPAT_ * 1000, 0, 1, false, 0, 0, 0 end return arme() end
  local nb = C_Item.GetItemCount
  C_Item.GetItemCount = function(i, ...) if OBJETS_SAC[i] or ({ [6533] = 1, [6532] = 1, [7307] = 1, [6811] = 1, [6530] = 1, [6529] = 1 })[i] then return OBJETS_SAC[i] or 0 end return nb and nb(i, ...) or 0 end
end
C_UnitAuras.GetAuraDataBySpellName = function(_, n) return AURAS_[n] end
MENUS_ = {} Menu = Menu or {} Menu.ModifyMenu = function(n, f) MENUS_[n] = f end
C_Item.GetItemSpell = C_Item.GetItemSpell or function() end RECHARGE_ = {} C_Item.GetItemCooldown = function(i) return RECHARGE_[i] or 0, RECHARGE_[i] and 120 or 0, 1 end
TOUCHES_JEU = {}
function SetOverrideBinding(o, _, k, c) if COMBAT then error("touches en combat") end TOUCHES_JEU[k] = c end
do local d = ClearOverrideBindings function ClearOverrideBindings(o) d(o) for k in pairs(TOUCHES_JEU) do TOUCHES_JEU[k] = nil end end end
VERROUS_ = {} INSTANCE_RESET_SUCCESS = "%s a été réinitialisé."
function RequestRaidInfo() end function GetNumSavedInstances() return #VERROUS_ end function GetSavedInstanceInfo(i) return unpack(VERROUS_[i], 1, 12) end
function IsFishingLoot() return PRISE_ or false end
-- Encyclopédie : l'addon de données n'est lu que si un essai le demande (LIS_ADDON, posé par test_pratique.py).
C_AddOns = C_AddOns or {}
do local avant = C_AddOns.LoadAddOn C_AddOns.LoadAddOn = function(n) if n == "BIGILUA_Encyclopedie" then if not LIS_ADDON then return false, "MISSING" end LIS_ADDON(n) return true end if avant then return avant(n) end return false, "MISSING" end end
FAITES = {} C_QuestLog.IsQuestFlaggedCompleted = function(id) return FAITES[id] or false end
C_QuestLog.IsOnQuest = C_QuestLog.IsOnQuest or function() return false end
UnitFactionGroup = UnitFactionGroup or function() return "Horde", "Horde" end
bit = bit or {} bit.band = function(a, b) local r, p = 0, 1 while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + p end a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2 end return r end
