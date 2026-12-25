-- Suite du faux client : messages privés.
local M = METHODES_CADRE
local dater = date
function time() return 1797800000 + math.floor(T) end
function date(f, t) if not t then return dater(f) end local h = math.floor(t / 60) % 1440 if f == "%H:%M" then return ("%02d:%02d"):format(math.floor(h / 60), h % 60) end return ("%02d/12"):format(20 + math.floor((t - time()) / 86400 + .001)) end
function GetNormalizedRealmName() return "Serveur" end function GetRealmName() return "Serveur" end function FlashClientIcon() end function SetItemRef(l) APPELS[#APPELS + 1] = "lien " .. l end
C_AddOns = C_AddOns or {} C_AddOns.IsAddOnLoaded = function(n) return WIM_ACTIF and n == "WIM" or false end
ERR_CHAT_PLAYER_NOT_FOUND_S = "Aucun joueur nommé '%s' n'est actuellement en jeu."
SOUNDKIT.TELL_MESSAGE = SOUNDKIT.TELL_MESSAGE or 3081
local CLAVIER
function M:SetFocus() if CLAVIER == self then return end if CLAVIER then CLAVIER:ClearFocus() end CLAVIER = self if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end end
function M:ClearFocus() if CLAVIER == self then CLAVIER = nil if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end end end
function M:HasFocus() return CLAVIER == self end
function M:HighlightText() end function M:SetHyperlinksEnabled() end function M:SetAltArrowKeyMode() end function M:SetToplevel() end
local infos = GetPlayerInfoByGUID
CLASSES = { Marchevent = { "Paladin", "PALADIN", "Humain" }, ["Lunécume"] = { "Prêtresse", "PRIEST", "Elfe de la nuit" }, Rokhan = { "Chasseur", "HUNTER", "Troll" } }
function GetPlayerInfoByGUID(g) local c = CLASSES[g] if c then return c[1], c[2], c[3] end return infos(g) end
C_FriendList.GetFriendInfo = function(n) for i = 1, C_FriendList.GetNumFriends() do local a = C_FriendList.GetFriendInfoByIndex(i) if a.name == n:gsub("%-.*", "") then return a end end end
C_BattleNet.GetAccountInfoByID = function(i) return C_BattleNet.GetFriendAccountInfo(i) end
C_BattleNet.SendWhisper = function(i, t) APPELS[#APPELS + 1] = "bnet " .. i .. " " .. t end
function BNet_GetBNetIDAccount(n) for i = 1, 5 do if C_BattleNet.GetFriendAccountInfo(i).accountName == n then return i end end end
-- La zone de saisie de Blizzard, réduite à ce que l'addon touche.
FILTRES = {}
ChatFrameUtil = { AddMessageEventFilter = function(e, f)
  -- Comme dans le jeu : les filtres s'enchaînent, le premier qui répond vrai masque le message, un texte rendu remplace le précédent.
  local avant = FILTRES[e]
  FILTRES[e] = not avant and f or function(c, n, ...)
    local r = { avant(c, n, ...) }
    if r[1] then return true end
    if r[2] ~= nil then
      local q = { f(c, n, unpack(r, 2, 20)) }
      if q[1] or q[2] ~= nil then return unpack(q, 1, 20) end
      return unpack(r, 1, 20)
    end
    return f(c, n, ...)
  end
end, ReplyTell = function() end, ReplyTell2 = function() end, InsertLink = function() return false end }
ChatFrame1EditBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent) ChatFrame1EditBox.shown = false
do local b = ChatFrame1EditBox function b:GetChatType() return b.type_ end function b:GetTellTarget() return b.cible_ end function b:UpdateHeader() end function b:ClearChat() b.type_, b.cible_ = "SAY", nil b.vide_ = (b.vide_ or 0) + 1 b:UpdateHeader() end
  ChatFrameUtil.SendTell = function(n) APPELS[#APPELS + 1] = "chuchote " .. n b.type_, b.cible_ = "WHISPER", n b:UpdateHeader() end
  ChatFrameUtil.SendBNetTell = function(n) APPELS[#APPELS + 1] = "chuchote bnet " .. n b.type_, b.cible_ = "BN_WHISPER", n b:UpdateHeader() end end
local dire = C_ChatInfo.SendChatMessage
C_ChatInfo.SendChatMessage = function(t, c, l, n) dire(t, c) if c == "WHISPER" then assert(#t <= 255, "message trop long") EV("CHAT_MSG_WHISPER_INFORM", t, n, "", "", "", "", 0, 0, "", 0, 1, (n:gsub("%-.*", ""))) end end
CHUCHOTE = function(n, t) EV("CHAT_MSG_WHISPER", t, n .. "-Serveur", "", "", "", "", 0, 0, "", 0, 1, n) end
function M:GetUnboundedStringWidth() local w = self.w self.w = 0 local r = self:GetStringWidth() self.w = w return r end
