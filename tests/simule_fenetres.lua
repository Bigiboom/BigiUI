-- Suite du faux client : sacs, équipement, sorts, talents, journal, marchand, butin, maître.
local M = METHODES_CADRE
function M:GetFrameLevel() return self._niv or self.parent and METHODES_CADRE.GetFrameLevel(self.parent) + 1 or 0 end
function M:AddMaskTexture(m) self.masques = self.masques or {} table.insert(self.masques, m) 
  -- Dans le jeu, un masque créé dans un autre cadre que l'image est oublié, ou efface l'image.
  if m and m.parent ~= self.parent then MASQUES_EGARES = (MASQUES_EGARES or "") .. debug.traceback("", 2):gsub("\n%s*", " < "):sub(1, 260) .. "\n" end
end
function M:GetStringWidth() local a = MESURE(tostring(self.texte or ""), self.taille or 12, 0, 0, self.police) return a end
function M:GetStringHeight() local _, b = MESURE(tostring(self.texte or ""), self.taille or 12, self.unique and 0 or self.w or 0, self.interligne or 0, self.police) return b end
function M:GetText() if self.texte == "" and self.genre == "Texte" then return nil end return self.texte end -- le jeu rend nil pour un texte vide, « » pour un champ de saisie
function M:SetID(i) self.id = i end function M:GetID() return self.id or 0 end
function M:SetScrollChild(c) self.coupe = true c:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0) self.fils = c end
function M:SetVerticalScroll(v) self.fils:SetPoint("TOPLEFT", self, "TOPLEFT", 0, v) end
function M:GetScript(k) return self.scripts[k] end
function M:SetStartPoint(p, f, x, y) self.a = { f, x, y, p } end
function M:SetEndPoint(p, f, x, y) self.z = { f, x, y, p } end
function M:SetThickness(e) self.epais = e end
-- Le défaut vu en jeu : repeindre une image d'atlas l'efface, et le code de Blizzard tombe ensuite en erreur.
local peint = M.SetColorTexture
function M:SetColorTexture(...) if self.atlas then error("SetColorTexture efface l'atlas " .. self.atlas, 2) end peint(self, ...) end
function hooksecurefunc(a, b, c)
  local t, n, f = _G, a, b
  if type(a) == "table" then t, n, f = a, b, c end
  local o = t[n] or function() end
  rawset(t, n, function(...) o(...) f(...) end)
