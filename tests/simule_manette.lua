-- Faux client en mode manette : barres du jeu, touches PAD avec propriétaires et priorités, sticks, vibrations, dispositions.
-- PAD(k, bas) appuie ou relâche un bouton comme le fait le jeu : une liaison prioritaire passe devant les barres natives.
local M = METHODES_CADRE
local AGIT = { Button = true, CheckButton = true, EditBox = true, Slider = true, ItemButton = true }
MODE, STYLEPAD, STICKS, TENUS, VIBRE, REFUSMODE = "Mkb", "Letters", { { x = 0, y = 0, len = 0 }, { x = 0, y = 0, len = 0 } }, {}, 0, false
DISPO, DISPOSEES, NATIF, COUPS = 3, {}, nil, {}
function M:IsMouseEnabled() if self.souris == false then return false end return AGIT[self.genre] or self.souris or self.scripts.OnEnter ~= nil or false end
function M:EnableMouse(v) self.souris = v and true or false end
function M:SetEnabled(v) self._inerte = not v end function M:Enable() self._inerte = nil end function M:Disable() self._inerte = true end
function M:IsEnabled() return not self._inerte end
function M:DoesClipChildren() return self.coupe or false end
function M:GetScript(k) return self.scripts[k] end
function M:GetFrameStrata() local f = self while f do if f.strate then return f.strate end f = f.parent end return "MEDIUM" end
function M:GetTexCoord() return 0, 0, 0, 1, 1, 0, 1, 1 end
function M:RegisterForClicks(...) self._clics = { ... } end
-- Un clic par programme : refusé sur un bouton éteint, exécuté par le jeu quand le bouton est sécurisé.
function SECURISE(b, bouton, bas)
  local a = b.attrs
  if b.pre then local c = COMBAT COMBAT, ENLUTTE = false, c b.pre(b, bouton, bas, b.tete) COMBAT, ENLUTTE = c, nil end
  if (a.useOnKeyDown == false) == (bas and true or false) then return end
  local n = bouton == "RightButton" and "2" or "1"
  local t = a["type" .. n] or a.type
  if t == "click" and a.clickbutton then a.clickbutton:Click(bouton)
  elseif t == "macro" then local nom = tostring(a.macrotext):match("^/click ([%w_]+)") if nom then _G[nom]:Click("LeftButton") else COUPS[#COUPS + 1] = "macro:" .. tostring(a.macrotext) end
  elseif t == "action" then LANCE = a.action COUPS[#COUPS + 1] = "action:" .. tostring(a.action)
  elseif t then COUPS[#COUPS + 1] = t .. ":" .. tostring(a[t]) end
end
local function clique(b, bouton, bas)
  if b._inerte then return end
  if b.scripts.PreClick then b.scripts.PreClick(b, bouton, bas) end
  if b._mod and b._mod:find("Secure") then SECURISE(b, bouton, bas) end
  if b.scripts.OnClick then b.scripts.OnClick(b, bouton, bas) end
  if b.scripts.PostClick then b.scripts.PostClick(b, bouton, bas) end
end
function M:Click(bouton) clique(self, bouton or "LeftButton", false) end
-- Liaisons prioritaires : par propriétaire, la dernière posée gagne.
PRISES = {}
local function recalcule(k) local l = PRISES[k] local d = l and l[#l] TOUCHES[k] = d and d.b or nil end
function SetOverrideBindingClick(o, _, k, b, bouton)
  if type(o) ~= "table" then error("touche sans cadre propriétaire") end
  if COMBAT then error("touches en combat") end
  local l = PRISES[k] or {} PRISES[k] = l
  for i = #l, 1, -1 do if l[i].o == o then table.remove(l, i) end end
  l[#l + 1] = { o = o, b = b, bouton = bouton or "LeftButton" } recalcule(k)
end
function ClearOverrideBindings(o)
  if COMBAT then error("touches en combat") end
  for k, l in pairs(PRISES) do for i = #l, 1, -1 do if l[i].o == o then table.remove(l, i) end end recalcule(k) end
end
local lue = GetBindingAction
NATIVES = { PADRSTICK = "TOGGLEAUTORUN", PADLSTICK = "TOGGLEPINGSYSTEM", PADBACK = "TOGGLEWORLDMAP", PADSOCIAL = "SCREENSHOT" }
function GetBindingAction(k, prio)
  if prio and PRISES[k] and #PRISES[k] > 0 then return "CLICK " .. PRISES[k][#PRISES[k]].b .. ":LeftButton" end
  return NATIVES[k] or lue(k)
end
function IsKeyDown(k) return TENUS[k] or false end
C_GamePad = {
  GetDeviceMappedState = function() return { labelStyle = STYLEPAD, stickCount = 2, sticks = STICKS } end, GetActiveDeviceID = function() return 1 end,
  StickIndexToConfigName = function(i) return i == 0 and "Movement" or "Camera" end,
  SetVibration = function(t, f) assert(t == "Low" and f >= 0 and f <= 1) VIBRE = VIBRE + 1 end, StopVibration = function() end,
}
GetGamePadState = C_GamePad.GetDeviceMappedState
function STICK(x, y) STICKS[2] = { x = x, y = y, len = (x * x + y * y) ^ .5 } end
C_InputInterfaceStyle = { GetCurrentStyle = function() return MODE end }
C_GamepadUI = { IsValidGamepadActionStorageSlotIndex = function(i) return i >= 181 and i <= 276 end }
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { activeLayout = DISPO, layouts = {} } end
C_EditMode.SetActiveLayout = function(i) if COMBAT then error("disposition en combat") end DISPO = i DISPOSEES[#DISPOSEES + 1] = i EV("EDIT_MODE_LAYOUTS_UPDATED") end
CVARS.InputDeviceInterfaceStyle = "0"
local pose = C_CVar.SetCVar
C_CVar.SetCVar = function(k, v)
  if k == "InputDeviceInterfaceStyle" then
    if COMBAT then error("mode en combat") end
    if REFUSMODE then return end
    local m = v == "1" and "Gamepad" or "Mkb"
    if m ~= MODE then
      local a = MODE MODE = m
      GamepadMainActionBarFrame.shown = m == "Gamepad"
      GamepadMainActionBarFrame.alpha = 1
      -- Comme le jeu : la disposition « Moderne » est imposée en quittant le mode manette.
      if m == "Mkb" then DISPO = 2 EV("EDIT_MODE_LAYOUTS_UPDATED") end
      EV("INPUT_DEVICE_INTERFACE_TRANSITION", m, a)
    end
  end
  return pose(k, v)
end
-- Les barres du jeu : 8 boutons par groupe, 3 pages, une barre qui en remplace une autre.
local g = CreateFrame("Frame", "GamepadMainActionBarFrame", UIParent) g.shown = false g:SetSize(656, 202) g:SetPoint("BOTTOM", 0, 110)
local u = CreateFrame("Frame", nil, g)
g.PageUnit, u.actionBars, u.overrideBars, u.PageTracker = u, {}, {}, { currentPage = 1 }
local function barreN(nom, debut)
  local b = CreateFrame("Frame", nil, u)
  b.actionButtons = {}
  for i = 1, 8 do
    local x = CreateFrame("CheckButton", nil, b, "SecureActionButtonTemplate")
    x.action, x.id_ = debut and debut + i or 0, i
    x.GetID = function() return i end
    x.icon, x.SpecialActionIcon = x:CreateTexture(), x:CreateTexture()
    x.SpecialActionIcon.shown = false
    b.actionButtons[i] = x
  end
  function b:IsBarActivelyOverridingActionBar(q) return REMPLACE and REMPLACE[1] == nom and u.actionBars[REMPLACE[2]] == q or false end
  u.actionBars[nom] = b
  return b
end
barreN("topBar", 180) barreN("leftBar", 188) barreN("rightBar", 196) barreN("bottomBar", 204) barreN("possessBar") u.overrideBars[1], u.overrideBars[2] = barreN("friendlyTargetingBar", 212), u.actionBars.possessBar barreN("stanceBar")
u.activeBar = u.actionBars.topBar
function PAGEPAD(p) u.PageTracker.currentPage = p for i, n in ipairs({ "topBar", "leftBar", "rightBar", "bottomBar" }) do for k = 1, 8 do u.actionBars[n].actionButtons[k].action = 180 + (p - 1) * 32 + (i - 1) * 8 + k end end end
for i, s in ipairs({ 3, 7, 12, 17, 0, 0, 0, 0, 1, 2, 4, 5, 6, 8, 9, 10, 11, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 25 }) do if s > 0 then ACTIONS[180 + i] = { "spell", 100 + s } end end
for i = 213, 220 do ACTIONS[i] = { "spell", i - 60 } end
local RANG = { PADDLEFT = 1, PADDUP = 2, PADDRIGHT = 3, PADDDOWN = 4, PAD3 = 5, PAD4 = 6, PAD2 = 7, PAD1 = 8 }
function PAD(k, bas)
  TENUS[k] = bas or nil
  -- Le jeu retient à qui l'appui était destiné : le relâchement va au même.
  local l = PRISES[k] local d = l and l[#l]
  if bas then TENUS["_" .. k] = d or false else d = TENUS["_" .. k] or nil end
  if d then
    local b = _G[d.b] assert(b, "liaison sans bouton : " .. d.b)
    for _, c in ipairs(b._clics or { "LeftButtonUp" }) do if c == (bas and "AnyDown" or "AnyUp") then clique(b, d.bouton, bas and true or false) break end end
    return
  end
  if MODE ~= "Gamepad" then return end
  if k == "PADLTRIGGER" or k == "PADRTRIGGER" then
    local a, b = TENUS.PADLTRIGGER, TENUS.PADRTRIGGER
    u.activeBar = u.actionBars[a and b and "bottomBar" or a and "leftBar" or b and "rightBar" or "topBar"]
  elseif RANG[k] and bas then NATIF = u.activeBar.actionButtons[RANG[k]].action COUPS[#COUPS + 1] = "natif:" .. NATIF end
end
function TAPE(k, s) PAD(k, true) AVANCE(s or .06) PAD(k, false) AVANCE(.05) end
function BRANCHE() if NS.db.manetteMode == "demande" then NS.db.manetteMode = "auto" end EV("GAME_PAD_CONNECTED") EV("GAME_PAD_ACTIVE_CHANGED", true) AVANCE(1) end
do local prend, laisse = M.SetFocus, M.ClearFocus local ici function M:SetFocus() ici = self prend(self) end function M:ClearFocus() if ici == self then ici = nil end laisse(self) end function GetCurrentKeyBoardFocus() return ici end end
do local pose = M.SetPoint function M:SetPoint(p, a, ...) if a == "$screen" then a = UIParent end return pose(self, p, a, ...) end end
do local suit = RegisterStateDriver function RegisterStateDriver(f, n, c) suit(f, n, c) if n == "visibility" and MODE == "Gamepad" then f.shown = c ~= "hide" end end end
function GetCursorInfo() if CURSEUR then return unpack(CURSEUR) end end function ClearCursor() CURSEUR = nil end
C_SpellBook.PickupSpellBookItem = function(i) CURSEUR = { "spell", 1000 + i, "spell", 1000 + i } end
for k, v in pairs({ TOGGLEAUTORUN = "Course automatique", TOGGLEPINGSYSTEM = "Signal", TOGGLEWORLDMAP = "Carte", SCREENSHOT = "Capture d'écran", GAMEPADLEFTTARGETMODIFIER = "Viser un allié", GAMEPADRIGHTTARGETMODIFIER = "Viser un ennemi", OPENRADIAL = "Roue du jeu" }) do _G["BINDING_NAME_" .. k] = v end
NATIVES.PADLTRIGGER, NATIVES.PADRTRIGGER, NATIVES.PADLSHOULDER, NATIVES.PADRSHOULDER = "GAMEPADLEFTMOD", "GAMEPADRIGHTMOD", "GAMEPADLEFTTARGETMODIFIER", "GAMEPADRIGHTTARGETMODIFIER"
function M:SetAnchorType(a) self.ou = a end function M:GetAnchorType() return self.ou end
function M:GetMinMaxValues() return self.mini or 0, self.maxi or 1 end function M:SetValueStep(p) self.pas_ = p end function M:GetValueStep() return self.pas_ or 0 end M.GetValue = M.GetValue or function(self) return self.valeur or 0 end
-- Un cadre qui change de parent quitte la liste de l'ancien, comme en jeu.
do local change = M.SetParent function M:SetParent(p) local a = self.parent if a and a.enfants then for i, e in ipairs(a.enfants) do if e == self then table.remove(a.enfants, i) break end end end change(self, p) if p and p.enfants then p.enfants[#p.enfants + 1] = self end end end
