-- Suite du faux client : courrier, banque, métiers, social, groupes, collections, menu.
local M = METHODES_CADRE
local function note(t) APPELS[#APPELS + 1] = t end
local function cadre(n) local f = CreateFrame("Frame", n, UIParent) f.shown = false return f end
for _, n in ipairs({ "MailFrame", "BankFrame", "ProfessionsFrame", "GameMenuFrame", "AddonList", "LFGWhoListFrame" }) do if not _G[n] then cadre(n) end end
SendMailNameEditBox = CreateFrame("EditBox", nil, MailFrame)
function M:SetDisplayInfo(n) assert(type(n) == "number", "apparence") self.unite3d = "bete" .. n end
function M:SetFontObject() end function M:Insert(t) self:SetText((self.texte or "") .. t) end
local texte = M.SetText
function M:SetText(t) texte(self, t)
  if self.genre == "EditBox" then
    local s = rawget(self, "saisie") or self:CreateFontString() rawset(self, "saisie", s) s.police, s.taille, s.align = self.police, self.taille or 16, "LEFT" s.points = {}
    if (self.h or 0) > 60 then s:SetPoint("TOPLEFT", self, "TOPLEFT", 2, -6) else s:SetPoint("LEFT", self, "LEFT", 2, 0) end texte(s, t)
  end
  if self.genre == "EditBox" and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
function M:UnregisterEvent() end
function HideUIPanel(f) assert(not COMBAT, "HideUIPanel interdit en combat") f:Hide() end function ShowUIPanel(f) assert(not COMBAT, "ShowUIPanel interdit en combat") f:Show() end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end function Ambiguate(n) return (n:gsub("%-.*", "")) end
LOCALIZED_CLASS_NAMES_MALE = { MAGE = "Mage", PRIEST = "Prêtre", WARRIOR = "Guerrier", HUNTER = "Chasseur", SHAMAN = "Chaman", DRUID = "Druide", ROGUE = "Voleur" } LOCALIZED_CLASS_NAMES_FEMALE = {}
C_Timer.NewTicker = (function(a) return function(d, f) local t = {} a(d, function() if not t.fini then f() end end) function t:Cancel() self.fini = true end return t end end)(C_Timer.NewTicker)
-- Courrier
ATTACHMENTS_MAX_RECEIVE, ATTACHMENTS_MAX_SEND = 16, 12
COURRIER = {
  { de = "Lunécume", objet = "Pour ton voyage", argent = 25000, cr = 0, reste = 28.4, lu = false, repond = true, corps = "Salut Elyan,\n\nJ'ai vidé mes coffres avant de partir. Prends ce qui te sert, donne le reste à la guilde.\n\nOn se retrouve à la Croisée dimanche soir. Apporte de l'eau, il va faire chaud.\n\nLunécume", pieces = { { 21, 5, 2 }, { 34, 1, 3 }, { 12, 20, 1 }, { 40, 1, 4 } } },
  { de = "Hôtel des ventes", objet = "Vente réussie : Étoffe de soie", argent = 184500, cr = 0, reste = 29.8, lu = false, corps = "", pieces = {} },
  { de = "Kharzog", objet = "Les pierres promises", argent = 0, cr = 60000, reste = 2.6, lu = false, repond = true, corps = "Comme convenu.", pieces = { { 17, 10, 2 } } },
  { de = "Rokhan", objet = "Raid de jeudi", argent = 0, cr = 0, reste = 12, lu = true, repond = true, corps = "20 h 45 devant l'entrée. Sois à l'heure.", pieces = {} },
  { de = "Hôtel des ventes", objet = "Enchère expirée : Bâton de l'apprenti", argent = 0, cr = 0, reste = .4, lu = true, corps = "", pieces = { { 9, 1, 2 } } },
}
JOINTES = {}
function CheckInbox() end function CloseMail() note("ferme courrier") EV("MAIL_CLOSED") end function SetSendMailShowing(v) ENVOIOUVERT = v end
function GetInboxNumItems() return #COURRIER, #COURRIER end
local function restants(c) local n = 0 for k = 1, 16 do if c.pieces[k] then n = n + 1 end end return n end
function GetInboxHeaderInfo(i) local c = COURRIER[i] local n = restants(c) return c.pieces[1] and c.pieces[1][1] or i * 7, nil, c.de, c.objet, c.argent, c.cr, c.reste, n > 0 and n or nil, c.lu, false, true, c.repond, false end
function GetInboxText(i) COURRIER[i].lu = true return COURRIER[i].corps end function HasInboxItem(i, k) return COURRIER[i] and COURRIER[i].pieces[k] and true or false end
function GetInboxItem(i, k) local p = COURRIER[i].pieces[k] return "Objet " .. p[1], p[1], p[1], p[2], p[3] end
function TakeInboxItem(i, k) note("prend " .. i .. "/" .. k) COURRIER[i].pieces[k] = nil COURRIER[i].cr = 0 EV("MAIL_INBOX_UPDATE") end function TakeInboxMoney(i) note("or " .. i) COURRIER[i].argent = 0 EV("MAIL_INBOX_UPDATE") end
function AutoLootMailItem(i) note("ramasse lettre " .. i) COURRIER[i].pieces, COURRIER[i].argent = {}, 0 EV("MAIL_INBOX_UPDATE") end
function InboxItemCanDelete(i) return COURRIER[i].corps == "" or not COURRIER[i].repond end function DeleteInboxItem(i) note("supprime " .. i) table.remove(COURRIER, i) EV("MAIL_INBOX_UPDATE") end function ReturnInboxItem(i) note("renvoie " .. i) table.remove(COURRIER, i) EV("MAIL_INBOX_UPDATE") end
function HasSendMailItem(k) return JOINTES[k] ~= nil end function GetSendMailItem(k) local j = JOINTES[k] return "Objet " .. j[1], j[1], j[1], j[2], j[3] end function GetSendMailPrice() return 30 end
function ClickSendMailItemButton(k, enleve) if enleve then JOINTES[k] = nil end EV("MAIL_SEND_INFO_UPDATE") end function SetSendMailCOD(n) CR = n end function SetSendMailMoney(n) OR = n end
function SendMail(a, s, c) note("envoie " .. a .. "|" .. s .. "|" .. OR .. "|" .. CR) JOINTES = {} EV("MAIL_SEND_SUCCESS") end
C_Mail = { IsCommandPending = function() return false end, SetOpeningAll = function() end } C_Container.CalculateTotalNumberOfFreeBagSlots = function() return 12 end
-- Banque
rawset(Enum, "BankType", { Character = 0, Guild = 1, Account = 2 })
for s = 6, 9 do SACS[s] = {} for i = 1, 20 do if (s * 7 + i) % 9 > 1 then SACS[s][i] = { iconFileID = s * 5 + i * 7, stackCount = i % 3 == 0 and i or 1, quality = ({ 1, 2, 1, 3, 1, 2, 4 })[(s + i) % 7 + 1], itemID = s * 100 + i, itemName = "Réserve " .. i, isLocked = false } end end end
local cases = C_Container.GetContainerNumSlots C_Container.GetContainerNumSlots = function(s) return s >= 6 and 20 or cases(s) end
C_Container.UseContainerItem = function(s, i) note("sort " .. s .. "/" .. i) SACS[s][i] = nil EV("BAG_UPDATE_DELAYED") end C_Container.PickupContainerItem = function(s, i) note("saisit " .. s .. "/" .. i) end C_Container.SortBankBags = function() note("range banque") end C_Container.SortAccountBankBags = C_Container.SortBankBags
C_Bank = { CanViewBank = function() return true end, FetchPurchasedBankTabIDs = function(t) return t == 0 and { 6, 7, 8, 9 } or {} end, FetchNextPurchasableBankTabData = function() return { tabCost = 100000, canAfford = true } end, DoesBankTypeSupportAutoDeposit = function(t) return t == 0 end, DoesBankTypeSupportMoneyTransfer = function(t) return t == 2 end, FetchDepositedMoney = function() return 4500000 end, CloseBankFrame = function() note("ferme banque") EV("BANKFRAME_CLOSED") end, AutoDepositItemsIntoBank = function() note("dépose") end }
-- Métiers
SORT_VISE = false function SpellIsTargeting() return SORT_VISE end
rawset(Enum, "CraftingReagentType", { Modifying = 0, Basic = 1, Finishing = 2, Automatic = 3 }) rawset(Enum, "TradeskillRecipeType", { Item = 1, Salvage = 2, Enchant = 3, Gathering = 4 })
local PROF = { { "Couture", 11, 214, 225, 197 }, { "Enchantement", 23, 198, 225, 333 }, { "Premiers soins", 41, 150, 225, 129 }, { "Pêche", 37, 88, 150, 356 }, { "Cuisine", 29, 120, 150, 185 } }
function GetProfessions() return 1, 2, 3, 4, 5 end function GetProfessionInfo(i) local p = PROF[i] return p[1], p[2], p[3], p[4], p[5] == 333 and 2 or 1, 100, p[5], 0 end
METIER = nil
CATS, RECETTES = { "Étoffes", "Robes", "Sacs" }, {}
for i, n in ipairs({ "Rouleau de soie", "Rouleau de tisse-mage", "Rouleau de laine", "Robe d'érudit", "Robe du crépuscule", "Capuche étoilée", "Gants de lin blanc", "Bottes de soie", "Mante de cendre", "Sac en soie", "Sac en tisse-mage", "Petite sacoche" }) do RECETTES[i] = { nom = n, cat = i < 4 and 1 or i < 10 and 2 or 3, dif = (i * 3) % 4, n = ({ 12, 0, 4, 1, 2, 0, 7, 0, 0, 3, 0, 9 })[i], comp = i % 4 + 2 } end
C_TradeSkillUI = { IsDataSourceChanging = function() return false end, GetChildProfessionInfo = function() local p = METIER and PROF[METIER] return p and { professionID = p[5], professionName = p[1], skillLevel = p[3], maxSkillLevel = p[4], skillModifier = 5 } or { professionID = 0 } end, GetBaseProfessionInfo = function() return { professionID = 0 } end,
  GetFilteredRecipeIDs = function() local l = {} for i, r in ipairs(RECETTES) do if not r.pas then l[#l + 1] = i end end return l end, GetAllRecipeIDs = function() local l = {} for i in pairs(RECETTES) do l[#l + 1] = i end return l end, IsRecipeInSkillLine = function() return true end, GetCategoryInfo = function(c) return { name = CATS[c], uiOrder = c } end, GetCraftableCount = function(i) return RECETTES[i].n end,
  GetRecipeInfo = function(i) local r = RECETTES[i] return { recipeID = i, name = r.nom, icon = i * 5, categoryID = r.cat, learned = not r.pas, craftable = true, disabled = false, relativeDifficulty = r.dif } end, GetRecipeOutputItemData = function(i) return { icon = i * 5, itemID = 700 + i } end, GetRecipeDescription = function(_, t) assert(t) return "Tissée fil à fil, elle garde un peu de la lumière du matin." end,
  GetRecipeRequirements = function() return { { name = "Aiguille", met = true } } end,
  GetRecipeSchematic = function(i) local l = {} for k = 1, RECETTES[i].comp do l[k] = { reagentType = 1, required = true, quantityRequired = k * 2, reagents = { { itemID = 40 + i * 6 + k } }, dataSlotIndex = k } end return { quantityMin = 1, quantityMax = 1, recipeType = 1, reagentSlotSchematics = l } end,
  CraftRecipe = function(i, n) note("fabrique " .. i .. "x" .. (n or 1)) end, CloseTradeSkill = function() note("ferme métier") METIER = nil EV("TRADE_SKILL_CLOSE") end }
C_Item.GetItemNameByID = function(i) return ({ "Rouleau de soie", "Fil fin", "Teinture bleue", "Poussière étrange", "Perle irisée", "Cuir léger" })[i % 6 + 1] end C_Item.GetItemIconByID = function(i) return i > 700 and i < 1100 and (i - 700) * 5 or i * 3 end C_Item.GetItemCount = function(i) local x = RECETTES[math.floor((i - 41) / 6)] if not x then return 14 + i % 9 end local q = ((i - 41) % 6 + 1) * 2 if x.n == 0 then return q == 2 and 1 or q + i % 5 end return q * x.n + i % q end
C_CurrencyInfo.GetCurrencyInfo = C_CurrencyInfo.GetCurrencyInfo or function() return { name = "Monnaie", iconFileID = 3, quantity = 5 } end
-- Social
BNET_CLIENT_WOW, WOW_PROJECT_ID = "WoW", 18
local function jeu(n, c, niv, ou) return { isOnline = true, clientProgram = "WoW", wowProjectID = 18, characterName = n, classFilename = c, characterLevel = niv, areaName = ou, gameAccountID = niv } end
BN = { { battleTag = "Brume#2210", accountName = "Camille", note = "Rencontré aux Mortemines", gameAccountInfo = jeu("Lunécume", "PRIEST", 58, "Orneval") }, { battleTag = "Corbeau#1187", accountName = "Alex", gameAccountInfo = jeu("Kharzog", "WARRIOR", 57, "Les Tarides") }, { battleTag = "Pixel#9021", accountName = "Sacha", gameAccountInfo = { isOnline = true, clientProgram = "D4", richPresence = "Dans un autre jeu" } }, { battleTag = "Falaise#3345", accountName = "Lou", isAFK = true, gameAccountInfo = jeu("Zulma", "SHAMAN", 49, "Mulgore") }, { battleTag = "Marée#7788", accountName = "Noa", gameAccountInfo = { isOnline = false } } }
function BNGetNumFriends() return #BN, 4 end C_BattleNet = { GetFriendAccountInfo = function(i) BN[i].bnetAccountID = i return BN[i] end, InviteFriend = function(i) note("invite bnet " .. i) end }
local AMIS = { { name = "Rokhan", connected = true, level = 60, className = "Chasseur", area = "Cratère d'Un'Goro" }, { name = "Tisseciel", connected = true, level = 33, className = "Druide", area = "Darnassus" }, { name = "Vermeil", connected = true, level = 60, className = "Voleur", area = "Strangleronce", dnd = true }, { name = "Ombrelune", connected = false }, { name = "Fer-de-Lance", connected = false } }
local IGN = { "Vendeurdor", "Grincheux" }
BNConnected = BNConnected or function() return true end C_BattleNet = C_BattleNet or {} C_BattleNet.AreTitleFriendsEnabled = C_BattleNet.AreTitleFriendsEnabled or function() return AMIS_TITRE end C_BattleNet.SendTitleFriendInviteByName = function(n) note("invite " .. n) end BNSendFriendInvite = function(n) note("bnet " .. n) end
C_FriendList = { GetNumFriends = function() return #AMIS end, GetFriendInfoByIndex = function(i) return AMIS[i] end, ShowFriends = function() end, GetNumWhoResults = function() return QUI and 14 or 0, 14 end, SetWhoToUi = function() end, SendWho = function(t) note("qui " .. t) end, GetNumIgnores = function() return #IGN end, GetIgnoreName = function(i) return IGN[i] end, AddFriend = function(n) note("ami " .. n) end, RemoveFriend = function(n) note("retire " .. n) end, AddIgnore = function(n) note("ignore " .. n) end, DelIgnore = function(n) note("pardonne " .. n) end }
local CL = { "WARRIOR", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "DRUID" }
C_FriendList.GetWhoInfo = function(i) return { fullName = "Voyageur" .. i, fullGuildName = i % 3 == 0 and "Les Veilleurs" or "", level = 20 + i * 2, area = "Les Tarides", filename = CL[i % 7 + 1] } end
C_CreatureInfo = { GetClassInfo = function(i) return { classFile = CL[i % 7 + 1] } end } rawset(Enum, "ClubMemberPresence", { Unknown = 0, Online = 1, OnlineMobile = 2, Offline = 3, Away = 4, Busy = 5 })
MEMBRES = {} for i, n in ipairs({ "Elyan", "Lunécume", "Rokhan", "Kharzog", "Zulma", "Tisseciel", "Vermeil", "Aubépine", "Sombrelame", "Gelure", "Marchevent", "Orage", "Silène", "Taniel", "Brisefer", "Corail", "Nuage", "Hallebarde", "Mirabelle", "Quartz", "Ronce", "Safran", "Tempête", "Ulric", "Violine", "Wren" }) do MEMBRES[i] = { isSelf = i == 1, memberId = i, name = n .. "-Serveur", presence = i < 18 and (i % 6 == 0 and 4 or 1) or 3, classID = i, level = 60 - (i * 7) % 23, zone = ({ "Orneval", "Les Tarides", "Orgrimmar", "Strangleronce", "Tanaris" })[i % 5 + 1], guid = "g" .. i, guildRank = i == 1 and "Officier" or i % 4 == 0 and "Vétéran" or "Membre", guildRankOrder = i == 1 and 2 or i % 4 == 0 and 3 or 4, memberNote = i % 3 == 0 and "Artisan de la guilde" or "", profession1Name = "Couture", profession1Rank = 210 } end
C_Club = { GetGuildClubId = function() return "9" end, GetClubMembers = function() local l = {} for i in ipairs(MEMBRES) do l[i] = i end return l end, GetMemberInfo = function(_, i) return MEMBRES[i] end, FocusMembers = function() end, UnfocusMembers = function() end, GetClubInfo = function() return { broadcast = "Raid jeudi à 20 h 45. Pensez aux potions, et à dormir la veille." } end }
C_GuildInfo = { GuildRoster = function() end, IsGuildRankAssignmentAllowed = function(_, o) return o > 2 end, SetGuildRankOrder = function(g, o) note("rang " .. g .. " " .. o) end, Invite = function(n) note("guilde " .. n) end } function CanGuildInvite() return true end function IsInGuild() return true end function GetGuildInfo() return "Les Veilleurs", "Officier", 1 end
C_PartyInfo = C_PartyInfo or {} C_PartyInfo.InviteUnit = function(n) note("invite " .. n) end ChatFrameUtil = { SendTell = function(n) note("chuchote " .. n) end, SendBNetTell = function(n) note("chuchote bnet " .. n) end }
C_ChatInfo = C_ChatInfo or {} C_ChatInfo.InChatMessagingLockdown = function() return BOSS or false end C_ChatInfo.SendChatMessage = function(t, c) note(c .. " " .. t) end function GetPlayerInfoByGUID(g) return nil, CL[(tonumber(tostring(g):match("%d+")) or 1) % 7 + 1] end
-- Groupes
local ACT = { [2] = { { "Gouffre de Ragefeu", 13, 18 }, { "Cavernes des Lamentations", 17, 24 }, { "Mortemines", 17, 26 }, { "Donjon d'Ombrecroc", 22, 30 }, { "Gnomeregan", 29, 38 }, { "Uldaman", 41, 51 }, { "Zul'Farrak", 44, 54 }, { "Maraudon", 46, 55 }, { "Temple englouti", 50, 56 }, { "Profondeurs de Rochenoire", 52, 60 }, { "Hache-Tripes", 55, 60 }, { "Stratholme", 58, 60 }, { "Scholomance", 58, 60 } }, [114] = { { "Cœur du Magma", 60, 60 }, { "Repaire d'Onyxia", 60, 60 } }, [116] = { { "Les Tarides", 10, 25 } }, [118] = { { "Goulet des Chanteguerres", 10, 60 }, { "Bassin d'Arathi", 20, 60 } }, [120] = { { "Autre", 1, 60 } } }
local PLAT = {} for c, l in pairs(ACT) do for i, a in ipairs(l) do PLAT[c * 100 + i] = { shortName = a[1], fullName = a[1], categoryID = c, minLevel = a[2], minLevelSuggestion = a[2], maxLevelSuggestion = a[3], maxNumPlayers = c == 114 and 40 or 5, orderIndex = i } end end
GR = { { "Marchevent", 3, { 210 }, "Clé trouvée, départ rapide", 1, 1, 1, 2, amis = 1 }, { "Silène", 4, { 212 }, "Porte de service, rapide", 1, 0, 3, 4 }, { "Taniel", 1, { 210, 211 }, "", 0, 0, 1, 3 }, { "Brisefer", 2, { 211 }, "Première fois, ambiance calme", 1, 0, 1, 1 }, { "Corail", 4, { 213 }, "Quête de la couronne", 0, 1, 3, 6 }, { "Hallebarde", 2, { 209 }, "", 0, 1, 1, 5 } }
C_LFGList = { GetAvailableCategories = function() return { 2, 114, 116, 118, 120 } end, GetLfgCategoryInfo = function(c) return { name = ({ [2] = "Donjons", [114] = "Raids", [116] = "Quêtes", [118] = "Champs de bataille", [120] = "Autre" })[c] } end, GetAvailableActivities = function(c) local l = {} for i in ipairs(ACT[c]) do l[i] = c * 100 + i end return l end, GetActivityInfoTable = function(a) return PLAT[a] end, RequestAvailableActivities = function() end, HasActiveEntryInfo = function() return ANNONCE or false end,
  GetFilteredSearchResults = function() return TROUVES and #GR or 0, TROUVES and (function() local l = {} for i in ipairs(GR) do l[i] = i end return l end)() or {} end, GetSearchResultInfo = function(i) local g = GR[i] return { searchResultID = i, leaderName = g[1], numMembers = g[2], activityIDs = g[3], comment = g[4], name = "", age = i * 30, isDelisted = false, numBNetFriends = 0, numCharFriends = g.amis or 0, numGuildMates = 0 } end, GetSearchResultLeaderInfo = function(i) return { classFilename = CL[GR[i][8]], level = 56 } end, GetSearchResultMemberCounts = function(i) local g = GR[i] return { TANK = g[5], HEALER = g[6], DAMAGER = g[7], NOROLE = 0 } end,
  Search = function(c, _, _, _, _, _, l) note("cherche " .. c .. " " .. (l and table.concat(l, ",") or "tout")) end, CreateListing = function(t) note("propose " .. table.concat(t.activityIDs, ",")) ANNONCE = true EV("LFG_LIST_ACTIVE_ENTRY_UPDATE") end, RemoveListing = function() ANNONCE = false EV("LFG_LIST_ACTIVE_ENTRY_UPDATE") end }
C_LFGListRoles = { GetRoles = function() return { tank = false, healer = false, dps = true } end, SetRoles = function() end } function UnitSetRole() end function GetMaxBattlefieldID() return 2 end function GetBattlefieldStatus(i) return i == 1 and FILE and "queued" or "none", "Goulet des Chanteguerres" end
function UnitIsGroupLeader(u) return u == nil or u == "player" end
-- Collections
MONT = { { "Loup des brumes", true }, { "Loup gris", false }, { "Kodo brun", false }, { "Raptor émeraude", false }, { "Cheval squelette bleu", false }, { "Loup rouge", false }, { "Tigre du Berceau-de-l'Hiver", false } }
C_MountJournal = { GetMountIDs = function() local l = {} for i in ipairs(MONT) do l[i] = i end return l end, GetMountInfoByID = function(i) return MONT[i][1], i, i * 9, MONTE == i, true, 1, MONT[i][2], false, nil, false, true, i, false end, GetMountInfoExtraByID = function(i) return 100 + i, "Il a suivi la meute jusqu'à la vallée, puis il t'a suivi.", "|cffffd200Vendeur : |rOgunaro Mufle-de-Loup\n|cffffd200Zone : |rOrgrimmar" end, SummonByID = function(i) note("monture " .. i) end, Dismiss = function() note("descend") end }
C_PetJournal = { GetSummonedPetGUID = function() return "p2" end, GetOwnedPetIDs = function() return { "p1", "p2", "p3" } end, GetPetInfoByPetID = function(p) local i = tonumber(p:sub(2)) return i, i == 1 and "Minuit" or nil, 1, 0, 0, 200 + i, i == 2, ({ "Chat noir", "Chouette effraie", "Crapaud" })[i], i * 13, 1, 1, "|cffffd200Vendeur|r", "Compagnon discret." end, SummonPetByGUID = function(p) note("mascotte " .. p) end, SummonRandomPet = function() note("mascotte au hasard") end }
C_ToyBox = { GetNumFilteredToys = function() return 4 end, GetToyFromIndex = function(i) return 800 + i end, GetToyInfo = function(i) return i, ({ "Orbe de tromperie", "Fusée d'artifice", "Boîte à musique", "Lanterne volante" })[i - 800], i % 40, false, false, 3 end } function PlayerHasToy() return true end
-- Menu
Settings = { INTERFACE_CATEGORY_ID = 1, KEYBINDINGS_CATEGORY_ID = 2, OpenToCategory = function(i) note("options " .. i) end } function ShowMacroFrame() note("macros") end function ToggleHelpFrame() note("aide") end function GetFramerate() return 144 end function GetNetStats() return 0, 0, 24, 31 end
for k, v in pairs({ SLASH_LOGOUT1 = "/logout", SLASH_QUIT1 = "/quit" }) do _G[k] = v end
-- Raid et calendrier
function date(f) return ({ ["%H:%M"] = "21:47", ["%w"] = "0", ["%d"] = "20", ["%m"] = "12" })[f] or "00:00:00" end
function GetNumGroupMembers() return RAID and 20 or 0 end
function GetRaidRosterInfo(i) local m = MEMBRES_RAID[i] return m[1], i == 1 and 2 or i == 2 and 1 or 0, math.ceil(i / 5), 60, "Classe", m[2], "Orgrimmar", i ~= 9, false, nil, false, "DAMAGER" end
MEMBRES_RAID = {} for i, n in ipairs({ "Elyan", "Lunécume", "Rokhan", "Kharzog", "Zulma", "Tisseciel", "Vermeil", "Aubépine", "Sombrelame", "Gelure", "Marchevent", "Orage", "Silène", "Taniel", "Brisefer", "Corail", "Nuage", "Hallebarde", "Mirabelle", "Quartz" }) do MEMBRES_RAID[i] = { n, ({ "WARRIOR", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "DRUID" })[i % 7 + 1] } end
function M:GetEffectiveAlpha() local a, f = 1, self while f do a = a * (f.alpha or 1) f = f.parent end return a end

-- Ce que le jeu accroche à ses propres cadres : totems, enchantements d'arme, véhicule, humeur du familier.
TOTEMS, ARMES, VOL, HUMEUR = {}, nil, false, 3
function GetTotemInfo(i) local t = TOTEMS[i] if COMBAT and t then return secret(true), secret("Totem"), secret(t[1]), secret(t[2]), secret(t[3]) end if t then return true, "Totem", t[1], t[2], t[3] end if OUTILS and COMBAT then return secret(true), secret(""), secret(0), secret(0), secret(0) end return OUTILS or false, "", 0, 0, 0 end
function DestroyTotem(i) TOTEMS[i] = nil end
function GetWeaponEnchantInfo() if ARMES then return true, ARMES[1] * 1000, 40, 1, ARMES[2] ~= nil, (ARMES[2] or 0) * 1000, 0, 2 end return false end
function CanExitVehicle() return VOL ~= false end
function UnitOnTaxi() return VOL == "vol" end
function TaxiRequestEarlyLanding() APPELS[#APPELS + 1] = "se pose" end
function VehicleExit() APPELS[#APPELS + 1] = "descend" end
function HasPetUI() return true, true end
C_PetInfo = C_PetInfo or {} C_PetInfo.GetPetHappiness = function() return HUMEUR, 125, 1 end C_PetInfo.GetPetFoodTypes = function() return { "Viande", "Poisson" } end
C_ActionBar = C_ActionBar or {} C_ActionBar.GetVehicleBarIndex = function() return 16 end C_ActionBar.GetOverrideBarIndex = function() return 18 end
function GetTotemTimeLeft(i) local t = TOTEMS[i] local v = t and t[1] + t[2] - GetTime() or 0 return v end -- lisible même en combat (relevé en jeu le 27/12)

-- États : souffle, contrôle, rythme, tirages, vols.
for _, n in ipairs({ "MirrorTimerContainer", "LossOfControlFrame", "GroupLootContainer", "DurabilityFrame", "SwingTimerManagerFrame", "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame" }) do _G[n] = _G[n] or CreateFrame("Frame", n, UIParent) end
SOUFFLES = {}
function GetMirrorTimerInfo(i) local s = SOUFFLES[i] if not s then return "UNKNOWN", 0, 0, -1, 0, "" end return s[1], GetMirrorTimerProgress(s[1]), s[3], -1, 0, s[4] end
function GetMirrorTimerProgress(t) for _, s in ipairs(SOUFFLES) do if s[1] == t then return s[2] - (GetTime() - s[5]) * 1000 * (s[6] or 1) end end return 0 end
SOUFFLE = function(t, v, m, nom, sens) SOUFFLES[1] = { t, v, m, nom, GetTime(), sens } EV("MIRROR_TIMER_START", t, v, m, -1, 0, nom) end
CONTROLES = {}
C_LossOfControl = { GetActiveLossOfControlData = function(i) local c = CONTROLES[i] if not c then return end
    return { locType = secret(c.type_ or "STUN"), spellID = secret(853), displayText = secret(c[1]), iconTexture = secret(c[2]), startTime = secret(1), timeRemaining = secret(4), duration = secret(6), lockoutSchool = secret(c.ecole or 0), priority = c.rang or 5, displayType = c.genre_ or 2 } end,
  GetActiveLossOfControlDuration = function(_, i) return CONTROLES[i] and "incantation" or nil end }
Enum.PlayerSwingType = { MainHand = 0, OffHand = 1, Ranged = 2 } C_SwingTimer = {}
TIRAGES_ = {}
function GetLootRollItemInfo(id) local t = TIRAGES_[id] if not t or t.inconnu then return end return t[1], t[2], t[3] or 1, t[4] or 2, true, t.besoin ~= false, t.cupide ~= false, false, t.besoin == false and 1 or 0, 0, 0, 0, t.modele_ or false end
function GetLootRollTimeLeft(id) local t = TIRAGES_[id] return t and math.max(0, t.fin - GetTime()) * 1000 or 0 end
function GetActiveLootRollIDs() local l = {} for id in pairs(TIRAGES_) do l[#l + 1] = id end table.sort(l) return l end
function RollOnLoot(id, q) APPELS[#APPELS + 1] = "tirage " .. id .. ":" .. q end
C_Loot = C_Loot or {} C_Loot.GetLootRollDuration = function() return 60000 end
LOOT_ROLL_INELIGIBLE_REASON1 = "Votre classe ne peut pas utiliser cet objet."
TIRE = function(id, t) t.fin = GetTime() + 60 TIRAGES_[id] = t EV("START_LOOT_ROLL", id, 60000) end
VOLS_ = { { "Orgrimmar, Durotar", "CURRENT", 0 }, { "Gadgetzan, Tanaris", "REACHABLE", 630, false }, { "Les Pitons-du-Tonnerre, Mulgore", "REACHABLE", 210, true }, { "La Croisée, Les Tarides", "REACHABLE", 110, true }, { "Reflet-de-Lune", "REACHABLE", 0, false }, { "Theramore, Âprefange", "UNREACHABLE", 0 }, { "Cabestan, Les Tarides", "REACHABLE", 180, true }, { "Long-guet, Berceau-de-l'Hiver", "REACHABLE", 99990000, false } }
function NumTaxiNodes() return #VOLS_ end function TaxiNodeName(i) return VOLS_[i][1] end function TaxiNodeGetType(i) return VOLS_[i][2] end function TaxiNodeCost(i) return VOLS_[i][3] end
function TaxiIsDirectFlight(i) return VOLS_[i][4] end function TakeTaxiNode(i) APPELS[#APPELS + 1] = "vol " .. VOLS_[i][1] end
TaxiFrame = CreateFrame("Frame", "TaxiFrame", UIParent) TaxiFrame:SetSize(605, 580) TaxiFrame:SetPoint("TOPLEFT", 60, -140) TaxiFrame:Hide()
REPOSXP = 21000 function GetXPExhaustion() return REPOSXP end
function UnitIsAFK() return ABSENT or false end function MoveViewLeftStart() TOURNE = true end function MoveViewLeftStop() TOURNE = false end