end
local creer = CreateFrame
function CreateFrame(g, n, p, m)
  local f = creer(g, n, p, m)
  if m == "ContainerFrameItemButtonTemplate" then f.icon, f.Cooldown = f:CreateTexture(), creer("Cooldown", nil, f) f.normale = f:CreateTexture() local ne = COMBAT f:SetScript("OnClick", function(s, b) if ne then APPELS[#APPELS + 1] = "refusé" return end APPELS[#APPELS + 1] = "sac " .. s.parent.id .. "/" .. s.id .. " " .. b end) end
  return f
end
do
  local b = creer("Frame", nil, CharacterFrame) b.Track = creer("Frame", nil, b) b.Track.Begin = b.Track:CreateTexture()
  b.Track.Thumb = creer("Button", nil, b.Track) b.Track.Thumb.Begin = b.Track.Thumb:CreateTexture() b.Track.Thumb.Begin.atlas = "minimal-scrollbar-thumb-top"
  CharacterOnglet.LeftActive.atlas = "uiframe-activetab-left"
end
for _, n in ipairs({ "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame2", "MerchantFrame", "LootFrame", "ClassTrainerFrame" }) do creer("Frame", n, UIParent).shown = false end
local function sacs(v) return function() if v == nil then ContainerFrameCombinedBags.shown = not ContainerFrameCombinedBags.shown else ContainerFrameCombinedBags.shown = v end end end
OpenAllBags, CloseAllBags, ToggleAllBags, ToggleBackpack, OpenBackpack, CloseBackpack, ToggleBag, OpenBag, CloseBag = sacs(true), sacs(false), sacs(), sacs(), sacs(true), sacs(false), sacs(), sacs(true), sacs(false)
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 4
rawset(Enum, "BagIndex", { Keyring = -1 })
C_ActionBar.ShouldShowKeyring = function() return true end
for i = 0, 7 do ITEM_QUALITY_COLORS[i] = ITEM_QUALITY_COLORS[i] or ({ [0] = { r = .62, g = .62, b = .62 }, [4] = { r = .64, g = .21, b = .93 } })[i] or { r = 1, g = .5, b = 0 } end
ITEM_QUALITY_COLORS[2] = { r = .12, g = 1, b = 0 }
SACS = {} for s = 0, 4 do SACS[s] = {} for i = 1, 16 do if (s * 16 + i) % 5 ~= 0 and s < 4 then SACS[s][i] = { iconFileID = s * 16 + i * 3, stackCount = i % 4 == 0 and i or 1, quality = ({ 1, 1, 2, 0, 3, 1, 4 })[(s + i) % 7 + 1], itemID = s * 100 + i, itemName = i == 3 and "Potion de soins" or "Objet " .. i, isLocked = false } end end end
C_Container = { GetContainerNumFreeSlots = function() return 5 end, GetContainerNumSlots = function(s) return s == -1 and 4 or 16 end, GetContainerItemInfo = function(s, i) return SACS[s] and SACS[s][i] end,
  GetContainerItemCooldown = function() return 0, 0, 1 end, SortBags = function() APPELS[#APPELS + 1] = "ranger" end }
function CooldownFrame_Set() end function GetMoney() return 1283456 end function ResetCursor() end function HandleModifiedItemClick() return false end
C_CurrencyInfo.GetCurrencyListSize = function() return 2 end
C_CurrencyInfo.GetCurrencyListInfo = function(i) return i == 1 and { isHeader = true, name = "Joueur contre joueur" } or { name = "Marque d'honneur", description = "", iconFileID = 22, quantity = 47, maxQuantity = 100 } end
-- Personnage
local EMPL = { "HeadSlot", "NeckSlot", "ShoulderSlot", "BackSlot", "ChestSlot", "ShirtSlot", "TabardSlot", "WristSlot", "HandsSlot", "WaistSlot", "LegsSlot", "FeetSlot", "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot", "MainHandSlot", "SecondaryHandSlot", "RangedSlot" }
C_PaperDollInfo = { GetInventorySlotInfo = function(n) for i, x in ipairs(EMPL) do if x == n then return i, i end end error("emplacement inconnu") end }
function GetInventoryItemTexture(_, i) if i ~= 7 and i ~= 14 then return i * 5 end end function GetInventoryItemQuality(_, i) return i % 3 + 1 end function GetInventoryItemCount() return 1 end
function GetInventoryItemDurability(i) if i == 5 then return 12, 100 elseif i < 13 then return 80, 100 end end function GetInventoryItemLink() end function PickupInventoryItem(i) APPELS[#APPELS + 1] = "prend " .. i end
local function st(n, v) return { updateFunc = function(f) f.Label:SetText(n .. ":") f.Value:SetText(v) f.numericValue = tonumber(v) or 1 f.tooltip = n end } end
PAPERDOLL_STATINFO = { HEALTH = st("Santé", "4 820"), POWER = st("Mana", "6 310"), STRENGTH = st("Force", "38"), AGILITY = st("Agilité", "44"), STAMINA = st("Endurance", "212"), INTELLECT = st("Intelligence", "318"), SPIRIT = st("Esprit", "187"), RANGED_DAMAGE = { updateFunc = function() return 0 end }, DAMAGE = st("Dégâts", "61 - 114"), HITCHANCE = st("Toucher", "3%"), CRITCHANCE = st("Critique", "9.4%"), SPELLPOWER = st("Puissance des sorts", "286"), HASTE = st("Hâte", "0"), ARMOR = st("Armure", "1 204"), DODGE = st("Esquive", "5.1%"), PLANTE = { updateFunc = function() error("refus du jeu") end } }
PAPERDOLL_STATCATEGORIES = { { categoryName = "Général", unit = "player", stats = { { stat = "HEALTH" }, { stat = "POWER" } } }, { categoryName = "Caractéristiques", unit = "player", stats = { { stat = "STRENGTH" }, { stat = "AGILITY" }, { stat = "STAMINA" }, { stat = "INTELLECT" }, { stat = "SPIRIT" }, { stat = "RANGED_DAMAGE", hideAt = 0 } } },
  { categoryName = "Sorts", unit = "player", stats = { { stat = "HITCHANCE" }, { stat = "CRITCHANCE" }, { stat = "SPELLPOWER" }, { stat = "HASTE", hideAt = 0 }, { stat = "PLANTE" } } }, { categoryName = "Défense", unit = "player", stats = { { stat = "ARMOR" }, { stat = "DODGE" } } }, { categoryName = "Familier", unit = "pet", stats = { { stat = "ARMOR" } } } }
local COMP = { { name = "Métiers", isHeader = true }, { name = "Couture", rank = 214, maxRank = 225 }, { name = "Enchantement", rank = 198, maxRank = 225, modifier = 10 }, { name = "Secondaires", isHeader = true }, { name = "Cuisine", rank = 120, maxRank = 150 }, { name = "Pêche", rank = 88, maxRank = 150 }, { name = "Armes", isHeader = true }, { name = "Bâtons", rank = 271, maxRank = 285 }, { name = "Dagues", rank = 140, maxRank = 285 }, { name = "Langues", isHeader = true }, { name = "Commun", rank = 300, maxRank = 300 } }
C_SkillInfo = { GetNumSkillLines = function() return #COMP end, GetSkillLineInfo = function(i) return COMP[i] end, ExpandSkillHeader = function() end, CollapseSkillHeader = function() end }
for i, n in ipairs({ "Détesté", "Hostile", "Inamical", "Neutre", "Amical", "Honoré", "Révéré", "Exalté" }) do _G["FACTION_STANDING_LABEL" .. i] = n end
local REP = { { name = "Alliance", isHeader = true }, { name = "Hurlevent", r = 6, v = 7400 }, { name = "Forgefer", r = 5, v = 2100 }, { name = "Darnassus", r = 7, v = 16000 }, { name = "Neutre", isHeader = true }, { name = "Gentepression", r = 4, v = 900 }, { name = "Voile sanglante", r = 2, v = 1200 }, { name = "Croisade d'argent", r = 8, v = 300 } }
C_Reputation = { GetNumFactions = function() return #REP end, GetFactionDataByIndex = function(i) local r = REP[i] return { name = r.name, description = "", isHeader = r.isHeader or false, isHeaderWithRep = false, reaction = r.r, currentReactionThreshold = 0, nextReactionThreshold = 21000, currentStanding = r.v, factionID = i } end, ExpandFactionHeader = function() end, CollapseFactionHeader = function() end, SetWatchedFactionByID = function() end }
C_MajorFactions = { GetMajorFactionProgressionInfo = function() return { renownLevel = 4, maxLevel = 14, renownReputationEarned = 1800, renownLevelThreshold = 2500 } end } function GetPVPLifetimeStats() return 312 end
-- Grimoire
rawset(Enum, "SpellBookSpellBank", { Player = 0, Pet = 1 }) rawset(Enum, "SpellBookItemType", { Spell = 1, FutureSpell = 2 })
local LIGNES = { { "Général", 6 }, { "Arcanes", 14 }, { "Feu", 17 }, { "Givre", 15 } }
local NOMS = { "Boule de feu", "Trait de feu", "Éclair de givre", "Nova de givre", "Blizzard", "Transfert", "Métamorphose", "Contresort", "Barrière de glace", "Intelligence des Arcanes", "Bouclier de mana", "Explosion des Arcanes", "Choc de flammes", "Brûlure", "Évocation", "Bloc de glace", "Armure du mage" }
C_SpellBook = { GetNumSpellBookSkillLines = function() return 4 end, HasPetSpells = function() end, GetSpellBookItemLevelLearned = function() return 60 end,
  GetSpellBookSkillLineInfo = function(i) local o = 0 for k = 1, i - 1 do o = o + LIGNES[k][2] end return { name = LIGNES[i][1], iconID = i * 7, itemIndexOffset = o, numSpellBookItems = LIGNES[i][2], shouldHide = false } end,
  GetSpellBookItemInfo = function(i) return { name = NOMS[i % #NOMS + 1], subName = "Rang " .. i % 8 + 1, iconID = i * 2, isPassive = i % 9 == 0, spellID = 1000 + i, itemType = i % 11 == 0 and 2 or 1 } end, PickupSpellBookItem = function(i) APPELS[#APPELS + 1] = "sort " .. i end }
C_Spell.GetSpellTexture = function(i) return i end
-- Talents : 3 arbres, 7 rangées, 4 colonnes.
RANGS, ATTENTE = { [1] = 5, [2] = 3, [3] = 2 }, false
local function OUVRE(n) return (n[1] == 0 and 10 + (RANGS.plus or 0) or 0) >= n[3] * 5 end
local NOEUDS = {} for a = 0, 2 do for y = 0, 6 do for x = 0, 3 do if (a * 5 + y * 3 + x * 2) % 5 ~= 1 then NOEUDS[#NOEUDS + 1] = { a, x, y } end end end end
rawset(_G, "GetNumSpecGroups", function() return 2 end)
C_SpecializationInfo = { GetCombatConfigIDForSpecGroup = function(g) return 100 + g end, GetActiveSpecGroup = function() return 1 end, SetActiveSpecGroup = function(g) APPELS[#APPELS + 1] = "groupe " .. g end }
C_Traits = { GetConfigInfo = function() return { treeIDs = { 9 } } end, GetTreeNodes = function() local l = {} for i in ipairs(NOEUDS) do l[i] = i end return l end,
  GetNodeInfo = function(_, i) local n, r = NOEUDS[i], RANGS[i] or 0 local max = i % 3 == 0 and 2 or i % 4 == 0 and 1 or 5 r = math.min(r, max) return { ID = i, posX = n[1] * 4000 + n[2] * 900, posY = n[3] * 700, isVisible = true, entryIDs = { i }, currentRank = r, ranksPurchased = r, maxRanks = max, canPurchaseRank = r < max and OUVRE(n), canRefundRank = r > 0, meetsEdgeRequirements = true, isAvailable = OUVRE(n), groupIDs = { 50 + n[1] }, visibleEdges = NOEUDS[i + 3] and i % 4 == 0 and NOEUDS[i + 3][1] == n[1] and (NOEUDS[i + 3][3] ~= n[3] or math.abs(NOEUDS[i + 3][2] - n[2]) <= 1) and { { targetNode = i + 3, isActive = r > 0 } } or {}, activeEntry = r > 0 and { entryID = i } or nil } end,
  GetEntryInfo = function(_, e) return { definitionID = e } end, GetDefinitionInfo = function(d) return { spellID = d * 3 } end, GetGroupDisplayInfoByTreeID = function() return { { groupID = 52, orderIndex = 3, displayName = "Givre", icon = 9 }, { groupID = 50, orderIndex = 1, displayName = "Arcanes", icon = 3 }, { groupID = 51, orderIndex = 2, displayName = "Feu", icon = 6 } } end,
  GetGroupCurrencyInfo = function(_, l) local r = {} for i, g in ipairs(l) do r[i] = { traitNodeGroupID = g, currencyInfos = { { spent = g == 50 and 10 + (RANGS.plus or 0) or 0 } } } end return r end, GetTreeCurrencyInfo = function() return { { quantity = 6 - (RANGS.plus or 0) } } end,
  GetStagedChanges = function() local l = {} for i in pairs(NEUFS or {}) do l[#l + 1] = i end return l, {}, {} end, ConfigHasStagedChanges = function() return ATTENTE end, PurchaseRank = function(_, i) NEUFS = NEUFS or {} NEUFS[i] = true RANGS[i] = (RANGS[i] or 0) + 1 RANGS.plus = (RANGS.plus or 0) + 1 ATTENTE = true return true end, RefundRank = function(_, i) RANGS[i] = RANGS[i] - 1 return true end, SetSelection = function() return true end, CommitConfig = function() ATTENTE = false APPELS[#APPELS + 1] = "valide" return true end, RollbackConfig = function() ATTENTE = false return true end }
-- Journal
QUETES = { { title = "Les Tarides", isHeader = true, isCollapsed = false }, { title = "Plumes pour Grull", questID = 1, level = 12 }, { title = "Le chemin de la terre", questID = 2, level = 14, fini = true }, { title = "La chasse au kodo", questID = 3, level = 16, suggestedGroup = 3 }, { title = "Orneval", isHeader = true, isCollapsed = false }, { title = "Le bosquet corrompu", questID = 4, level = 21 }, { title = "Un message pour Maestra", questID = 5, level = 18 }, { title = "Mulgore", isHeader = true, isCollapsed = true } }
SUIVIES = { [1] = 1 }
for k, f in pairs({ GetNumQuestLogEntries = function() return #QUETES, 5 end, GetInfo = function(i) local q = {} for a, b in pairs(QUETES[i]) do q[a] = b end return q end, IsComplete = function(q) return q == 2 end, GetQuestWatchType = function(q) return SUIVIES[q] end, SetSelectedQuest = function(q) CHOISIE = q end, IsPushableQuest = function() return true end, CanAbandonQuest = function() return true end,
  GetQuestObjectives = function() return { { text = "Plume de trotteuse : 4/7", numFulfilled = 4, numRequired = 7 }, { text = "Patte de sanglier : 7/7", numFulfilled = 7, numRequired = 7, finished = true } } end, AddQuestWatch = function(q) SUIVIES[q] = 1 end, RemoveQuestWatch = function(q) SUIVIES[q] = nil end, SetAbandonQuest = function() end, GetAbandonQuestItems = function() return OBJETS_QUETE end, AbandonQuest = function() APPELS[#APPELS + 1] = "abandon " .. CHOISIE end, }) do C_QuestLog[k] = f end
-- Liste suivie : trois quêtes et un haut fait. AVANCEES[id] ajoute aux comptes.
SUIVI_ORDRE, AVANCEES, VISEE, FINIES = { 1, 4, 2 }, {}, 1, { [2] = true }
do
  local O = { [1] = { { "Plume de trotteuse", 4, 7 }, { "Patte de sanglier", 7, 7 } }, [2] = {}, [4] = { { "Satyres du bosquet vaincus", 11, 20 }, { "Trouver l'origine de la corruption", 0, 1 } } }
  local autre = C_QuestLog.GetQuestObjectives
  local function rang(id) for i, q in ipairs(QUETES) do if q.questID == id then return i end end end
  C_QuestLog.GetQuestObjectives = function(id)
    if not O[id] or #O[id] == 0 then return autre(id) end
    local l = {}
    for i, o in ipairs(O[id]) do local n = math.min(o[3], o[2] + (i == 1 and AVANCEES[id] or 0)) l[i] = { text = o[3] > 1 and o[1] .. "\194\160: " .. n .. "/" .. o[3] or o[1], numFulfilled = n, numRequired = o[3], finished = n >= o[3], type = "monster" } end
    return l
  end
  C_QuestLog.IsComplete = function(q) return FINIES[q] or false end
  C_QuestLog.GetNumQuestWatches = function() return #SUIVI_ORDRE end
  C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) return SUIVI_ORDRE[i] end
  C_QuestLog.GetLogIndexForQuestID = rang
  C_QuestLog.GetDistanceSqToQuest = function(id) return (id * 137) ^ 2, true end
  C_QuestLog.GetTitleForQuestID = function(id) return QUETES[rang(id) or 2].title end
  C_QuestLog.IsFailed = function() return false end C_QuestLog.GetRequiredMoney = function() return 0 end
  C_SuperTrack = C_SuperTrack or {} C_SuperTrack.GetSuperTrackedQuestID = function() return VISEE end C_SuperTrack.SetSuperTrackedQuestID = function(id) VISEE, SUIVI = id, id end
  function GetQuestLogCompletionText() return "Rapporter le totem à Tharlidun, au camp de Mojache." end
  function GetQuestLogSpecialItemInfo(i) if QUETES[i].questID == 4 then return "|cffffffff|Hitem:5462:0|h[Bourse]|h|r", 12, 3, false end end
  function GetQuestLogSpecialItemCooldown() return 0, 0, 1 end
  local function texte(s) return { GetText = function() return s end } end
  ObjectiveTrackerFrame.modules = { { headerText = "Quêtes", hasContents = true, MatchesTag = function() return true end, usedBlocks = {} },
    { headerText = "Hauts faits", hasContents = true, MatchesTag = function() return false end, OnBlockHeaderClick = function() APPELS[#APPELS + 1] = "haut fait" end,
      usedBlocks = { m = { [9] = { HeaderText = texte("Explorer Orneval"), GetTop = function() return 5 end, usedLines = { { Text = texte("12/16 Lieux découverts") } } } } } } }
end
function GetQuestLogQuestText() return "Les plumes de trotteuse servent aux coiffes de nos guerriers. Les plus belles viennent des plaines, au sud du camp. Prends aussi des pattes de sanglier : le repas de ce soir en dépend, et les jeunes ont faim après une journée de chasse.", "Rapporter 7 plumes de trotteuse et 7 pattes de sanglier à Grull Corne-de-faucon au camp de Narache." end
function GetNumQuestLogChoices() return 2 end function GetNumQuestLogRewards() return 1 end function GetQuestLogChoiceInfo(i) return "Bottes", i * 4, 1, 2 end function GetQuestLogRewardInfo() return "Potion", 31, 5, 1 end function GetQuestLogRewardXP() return 1250 end function GetQuestLogRewardMoney() return 45000 end function QuestLogPushQuest() end
-- Marchand
VENTE = { "Eau de source glacée", "Pain de seigle", "Fil de soie", "Teinture noire", "Potion de mana mineure", "Rune de téléportation", "Rune de portail", "Poudre des arcanes", "Bâton de l'apprenti", "Robe du disciple", "Sac de voyage" }
function GetMerchantNumItems() return #VENTE end
C_MerchantFrame = { GetItemInfo = function(i) return { name = VENTE[i], texture = i * 6, price = i == 9 and 0 or i * 1250, stackCount = i < 3 and 5 or 1, numAvailable = i == 11 and 1 or i == 10 and 0 or -1, isPurchasable = true, isUsable = i ~= 9, hasExtendedCost = i == 9 } end, IsSellAllJunkEnabled = function() return true end, GetNumJunkItems = function() return 7 end, SellAllJunkItems = function() APPELS[#APPELS + 1] = "vend gris" end }
function GetMerchantItemLink(i) return "lien" .. i end C_Item.GetItemQualityByID = function(l) return (tonumber(tostring(l):match("%d+")) or 1) % 3 + 1 end function GetMerchantItemCostInfo() return 1 end function GetMerchantItemCostItem() return "jeton", 20 end function GetMerchantItemMaxStack() return 20 end
function BuyMerchantItem(i, n) APPELS[#APPELS + 1] = "achat " .. i .. "x" .. (n or 1) end function CanMerchantRepair() return true end function GetRepairAllCost() return 8420, true end function RepairAllItems() APPELS[#APPELS + 1] = "répare" end function CloseMerchant() APPELS[#APPELS + 1] = "ferme marchand" end
function GetNumBuybackItems() return 2 end function GetBuybackItemInfo(i) return "Objet vendu " .. i, i * 9, 300, 1 end function GetBuybackItemLink(i) return "lien" .. i end function BuybackItem(i) APPELS[#APPELS + 1] = "rachat " .. i end
-- Butin
BUTIN = { { 12, "24 pièces d'argent", 1, 1 }, { 30, "Gants en cuir souple", 1, 2 }, { 45, "Croc de loup", 3, 0 }, { 51, "Fourrure intacte", 1, 1, true } }
function GetNumLootItems() return #BUTIN end function GetLootSlotType(i) return BUTIN[i] and 1 or 0 end function GetLootSlotInfo(i) local b = BUTIN[i] return b[1], b[2], b[3], nil, b[4], false, b[5] end function GetLootSlotLink() end
function LootSlot(i) APPELS[#APPELS + 1] = "ramasse " .. i BUTIN[i] = false EV("LOOT_SLOT_CLEARED", i) end function CloseLoot() APPELS[#APPELS + 1] = "ferme butin" end
-- Maître
APPRIS = {} local SERV = { { "Boule de feu", 24, 3200 }, { "Nova de givre", 26, 4100 }, { "Contresort", 24, 3000 }, { "Blizzard", 60, 9000 }, { "Bouclier de mana", 58, 7600 } }
function GetNumTrainerServices() return #SERV end function GetTrainerServiceInfo(i) return SERV[i][1], APPRIS[i] and "used" or SERV[i][2] <= 57 and "available" or "unavailable", i * 8, SERV[i][2] end function GetTrainerServiceCost(i) return SERV[i][3], false end
function BuyTrainerService(i) APPRIS[i] = true EV("TRAINER_UPDATE") end function CloseTrainer() APPELS[#APPELS + 1] = "ferme maître" end
function ExpandQuestHeader() end function CollapseQuestHeader() end
for k in ("nameplateShowEnemies nameplateShowAll nameplateMaxDistance"):gmatch("%S+") do CVARS[k] = "0" end C_CVar.GetCVar = function(k) return CVARS[k] end
-- Objets : classe (0 consommable, 2 arme, 4 armure, 7 matériau, 12 quête, 15 divers), niveau d'objet.
local CLASSES = { { 0, "Consommable" }, { 2, "Arme" }, { 4, "Armure" }, { 7, "Artisanat" }, { 12, "Quête" }, { 15, "Divers" } }
local function numero(x) return tonumber(x) or tonumber(tostring(x):match("%d+")) or 1 end
C_Item.GetItemInfoInstant = function(x) local i = numero(x) local c = CLASSES[i % 6 + 1] return i, c[2], c[2], c[1] == 4 and "INVTYPE_CHEST" or c[1] == 2 and "INVTYPE_WEAPON" or "", i % 90, c[1], i % 4 end
C_Item.GetDetailedItemLevelInfo = function(x) local n = 48 + numero(x) % 15 return n, false, n end
GetDetailedItemLevelInfo = C_Item.GetDetailedItemLevelInfo
GetItemInfoInstant = C_Item.GetItemInfoInstant
C_Container.GetContainerItemQuestInfo = function() return { isQuestItem = false } end
C_Container.GetContainerItemLink = function(s, i) return SACS[s] and SACS[s][i] and "lien" .. SACS[s][i].itemID end
function GetInventoryItemID(_, i) if GetInventoryItemTexture("player", i) then return i + 500 end end
function GetAverageItemLevel() return 56.4, 54.2 end
for _, n in ipairs({ "ZoneTextFrame", "SubZoneTextFrame", "LevelUpDisplay" }) do if not _G[n] then creer("Frame", n, UIParent).shown = false end end
ZONE, SOUSZONE = "Bois de la Pénombre", "Sombre-comté"
function GetZoneText() return ZONE end function GetRealZoneText() return ZONE end function GetSubZoneText() return SOUSZONE end function GetMinimapZoneText() return SOUSZONE ~= "" and SOUSZONE or ZONE end
function GetZonePVPInfo() return "contested" end

C_QuestLog.GetSelectedQuest = function() return CHOISIE end
