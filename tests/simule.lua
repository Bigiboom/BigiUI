-- Faux client : cadres, événements, valeurs secrètes (toute opération dessus est une erreur, comme en jeu).
CADRES, TOUCHES, SORTIE, T, COMBAT, MAJ, SOURIS = {}, {}, {}, 1000, false, false, { 960, 540 }
local mtSecret = {}
CLAIR = setmetatable({}, { __mode = "k" }) -- ce que le jeu affiche lui-même, sans le dire à l'addon
local function clair(v) if getmetatable(v) == mtSecret then return CLAIR[v] end return v end
for _, k in ipairs({ "__add", "__sub", "__mul", "__div", "__unm", "__lt", "__le", "__concat", "__index", "__len" }) do mtSecret[k] = function() error("opération sur une valeur secrète", 2) end end
function secret(v) if not COMBAT then return v end local t = setmetatable({}, mtSecret) CLAIR[t] = v return t end
function issecretvalue(v) return getmetatable(v) == mtSecret end
local M = {}
METHODES_CADRE = M
local function vide() end
local function nouveau(genre, nom, parent, modele)
  local f = setmetatable({ genre = genre, nom = nom, parent = parent, attrs = {}, scripts = {}, evs = {}, shown = true, w = 0, h = 0, alpha = 1, echelle = 1, _mod = modele, refs = {}, enfants = {} },
    { __index = function(s, k) if rawget(s, '_scelle') and type(k) == 'string' and k:match('^[A-Z]') then error('Attempt to access forbidden object from code tainted by an AddOn : ' .. k, 2) end if M[k] then return M[k] end if type(k) == "string" and k:match("^[A-Z]") and METHODES[k] then return vide end end })
  if parent and parent.enfants then table.insert(parent.enfants, f) end
  CADRES[#CADRES + 1] = f
  if nom then _G[nom] = f end
  return f
end
-- Comme le jeu : le contenu d'un bouton d'aura n'est plus accessible à l'addon une fois créé.
local function verrouille(b) for _, e in ipairs(b.enfants) do rawset(e, '_scelle', true) verrouille(e) end end
local function protege(f) if COMBAT and f._mod and f._mod:find("Secure") then error("ACTION INTERDITE EN COMBAT sur " .. tostring(f.nom), 3) end end
function CreateFrame(g, n, p, m) return nouveau(g, n, p, m) end
function M:CreateTexture(_, c, _, sous) local t = nouveau("Texture", nil, self) t.couche, t.sous = c or "ARTWORK", sous or 0 return t end
function M:SetDrawLayer(c, sous) self.couche, self.sous = c, sous or 0 end
function M:CreateMaskTexture() local t = self:CreateTexture() t._masque = true return t end
function M:CreateFontString(_, c) local t = nouveau("Texte", nil, self) t.couche = c or "OVERLAY" t.couleur = { 1, 1, 1, 1 } return t end
function M:SetFont(p, t, o) self.police, self.taille, self.contour = p, t, type(o) == "string" and o:find("OUTLINE") and true or nil return true end
function M:SetJustifyH(j) self.align = j end
function M:SetSpacing(e) self.interligne = e end
-- Dans WoW, le 4e argument des couleurs et SetAlpha sont UNE seule valeur : le dernier appel gagne, ils ne se multiplient pas.
function M:SetTextColor(r, v, b, a) self.couleur = { r, v, b } if a then self.alpha = a end end
function M:IsTruncated() local n = #tostring(self.texte or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") return (self.w or 0) > 0 and n * (self.taille or 16) * .5 > self.w end
function M:SetDesaturated(v) self.fade = v and 1 or 0 end
function M:SetDesaturation(v) self.fade = v end
function M:SetVertexColor(r, v, b, a) self.teinte = { r, v, b } if a then self.alpha = a end end
function M:SetColorTexture(...) self.aplat = { ... } end
function M:SetStatusBarColor(...) self.barre = { ... } end
function M:SetFrameStrata(v) self.strate = v end
function M:GetFrameStrata() local f = self while f do if f.strate then return f.strate end f = f.parent end return 'MEDIUM' end
function M:SetFrameLevel(v) local d = v - self:GetFrameLevel() local function suit(f) for _, e in ipairs(f.enfants) do if e._niv then e._niv = e._niv + d suit(e) end end end suit(self) self._niv = v end
function M:GetParent() return self.parent end
function M:GetChildren() local l = {} for _, e in ipairs(self.enfants) do if e.genre ~= "Texture" and e.genre ~= "Texte" then l[#l + 1] = e end end return unpack(l) end
function M:GetNumChildren() return select('#', self:GetChildren()) end
function M:EnableMouse(v) self.souris = v end
function M:IsMouseEnabled() return self.souris and true or false end
function M:GetOwner() return self.de end
function M:SetAllPoints(f) f = type(f) == "table" and f or self.parent self.points = { { "TOPLEFT", f, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0 } } end
function M:AddMaskTexture() self.rond = true end
function M:SetThumbTexture(t) self.pouce = nouveau("Texture", nil, self) self.pouce.texture = t end
function M:GetThumbTexture() return self.pouce end
function M:SetMinMaxValues(a, b) self.mini, self.maxi = clair(a), clair(b) end
function M:GetStatusBarTexture() if not self.tex then self.tex = nouveau("Texture", nil, self) self.tex._plein = self end return self.tex end
function M:SetSize(w, h) protege(self) if issecretvalue(w) then error("secret") end self.w, self.h = w, h if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, w, h) end end
function M:SetWidth(w) protege(self) self.w = w if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, w, self.h) end end
function M:SetHeight(h) self.h = h if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, self.w, h) end end
-- Dessin : mélange, dégradé, rotation, recadrage.
function M:SetBlendMode(m) self.melange = m end
function M:SetGradient(o, a, b) self.degrade = { o, a, b } end
function M:SetRotation(r) self.rotation = r end
function M:GetRotation() return self.rotation or 0 end
function M:SetTexCoord(...) if select('#', ...) == 4 then self.tc, self.quart = { ... }, nil else local g, b, d, _, _, h = ... self.tc, self.quart = { g, d, h, b }, 1 end end
function M:SetVertexOffset() end
function M:SetOrientation(o) self.orientation = o end
function M:SetReverseFill(v) self.inverse = v end
function M:SetStatusBarTexture(t) self.imgBarre = t end
local function cote(f, i) local e, l, b, r, t = ECHELLE(f), RECT(f) local v = ({ l, b, r, t })[i] return v and v / e end
function M:GetWidth() if self == UIParent then return 1920 end if self.w == 0 and self.points and #self.points > 1 then local l, _, r = RECT(self) if l then return (r - l) / ECHELLE(self) end end return self.w end
function M:GetHeight() if self == UIParent then return 1080 end if self.h == 0 and self.points and #self.points > 1 then local _, b, _, t = RECT(self) if b then return (t - b) / ECHELLE(self) end end return self.h end
function M:GetLeft() return self.gauche or cote(self, 1) or 0 end
function M:GetBottom() return self.bas or cote(self, 2) or 0 end
function M:GetRight() return self.gauche and self.gauche + self.w or cote(self, 3) or 0 end
function M:GetTop() return self.bas and self.bas + self.h or cote(self, 4) or 0 end
function M:GetCenter() return (self:GetLeft() + self:GetRight()) / 2, (self:GetBottom() + self:GetTop()) / 2 end
function M:GetRect() return self:GetLeft(), self:GetBottom(), self:GetRight() - self:GetLeft(), self:GetTop() - self:GetBottom() end
function M:GetEffectiveScale() return ECHELLE(self) end
function M:GetScale() return self.echelle end
function M:GetAlpha() return self.alpha end
function M:SetScale(s) protege(self) self.echelle = s end
function M:SetPoint(p, a, b, c, d)
  protege(self)
  if type(a) == "string" then a = _G[a] end
  if a == nil or type(a) == "number" then a, b, c, d = self.parent, p, a or 0, b or 0 elseif type(b) ~= "string" then b, c, d = p, b or 0, c or 0 end
  self.points = self.points or {}
  for i, x in ipairs(self.points) do if x[1] == p then table.remove(self.points, i) break end end
  table.insert(self.points, { p, a, b, c or 0, d or 0 })
end
function M:ClearAllPoints() protege(self) self.points = {} end
function M:Show() protege(self) local a = self.shown self.shown = true if not a and self.scripts.OnShow then self.scripts.OnShow(self) end end
function M:Hide() protege(self) local a = self.shown self.shown = false if a and self.scripts.OnHide then self.scripts.OnHide(self) end end
function M:SetShown(v) if v then self:Show() else self:Hide() end end
function M:IsVisible() return self.shown end
function M:HookScript(k, g) if k == "OnUpdate" then ACTIFS = nil end local a = self.scripts[k] self.scripts[k] = function(...) if a then a(...) end g(...) end end
function M:SetIgnoreParentAlpha(v) self._libre = v end
function M:IsForbidden() return false end
function M:GetObjectType() return self.genre == "Texte" and "FontString" or self.genre end
function M:GetRegions() local l = {} for _, e in ipairs(self.enfants) do if e.genre == "Texture" or e.genre == "Texte" then l[#l + 1] = e end end return unpack(l) end
function M:GetAtlas() return self.atlas end
function M:GetTexture() return self.texture end
function M:GetDebugName() return self.nom or "" end
function M:GetNormalTexture() return self.normale end
function M:GetFont() return self.police or "x", self.taille or 12, "" end
function M:EnableKeyboard(v) if COMBAT then error("clavier en combat") end self.clav = v end
function M:SetPropagateKeyboardInput(v) if COMBAT then error("clavier en combat") end self.laisse = v end
function M:IsShown() return self.shown end
function M:GetModelFileID() return not MODELE_ATTENDU and 1 or nil end
function M:SetAlphaFromBoolean() self.alpha = 0 end
function M:SetAlpha(a) a = clair(a) if a ~= a then error("NaN") end self.alpha = a end
function M:SetText(t) self.cache = issecretvalue(t) self.texte = clair(t) end
function M:SetShadowColor(_, _, _, a) self.ombre = a or 1 end
function M:SetWordWrap(v) self.unique = not v end
function M:SetClipsChildren(v) self.coupe = v end
function M:SetFormattedText(f, ...) local l = { ... } self.cache = false for i = 1, #l do if issecretvalue(l[i]) then self.cache = true end l[i] = clair(l[i]) end self.texte = f:format(unpack(l)) end
function M:SetValue(v, i) self.duree = nil if FILM and i and i ~= "Immediate" and type(self.valeur) == "number" then self.vise_ = clair(v) else self.valeur, self.vise_ = clair(v), nil end if self.genre == "Slider" and self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end end
function M:GetValue() return self.valeur or self.mini or 0 end
function M:SetTimerDuration(d, _, sens) assert(d, "durée absente") if self.duree ~= d then self.t0 = T end self.duree, self.sensDuree = d, sens end
function M:SetTexture(t) t = clair(t) self.texture, self.aplat = t, nil end
function M:SetAtlas(a) self.atlas = a end
function M:SetAttribute(k, v) protege(self) self.attrs[k] = v end
function M:GetAttribute(k) return self.attrs[k] end
function M:SetScript(k, f) if k == "OnUpdate" then ACTIFS = nil end self.scripts[k] = f end
function M:RegisterEvent(e) self.evs[e] = true end
function M:RegisterUnitEvent(e) self.evs[e] = true end
function M:UnregisterAllEvents() self.evs = {} end
function M:SetParent(p) protege(self) self.parent = p end
function M:IsMouseOver(h, b, g, d)
  if self.survol ~= nil or not FILM then return self.survol or false end
  local e, l, bas, r, t = ECHELLE(self), RECT(self)
  if not l or not VISIBLE(self) then return false end
  local x, y = SOURIS[1], SOURIS[2]
  return x >= l + (g or 0) * e and x <= r + (d or 0) * e and y >= bas + (b or 0) * e and y <= t + (h or 0) * e
end
function M:IsProtected() return false end
-- Comme en jeu : un enfant naît un cran au-dessus de son parent, et le suit s'il bouge.
function M:GetFrameLevel() return self._niv or self.parent and self.parent ~= UIParent and M.GetFrameLevel(self.parent) + 1 or 1 end
function M:SetFrameRef(k, f) self.refs[k] = f end
function PlayerInCombat() return ENLUTTE or COMBAT end -- code sécurisé : combat du joueur ou de son familier
function M:GetFrameRef(k) return self.refs[k] end
function M:WrapScript(f, s, pre, post) f.pre = assert(loadstring("local self, button, down, owner = ... " .. pre)) f.post = post and assert(loadstring("local self, message, button, down, owner = ... " .. post)) f.tete = self end
function M:RegisterAutoHide() end function M:SetBindingClick() end function M:ClearBindings() end
function M:Execute(code) assert(loadstring("local self, owner = ... " .. code))(self, self) end
function M:GetEffectiveAttribute(k, b) local p = MAJ and "shift-" or "" local n = b == "RightButton" and "2" or "1" for _, x in ipairs({ p .. k .. n, "*" .. k .. n, p .. k .. "*", "*" .. k .. "*", k }) do if self.attrs[x] ~= nil then return self.attrs[x] end end end
VOLETS = { [251] = { "Téléportation", { { 3567, true, "Téléportation : Orgrimmar" }, { 3566, true, "Téléportation : Thunder Bluff" }, { 1297659, false, "Téléportation : Dalaran" } } }, [270] = { "Auras", { { 643, true, "Aura de dévotion" }, { 10290, true, "Aura de dévotion" }, { 7294, true, "Aura de vindicte" } } }, [269] = { "Postures", {}, false } }
function GetNumFlyouts() return 3 end function GetFlyoutID(i) return ({ 251, 270, 269 })[i] end
function GetFlyoutInfo(id) local v = VOLETS[id] if v then return v[1], "", #v[2], v[3] ~= false end end
function GetFlyoutSlotInfo(id, i) local s = VOLETS[id][2][i] return s[1], s[1], s[2], s[3], 0 end
function M:GetMousePosition() local x, y = (SOURIS[1] - self.gauche) / self.w, (SOURIS[2] - self.bas) / self.h if x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end end
WorldFrame = nouveau("Frame", "WorldFrame") function UnitRace() return "Orc", "Orc" end function UnitPosition() end UIParent = nouveau("Frame", "UIParent")
for _, n in ipairs({ "MainActionBar", "StatusTrackingBarManager", "MultiBarBottomLeft", "MultiBarBottomRight", "PlayerFrame", "TargetFrame", "StanceBar", "PlayerCastingBarFrame", "BagsBar",
  "MicroMenuContainer", "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot", "KeyRingButton", "MinimapCluster", "MinimapBackdrop", "MinimapCompassTexture", "GameTooltip" }) do nouveau("Frame", n, UIParent) end
MinimapCluster.BorderTop = nouveau("Frame")
function GetCursorPosition() return SOURIS[1], SOURIS[2] end
function InCombatLockdown() return COMBAT end
function UnitAffectingCombat() return COMBAT end
function GetTime() return T end
function date() return "00:00:00" end
function GetBuildInfo() return "1.60.1", "71542", "", 16001 end
function print(s) SORTIE[#SORTIE + 1] = tostring(s) end
function IsShiftKeyDown() return MAJ end function IsControlKeyDown() return false end function IsAltKeyDown() return false end
function GetBindingKey(c) return LIAISONS[c] end
function ClearOverrideBindings() if COMBAT then error("touches en combat") end end
function SetOverrideBindingClick(o, _, k, b) if type(o) ~= "table" then error("touche sans cadre propriétaire") end if COMBAT then error("touches en combat") end TOUCHES[k] = b end
ETATS = {}
function RegisterStateDriver(f, n, c) ETATS[n] = c end
function CreateColor(r, g, b, a) return { r, g, b, a or 1, r = r, g = g, b = b, a = a or 1, GetRGB = function() return r, g, b end, GetRGBA = function() return r, g, b, a or 1 end } end
unpack = unpack or table.unpack
function UnitFullName(u) return UnitName(u), nil end
C_PlayerInfo = C_PlayerInfo or {} function C_PlayerInfo.ShouldDisplaySurname() return false end
SlashCmdList, RAID_CLASS_COLORS = {}, { MAGE = { r = .2, g = .8, b = .9 } }
CurveConstants = { ScaleTo100 = {} }
Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end })
C_Timer = { After = function(d, f) MINUTEURS[#MINUTEURS + 1] = { T + d, f } end, NewTicker = function(d, f) TICS[#TICS + 1] = { d, T + d, f } end }
MINUTEURS, TICS, ACTIONS, FROID, LIAISONS = {}, {}, {}, {}, {}
C_ActionBar = { IsActionInRange = function(s) return s ~= 5 end,
  HasAction = function(s) return ACTIONS[s] ~= nil end, GetActionTexture = function(s) return s end, IsUsableAction = function() return true, false end, GetActionText = function(s) return "macro" .. s end,
  GetActionCooldown = function(s) return { isActive = FROID[s] or false, isOnGCD = false, duration = secret(8) } end, GetActionCooldownDuration = function(s) return "duree" .. s end }
function GetActionInfo(s) local a = ACTIONS[s] if a then return a[1], a[2] end end
C_Spell = { IsSpellUsable = function(n) return REACTION and REACTION[n] or false, false end, GetSpellCooldown = function() return { isActive = false } end, GetSpellName = function(i) if issecretvalue(i) then return secret('Sort') end return i <= 12 and "Portail : Ville " .. i or "Sort" .. i end }
C_Item = { GetItemNameByID = function(i) return ({ [501] = "Capuche de l'aube", [502] = "Pendentif de givre", [503] = "Mantelet du veilleur", [504] = "Cape de brume", [505] = "Robe de l'archimage", [506] = "Chemise de lin", [508] = "Brassards runiques", [509] = "Gants de tissu lunaire", [510] = "Ceinture d'obsidienne", [511] = "Jambières du cercle", [512] = "Bottes du crépuscule", [513] = "Anneau de veille", [515] = "Talisman de braise", [516] = "Orbe de clarté", [517] = "Bâton du givre éternel", [518] = "Lanterne d'argent", [519] = "Baguette de foudre" })[i] or "Objet" .. i end }
CIBLE = false
function UnitExists(u) if GROUPE and GROUPE[u] then return true end if u == "npc" or u == "questnpc" then return PNJ ~= nil end if u:find("^party") or u:find("^raid") or u == "pet" or u == "focus" then return false end return u == "player" or CIBLE end
VIE = 5000
VIES, NIVEAU, XP = {}, 57, 40000
function UnitHealth(u) return secret(GROUPE and GROUPE[u] and GROUPE[u][2] or u == "player" and VIE or VIES[u] or 4000) end function UnitHealthMax() return secret(5000) end
function UnitPower() return secret(6000) end function UnitPowerMax() return 6000 end
function UnitName(u) if GROUPE and GROUPE[u] then return GROUPE[u][1] end if u == "npc" or u == "questnpc" then return PNJ end return u == "player" and "Elyan" or secret(u == "target" and "Loup des forêts" or "Autre") end function UnitCanAttack() return true end
C_CurveUtil = { CreateCurve = function() local p = {} return { AddPoint = function(_, x, y) p[#p + 1] = { x, y } end, eval = function(v) for i = 2, #p do if v <= p[i][1] then local a, b = p[i - 1], p[i] return a[2] + (b[2] - a[2]) * (v - a[1]) / (b[1] - a[1]) end end return p[#p][2] end } end }
function UnitHealthPercent(u, _, c) if c and c.eval then return secret(c.eval((GROUPE and GROUPE[u] and GROUPE[u][2] or u == "player" and VIE or VIES[u] or 4000) / 5000)) end return secret((GROUPE and GROUPE[u] and GROUPE[u][2] or u == "player" and VIE or VIES[u] or 4000) / 50) end
-- INCANTES[unité] remplace INCANTE (commun à tous) dès qu'elle existe.
function UnitCastingInfo(u) local n = INCANTE if INCANTES then n = INCANTES[u] end return n, n, 7, 0, DUREE or 0, false, 0, n and secret(false) end function UnitChannelInfo() end
function UnitCastingDuration() return "incantation" end
C_DamageMeter = { IsDamageMeterAvailable = function() return true, "" end, GetCombatSessionFromType = function() return { maxAmount = secret(900), combatSources = {
  { name = secret("Elyan"), totalAmount = secret(900), amountPerSecond = secret(120), classFilename = "MAGE" }, { name = secret("Autre"), totalAmount = secret(400), amountPerSecond = secret(60), classFilename = "INCONNU" } } } end }
function EV(e, ...) for _, f in ipairs(CADRES) do if f.evs[e] and f.scripts.OnEvent then f.scripts.OnEvent(f, e, ...) end end end
function VISIBLE(f) while f do if not f.shown then return false end f = f.parent end return true end
function AVANCE(s)
  for _ = 1, math.ceil(s * 60 - .001) do
    T = T + 1 / 60
    if FILM then PASFILM(1 / 60) end
    local m = MINUTEURS MINUTEURS = {}
    for _, x in ipairs(m) do if x[1] <= T then x[2]() else MINUTEURS[#MINUTEURS + 1] = x end end
    for _, x in ipairs(TICS) do if x[2] <= T then x[2] = T + x[1] x[3]() end end
    if not ACTIFS then ACTIFS = {} for _, f in ipairs(CADRES) do if f.veille or f.scripts and f.scripts.OnUpdate then ACTIFS[#ACTIFS + 1] = f end end end
    for _, f in ipairs(ACTIFS) do if f.veille then local v = UnitExists(f.attrs.unit) and true or false if v ~= f.shown then f.shown = v end end if f.scripts.OnUpdate and VISIBLE(f) then f.scripts.OnUpdate(f, 1 / 60) end end
  end
end
-- Clic sécurisé : exécuté par Blizzard, donc permis en combat.
function CLIC(b, bas)
  local c = COMBAT
  if b.pre then
    COMBAT = false
    local r = b.tete.refs.roue
    if bas then SOURIS0 = SOURIS end
    if bas and r then r.gauche, r.bas = SOURIS[1] - r.w / 2, SOURIS[2] - r.h / 2 end
    local arret = b.pre(b, "LeftButton", bas, b.tete)
    COMBAT = c if arret == false then return end
  end
  local quand = b.attrs.useOnKeyDown == false and not bas or b.attrs.useOnKeyDown ~= false and bas
  if quand and b.attrs.type == "action" then LANCE = b.attrs.action end
  if b.scripts.PostClick then b.scripts.PostClick(b, "LeftButton", bas) end
end

for _, n in ipairs({ "Character", "Spellbook", "Talent", "Profession", "Legacy", "QuestLog", "LFD", "Guild", "Collections", "Store", "Help", "MainMenu" }) do nouveau("Button", n .. "MicroButton", MicroMenuContainer) end
nouveau("Button", "QuickJoinToastButton", UIParent) nouveau("Frame", "UIErrorsFrame", UIParent)
for _, n in ipairs({ "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot", "KeyRingButton" }) do _G[n]:SetSize(36, 36) getmetatable(_G[n]).__index = M end
C_ActionBar.IsConsumableAction = function(s) return ACTIONS[s] and ACTIONS[s][1] == "item" end
C_ActionBar.GetActionCharges = function(s) return { currentCharges = secret(2), maxCharges = s == 4 and 2 or 1 } end
C_ActionBar.GetActionDisplayCount = function(s) return secret(C_ActionBar.IsConsumableAction(s) and "12" or "") end
C_Container = { GetContainerNumFreeSlots = function() return 5 end, GetContainerNumSlots = function() return 16 end }
CVARS = {}
C_CVar = { GetCVarDefault = function() return '1.9' end, GetCVar = function(k) return CVARS[k] end, GetCVarBool = function(k) return CVARS[k] == "1" end, SetCVar = function(k, v) CVARS[k] = v end }
C_UI = { Reload = function() RECHARGE = true end }
UISpecialFrames, BINDING_NAME_MOVEFORWARD = {}, "Avancer"
function UnitXP() return XP end function UnitXPMax() return 100000 end function UnitLevel(u) return u == "player" and NIVEAU or 57 end function GetMaxLevelForPlayerExpansion() return 60 end
function BreakUpLargeNumbers(n) return tostring(n) end function GetBindingText(k) return k end function GetCurrentBindingSet() return 1 end function SaveBindings() ENREGISTRE = true end
function GetCursorInfo() if type(CURSEUR) == 'table' then return unpack(CURSEUR) end return CURSEUR end function ClearCursor() CURSEUR = nil end
function PickupAction(s) CURSEUR = ACTIONS[s] ACTIONS[s] = nil end function PlaceAction(s) ACTIONS[s], CURSEUR = CURSEUR, ACTIONS[s] end
function GetBindingAction(k) if k == "Z" then return "MOVEFORWARD" end for c, x in pairs(LIAISONS) do if x == k then return c end end return "" end
function SetBinding(k, c) if COMBAT then error("touches en combat") end for n, x in pairs(LIAISONS) do if x == k then LIAISONS[n] = nil end end if c then LIAISONS[c] = k end EV("UPDATE_BINDINGS") end

-- Conteneur de buffs du jeu : pose de faux effets avec le vrai habillage de l'addon.
for k in ("SetIcon SetDurationCooldown SetApplicationCount SetDurationText SetTooltipAnchorPoint SetCancelAuraButtons SetFlowLayoutAnchorPoint SetFlowLayoutAxis SetFlowLayoutMaximumLineSize SetItemEnchantmentLayout SetUnit SetEnabled UpdateAllAuras SetFormatter SetRounding SetDesiredUnitCount SetStripIntervalWhitespace SetDefaultAbbreviation SetMillisecondsThreshold"):gmatch("%S+") do M[k] = function() end end
function M:SetFlowLayoutMaximumLineSize(n) self.large_ = n end
function M:SetFlowLayoutGrowthDirection(_, y) self.sens = y self.px, self.py = 0, 0 end
function M:AddAuraGroup(cle, filtre, o)
  assert(type(o.layout.elementWidth) == "number" and o.maxFrameCount and o.sortMethod and o.sortDirection)
  for i = 1, math.min(o.maxFrameCount, filtre == "HELPFUL" and 14 or filtre:find("RAID") and 1 or 3) do
    local b = nouveau("Button", nil, self) o.initializeFrame(b) verrouille(b)
    if self.px + b.w > (self.large_ or 260) then self.px, self.py = 0, self.py + b.h + 8 end
    local p = self.sens > 0 and "BOTTOMLEFT" or "TOPLEFT"
    b:SetPoint(p, self, p, self.px, self.py * self.sens) self.px = self.px + b.w + 3
    for _, t in ipairs(b.enfants) do if t.genre == "Texture" and not t.aplat and not t.texture then t.texture = i * 3 + #filtre end end
    for _, f in ipairs(b.enfants) do for _, t in ipairs(f.enfants) do if t.genre == "Texte" then t.texte = t.points[1][1] == "BOTTOM" and (i * 7 .. "s") or i == 1 and b.w >= 16 and "2" or "" end end end
  end
  self.px = self.px + 3
end
-- PROC(id, montre) : fait apparaître un effet suivi par un emplacement filtré.
EMPLACEMENTS, REACTION = {}, {}
function M:AddAuraSlot(cle, filtre, o)
  assert(filtre == "HELPFUL" and next(o.candidateFilters.includeSpellIDs))
  local b = nouveau("Button", nil, self) o.initializeFrame(b) verrouille(b) b.shown = false
  for id in pairs(o.candidateFilters.includeSpellIDs) do EMPLACEMENTS[id] = b end
  return b
end
function M:SetApplicationBar(b, o) assert(o.maxApplications > 1) b.mini, b.maxi, self.pile_ = o.minApplications, o.maxApplications, b end
function M:SetIcon(t) self.i_ = t end function M:SetSpellName(t) self.nom_ = t end function M:SetApplicationCount(t) self.n_ = t end function M:SetDurationBar(b, o) assert(o.direction) self.temps_ = b end
-- Une boucle lancée montre sa première image.
function M:SetTarget(t) local g = self.parent g.cible_ = g.cible_ or t end function M:SetLooping() self.boucle_ = true end function M:Play() if self.boucle_ then self.cible_.alpha = 1 end end
function M:AddAuraShownAnimation(g) assert(g.genre == "AnimGroupe") g:Play() end
function PROC(id, nom, n, part) local b = EMPLACEMENTS[id] b.shown = nom ~= nil if nom then if b.pile_ then b.pile_.valeur = n or 1 end b.temps_.mini, b.temps_.maxi, b.temps_.valeur = 0, 1, part or 1 end end
function M:CreateAnimationGroup() return nouveau("AnimGroupe", nil, self) end function M:CreateAnimation() return nouveau("Anim", nil, self) end
for k in ("SetOrder SetSmoothing SetOffset SetFromAlpha SetToAlpha SetStartDelay Stop"):gmatch("%S+") do M[k] = M[k] or function() end end
function M:AddItemEnchantment(m, o) assert(m) o.initializeFrame(nouveau("Button", nil, self)) end
function M:CreateLine() return nouveau("Ligne", nil, self) end
AnchorUtil, AuraContainerSortMethod, AuraContainerSortDirection = { FlowLayoutAxis = { Horizontal = 0 } }, { ExpirationOnly = 1 }, { Normal = 0 }
AuraContainerItemEnchantmentSlot, CustomAuraContainerItemEnchantmentPlacement = { MainHand = 1, OffHand = 2 }, { BeforeAuraGroups = 1 }
function M:SetFontString(t) self.sortie = t t.lien = self end function M:SetDuration(d) self.t0, self.quoi = T, d if self.sortie then self.sortie.texte = '2.4' end end
C_DurationUtil = { CreateDurationTextBinding = function() return nouveau("Lien") end } C_AddOns = C_AddOns or {} C_AddOns.GetAddOnMetadata = function() return 'test' end
C_StringUtil = { TruncateWhenZero = function(v) local x = clair(v) return secret(x == 0 and '' or tostring(math.floor(x))) end, WrapString = function(v, p) local x = clair(v) return secret(x == '' and '' or clair(p) .. x) end, RoundToNearestString = function(v) return secret(tostring(math.floor(clair(v) + .5))) end, CreateSecondsFormatter = function() return nouveau("Format") end }
PLAQUES = {}
C_NamePlate = { GetNamePlateForUnit = function(u) return PLAQUES[u] or PLAQUE end } PLAQUE = nouveau("Frame", nil, UIParent)
nouveau("Frame", "BuffFrame", UIParent) nouveau("Frame", "DebuffFrame", UIParent)
function UnitIsPlayer(u) return u == "player" end function UnitClass() return "Mage", "MAGE" end function UnitIsTapDenied() return false end function UnitReaction() return 2 end
function UnitClassification(u) return u == "target" and "elite" or "normal" end function UnitPowerType() return 0, "MANA" end function UnitIsDeadOrGhost() return false end
PowerBarColor = { MANA = { r = 0, g = 0, b = 1 }, RAGE = { r = 1, g = 0, b = 0 }, ENERGY = { r = 1, g = 1, b = 0 } }
C_UnitAuras = C_UnitAuras or {} C_UnitAuras.AddPrivateAuraAnchor = function(a) assert(a.unitToken and a.auraIndex and a.parent and a.iconInfo.iconAnchor.relativeTo) PRIVES = (PRIVES or 0) + 1 return PRIVES end
JCJ, REPOS, SUIVIE = {}, false, nil
function UnitIsPVP(u) return JCJ[u] or false end function UnitIsPVPFreeForAll() return false end function IsPVPTimerRunning() return JCJ.player or false end function GetPVPTimer() return JCJ.player and 272000 or 301000 end function IsResting() return REPOS end
function UnitIsGroupLeader(u) return u == "party1" end
C_PvP = C_PvP or {} C_PvP.GetZonePVPInfo = function() return "contested", false end
function RegisterUnitWatch(b) b.veille = true ACTIFS = nil end function GameTooltip_SetDefaultAnchor() end
function UnitChannelDuration() return "canal" end
CVARS_ = nil


-- 0.4 : dialogues, groupe, plaques, fenêtres.
for _, n in ipairs({ "QuestFrame", "GossipFrame", "CustomGossipFrameManager", "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer", "CompactRaidFrameManager", "PetFrame", "FocusFrame", "PetActionBar", "ObjectiveTrackerFrame", "ChatFrame1", "ChatFrame1Tab", "ChatFrame1EditBox", "ChatFrame1ButtonFrame" }) do nouveau("Frame", n, UIParent) end
for i = 1, 10 do nouveau("Button", "StanceButton" .. i, StanceBar) nouveau("Button", "PetActionButton" .. i, PetActionBar) end
function M:SetUnit(u) if self.genre == "PlayerModel" then self.unite3d, self.zoom3d, self.dist3d = u, 0, 1 if self.scripts.OnModelLoaded then self.scripts.OnModelLoaded(self) end end end
function M:SetCreature() self.unite3d = "npc" end
function M:SetDisplayInfo() self.unite3d = "npc" end
function M:ClearModel() self.unite3d = nil end
function M:SetPortraitZoom(z) self.zoom3d = z end
function M:SetCamDistanceScale(d) self.dist3d = d end
function M:SetFacing(a) self.angle3d = a end
function M:GetFacing() return self.angle3d or 0 end
for k in ("SetPosition SetAnimation SetModelAlpha SetModelScale SetLight SetPaused SetSheathed SetKeepModelOnHide RefreshUnit RefreshCamera SetDoBlend FreezeAnimation SetParticlesEnabled MakeCurrentCameraCustom UseModelCenterToTransform"):gmatch("%S+") do M[k] = M[k] or function() end end
local function clair(v) if issecretvalue(v) then return CLAIR[v] end return v end
function M:SetAlphaFromBoolean(v, a, b) self.alpha = clair(clair(v) and a or b) end
C_CurveUtil.EvaluateColorValueFromBoolean = function(v, a, b) return secret(clair(clair(v) and a or b)) end
POLICES = {} function GetFonts() return POLICES end
PoliceTest = nouveau("Texte", nil, UIParent) PoliceTest.shown = false PoliceTest.taille = 12 POLICES[1] = "PoliceTest"
function hooksecurefunc(a, b, c) if type(a) == "table" then if b ~= "SetParent" then return end local o = a[b] a[b] = function(...) o(...) c(...) end return end local o = _G[a] or function() end _G[a] = function(...) o(...) b(...) end end
CHAT_FRAMES, CHAT_FRAME_TEXTURES, UIPanelWindows = { "ChatFrame1" }, { "Background" }, { CharacterFrame = {}, WorldMapFrame = {} }
C_ChatBubbles = { GetAllChatBubbles = function() return BULLES or {} end }
C_UnitAuras, SOUNDKIT = C_UnitAuras or {}, {} function PlaySound() end
ITEM_QUALITY_COLORS = { [1] = { r = 1, g = 1, b = 1 }, [2] = { r = .12, g = 1, b = 0 }, [3] = { r = 0, g = .44, b = .87 } }
function IsModifierKeyDown() return MAJ end function IsModifiedClick() return false end function GetQuestDifficultyColor() return { r = 1, g = .82, b = .2 } end
BOUCLIER = {}
function UnitGetTotalAbsorbs(u) return secret(BOUCLIER[u] or 0) end
function UnitGUID(u) return 'Player-' .. u .. ((GROUPE and GROUPE[u] or {})[1] or '') end
function UnitIsVisible(u) return UnitIsConnected(u) end function SetPortraitTexture(t) t.texture = 'VISAGE' end function M:SetAnimation(n) self.anim3d = n end
function UnitIsConnected(u) return not (GROUPE and GROUPE[u] and GROUPE[u].parti) end function UnitGetIncomingHeals() return secret(500) end function GetRaidTargetIndex() end
function UnitInRange(u) local g = GROUPE and GROUPE[u] or {} return secret(not (g.loin or g.nonVerifie)), secret(not g.nonVerifie) end function UnitIsUnit(a, b) return a == b or b == "target" and GROUPE and GROUPE[a] and GROUPE[a].vise or false end function GetReadyCheckStatus() return "ready" end
function IsInGroup() return GROUPE ~= nil end function UnitThreatSituation() return secret(3) end function UnitNameplateShowsWidgetsOnly() return false end function UnitIsGameObject() return false end
function GetShapeshiftForm() return FORME or 0 end function GetNumShapeshiftForms() return FORMES or 0 end function GetShapeshiftFormInfo(i) return i + 5, i == 2, true end function GetShapeshiftFormCooldown() return 0, 0 end
function GetPetActionInfo(i) if i < 7 then return "Ordre", i + 11, false, i == 2, false, i == 4 end end function GetPetActionCooldown() return 0, 0 end
C_CurrencyInfo = { GetCoinTextureString = function(n)
  local t = {}
  for _, p in ipairs({ { math.floor(n / 10000), "Gold" }, { math.floor(n / 100) % 100, "Silver" }, { n % 100, "Copper" } }) do if p[1] > 0 or p[2] == "Copper" and #t == 0 then t[#t + 1] = p[1] .. "|TInterface\\MoneyFrame\\UI-" .. p[2] .. "Icon:14:14:2:0|t" end end
  return table.concat(t, " ")
end }
C_QuestLog = { GetQuestDifficultyLevel = function() return 12 end } C_QuestInfoSystem = { GetQuestRewardSpells = function() end }
Q = { choix = 0, objets = 0, xp = 0, or_ = 0, cout = 0, requis = 0 }
function GetQuestID() return 77 end function GetSuggestedGroupSize() return Q.groupe or 0 end function GetTitleText() return Q.titre end function GetObjectiveText() return Q.objectif end function GetQuestText() return Q.recit end function GetProgressText() return Q.recit end function GetRewardText() return Q.recit end
function GetNumQuestChoices() return Q.choix end function GetNumQuestRewards() return Q.objets end function GetRewardXP() return Q.xp end function GetRewardMoney() return Q.or_ end function GetRewardHonor() return 0 end function GetRewardTitle() end
function GetQuestItemInfo(g, i) return ({ "Bottes du traqueur des plaines", "Gants en cuir souple", "Cape du messager", "Potion de soins" })[g == "reward" and 4 or i], i * 4 + #g, g == "reward" and 5 or 1, g == "reward" and 1 or 2 + i % 2, i ~= 3 end
function GetQuestItemLink() end function GetNumQuestItems() return Q.requis end function IsQuestItemHidden() return 0 end function GetQuestMoneyToGet() return Q.cout end function IsQuestCompletable() return Q.prete end function QuestGetAutoAccept() return Q.auto end function QuestFlagsPVP() return Q.jcj end
APPELS = {} for _, n in ipairs({ "AcceptQuest", "CompleteQuest", "GetQuestReward", "CloseQuest", "AcknowledgeAutoAcceptQuest", "SelectActiveQuest", "SelectAvailableQuest" }) do _G[n] = function(...) APPELS[#APPELS + 1] = n .. (... ~= nil and tostring(...) or "") end end
function GetNumActiveQuests() return 1 end function GetNumAvailableQuests() return 1 end function GetActiveTitle() return "Ancienne", true end function GetAvailableTitle() return "Nouvelle" end function GetActiveLevel() return 10 end function GetAvailableLevel() return 11 end function GetAvailableQuestInfo() return false end function GetGreetingText() return "Salut." end
DIAL = { options = {}, dispo = {}, actives = {} }
C_GossipInfo = { GetOptions = function() return DIAL.options end, GetAvailableQuests = function() return DIAL.dispo end, GetActiveQuests = function() return DIAL.actives end, ForceGossip = function() return false end, GetText = function() return DIAL.texte end }
for _, n in ipairs({ "SelectOptionByIndex", "SelectActiveQuest", "SelectAvailableQuest", "CloseGossip" }) do C_GossipInfo[n] = function(x) APPELS[#APPELS + 1] = "G." .. n .. tostring(x or "") end end
function UnitClass(u) local c = GROUPE and GROUPE[u] and GROUPE[u][3] or "MAGE" return c, c end function UnitIsPlayer(u) return u == "player" or GROUPE and GROUPE[u] ~= nil end
for k, c in pairs({ WARRIOR = { .78, .61, .43 }, PRIEST = { 1, 1, 1 }, HUNTER = { .67, .83, .45 }, SHAMAN = { 0, .44, .87 }, DRUID = { 1, .49, .04 }, ROGUE = { 1, .96, .41 } }) do RAID_CLASS_COLORS[k] = { r = c[1], g = c[2], b = c[3] } end
-- Une fenêtre de Blizzard en réduction : cadre, fond, onglet, bouton, croix, case d'objet, champ de saisie.
do
  local w = nouveau("Frame", "CharacterFrame", UIParent) w.shown = false w:SetSize(400, 500) w:SetPoint("LEFT", 200, 0)
  w.NineSlice, w.Bg = nouveau("Frame", nil, w), w:CreateTexture() w.Bg.texture = 5
  w.decor = w:CreateTexture() w.decor.atlas = "UI-Character-Info-General-BG"
  w.papier = w:CreateTexture() w.papier.atlas = "QuestBG-Parchment"
  local b = nouveau("Button", "CharacterFrameBouton", w) b.Left, b.Middle, b.Right = b:CreateTexture(), b:CreateTexture(), b:CreateTexture()
  local x = nouveau("Button", "CharacterFrameCloseButton", w) x.normale = x:CreateTexture()
  local i = nouveau("Button", "CharacterCase", w) i.icon, i.Count, i.normale = i:CreateTexture(), i:CreateFontString(), i:CreateTexture()
  local o = nouveau("Button", "CharacterOnglet", w) o.Left, o.LeftActive = o:CreateTexture(), o:CreateTexture()
  local e = nouveau("EditBox", "CharacterChamp", w) e.Left = e:CreateTexture()
end

-- Rendu : calcule la place de chaque élément comme le fait le jeu, pour en tirer une image.
local function ech(f) local e = 1 while f do e = e * (f.echelle or 1) f = f.parent end return e end
ECHELLE = ech
-- MEMO : places déjà calculées, valable le temps d'une image seulement.
local MEMO
local rect
-- Part remplie d'une barre, de 0 à 1.
local DUREES = { incantation = 2.5, canal = 3 }
local function part(s)
  if s.duree then
    if not FILM then return .6 end
    local v = math.min(1, (T - (s.t0 or T)) / (DUREES[s.duree] or 8))
    return s.sensDuree == "RemainingTime" and 1 - v or v
  end
  local a, b, v = s.mini or 0, s.maxi, s.valeur
  if type(v) ~= "number" or type(b) ~= "number" or b <= a then return 1 end
  return math.max(0, math.min(1, (v - a) / (b - a)))
end
local function calcule(f, n)
  if f == UIParent then return 0, 0, 1920, 1080 end
  if f._plein and not (f.points and #f.points > 0) then
    local s = f._plein local l, b, r, t = rect(s, (n or 0) + 1)
    if not l then return end
    local v = part(s)
    if s.orientation == "VERTICAL" then return l, b, r, b + (t - b) * v end
    if s.inverse then return r - (r - l) * v, b, r, t end
    return l, b, l + (r - l) * v, t
  end
  n = n or 0
  if n > 60 or not f.points or #f.points == 0 then return end
  local e, w, h = ech(f), f.w, f.h
  if f.points[1][2] == '$cursor' then return SOURIS0[1] - w / 2, SOURIS0[2] - h / 2, SOURIS0[1] + w / 2, SOURIS0[2] + h / 2 end
  if f.genre == "Texte" then
    if type(f.texte) ~= "string" and type(f.texte) ~= "number" then return end
    local a, b = MESURE(tostring(f.texte), f.taille or 12, f.unique and 0 or f.w or 0, f.interligne or 0, f.police)
    w, h = f.w > 0 and f.w or a, b
  end
  w, h = w * e, h * e
  local xa, xb, xc, ya, yb, yc
  for _, p in ipairs(f.points) do
    local l, b, r, t = rect(p[2] or UIParent, n + 1)
    if not l then return end
    local px = (p[3]:find("LEFT") and l or p[3]:find("RIGHT") and r or (l + r) / 2) + p[4] * e
    local py = (p[3]:find("TOP") and t or p[3]:find("BOTTOM") and b or (b + t) / 2) + p[5] * e
    if p[1]:find("LEFT") then xa = px elseif p[1]:find("RIGHT") then xb = px else xc = px end
    if p[1]:find("BOTTOM") then ya = py elseif p[1]:find("TOP") then yb = py else yc = py end
  end
  local function axe(a, b, c, d) if a and b then return a, b elseif a then return a, a + d elseif b then return b - d, b else return c - d / 2, c + d / 2 end end
  local l, r = axe(xa, xb, xc, w) local b, t = axe(ya, yb, yc, h)
  return l, b, r, t
end
function rect(f, n)
  if not MEMO then return calcule(f, n) end
  local m = MEMO[f]
  if not m then m = { calcule(f, n) } MEMO[f] = m end
  return m[1], m[2], m[3], m[4]
end
RECT = rect
local ST = { BACKGROUND = 0, LOW = 1, MEDIUM = 2, HIGH = 3, DIALOG = 4, FULLSCREEN = 5, FULLSCREEN_DIALOG = 6, TOOLTIP = 7 }
local CO = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }
local REGION = { Texture = true, Texte = true, Ligne = true }
local function strate(f) while f do if f.strate then return ST[f.strate] or 2 end f = f.parent end return 2 end
local function zone(f)
  local cl, q = nil, f.parent
  while q do
    if q.coupe then local a, b, c, d = rect(q) if a then cl = cl and { math.max(cl[1], a), math.max(cl[2], b), math.min(cl[3], c), math.min(cl[4], d) } or { a, b, c, d } end end
    q = q.parent
  end
  return cl
end
local function produit(a, b) if not a then return b or { 1, 1, 1, 1 } elseif not b then return a end return { a[1] * b[1], a[2] * b[2], a[3] * b[3], (a[4] or 1) * (b[4] or 1) } end
local function pente(d) return d and { d[1], { d[2][1], d[2][2], d[2][3], d[2][4] or 1 }, { d[3][1], d[3][2], d[3][3], d[3][4] or 1 } } or nil end
local function secondes(v) return v >= 10 and ("%d"):format(v) or ("%.1f"):format(math.max(0, v)) end
function RENDU()
  local out = {}
  MEMO = {}
  for i, f in ipairs(CADRES) do
    local a, vu, p = 1, not f._masque and f.couche ~= "HIGHLIGHT", f
    local libre = false
    while p and vu do if not libre then a = a * p.alpha end libre = libre or p._libre vu = p.shown p = p.parent end
    if vu and a > .004 then
      local region = REGION[f.genre]
      local prof = M.GetFrameLevel(region and f.parent or f)
      if f.genre == "PlayerModel" and f.unite3d then f.texture = "MODELE" end
      local z = strate(f) * 1e7 + prof * 1e4 + (CO[f.couche] or (f.genre == "StatusBar" and 1.5 or f.genre == "PlayerModel" and 1 or not region and -.4 or 0)) * 2e3 + (f.sous or 0) * 100 + i / 1000
      local l, b, r, t = rect(f)
      local ligne
      if f.genre == "Ligne" and f.a and f.z then
        local function bout(q) local x0, y0, x1, y1 = rect(q[1] or f.parent) if not x0 then return end local e, n = ech(f), q[4] or "CENTER" return (n:find("LEFT") and x0 or n:find("RIGHT") and x1 or (x0 + x1) / 2) + (q[2] or 0) * e, (n:find("TOP") and y1 or n:find("BOTTOM") and y0 or (y0 + y1) / 2) + (q[3] or 0) * e end
        local x0, y0 = bout(f.a) local x1, y1 = bout(f.z)
        if x0 and x1 then ligne = { x0, y0, x1, y1 } l, b, r, t = 0, 0, 1, 1 end
      end
      if f.genre == "Texture" and f.parent and f.parent.pouce == f then
        local s = f.parent local a1, b1, c1, d1 = rect(s)
        if a1 and s.maxi then local x = a1 + (c1 - a1) * (s.valeur - s.mini) / (s.maxi - s.mini) l, b, r, t = x - 8, (b1 + d1) / 2 - 8, x + 8, (b1 + d1) / 2 + 8 end
      end
      if l then
        local o = { cl = zone(f), unique = f.unique, ombre = f.ombre or 1, z = z, l = l, b = b, r = r, t = t, a = a, e = ech(f), melange = f.melange, degrade = pente(f.degrade), rotation = f.rotation, tc = f.tc, quart = f.quart }
        local ms = f.masques
        if f.genre == "Texte" then
          o.genre, o.texte, o.c, o.taille, o.align, o.inter, o.police, o.contour = "texte", tostring(f.texte), f.couleur, f.taille, f.align, f.interligne or 0, f.police, f.contour
          if FILM and f.lien and f.lien.t0 then o.texte = secondes((DUREES[f.lien.quoi] or 8) - (T - f.lien.t0)) end
        elseif f.genre == "PlayerModel" and f.unite3d then
          o.genre, o.c, o.dist, o.angle = "image", f.teinte or { 1, 1, 1 }, f.dist3d, f.angle3d
          o.image = ((f.zoom3d or 0) > .5 or t - b < 160) and "VISAGE" or f.unite3d == "player" and "MODELE:joueur" or f.unite3d:find("^bete") and "MODELE:bete" or "MODELE:pnj"
        elseif f.genre == "Texture" and (f.aplat or f.texture) then
          o.fade = f.fade o.genre, o.image, o.c = f.aplat and "aplat" or "image", f.texture, produit(f.aplat, f.teinte)
        elseif f.genre == "StatusBar" and f.barre then
          -- Le remplissage : la barre teint son image, coupée à sa valeur.
          local x = f.tex or {}
          local v = part(f)
          o.genre, o.c, o.a, ms = "aplat", produit(f.barre, x.teinte), a * (x.alpha or 1), x.masques
          o.melange, o.degrade = x.melange, pente(x.degrade)
          if type(f.imgBarre) == "string" and not f.imgBarre:find("WHITE8X8") then o.genre, o.image, o.plein = "image", f.imgBarre, { l, b, r, t } end
          if f.orientation == "VERTICAL" then o.t = b + (t - b) * v elseif f.inverse then o.l = r - (r - l) * v else o.r = l + (r - l) * v end
          if x.shown == false or v <= 0 then o = nil end
        elseif ligne then o.genre, o.c, o.ligne, o.epais = "ligne", produit(f.aplat, f.teinte), ligne, (f.epais or 1) * ech(f)
        else o = nil end
        if o and ms then o.m = {} for _, m in ipairs(ms) do if m.shown then local a1, b1, c1, d1 = rect(m) if a1 then o.m[#o.m + 1] = { tostring(m.texture), a1, b1, c1, d1, m.rotation or 0 } end end end end
        if o then out[#out + 1] = o end
      end
    end
  end
  MEMO = nil
  table.sort(out, function(x, y) return x.z < y.z end)
  return out
end

-- Tournage (FILM = true) : la souris glisse, survole et clique vraiment, les barres rejoignent leur valeur en douceur.
FILM = false
local trajet, survole = nil, nil
function GLISSE(x, y, s) trajet = { SOURIS[1], SOURIS[2], x, y, 0, math.max(.01, s or .5) } end
local ACTIF = { Button = true, CheckButton = true, EditBox = true, Slider = true, ItemButton = true }
-- Un point d'un cadre est-il montré, ou coupé par la liste qui le contient ?
function MONTRE(f, x, y) MEMO = {} local c = zone(f) MEMO = nil return not (c and (x < c[1] or x > c[3] or y < c[2] or y > c[4])) end
-- Le cadre sous la souris, comme le choisit le jeu : le plus haut qui accepte la souris.
function DESSOUS(molette)
  local x, y, haut, mieux = SOURIS[1], SOURIS[2], -1, nil
  MEMO = {}
  for i, f in ipairs(CADRES) do
    local s = f.scripts
    if not REGION[f.genre] and f.souris ~= false and (molette and s.OnMouseWheel or not molette and (ACTIF[f.genre] or f.souris or s.OnEnter)) and VISIBLE(f) then
      local l, b, r, t = rect(f)
      if l and x >= l and x <= r and y >= b and y <= t then
        local c = zone(f)
        local z = strate(f) * 1e7 + f:GetFrameLevel() * 1e4 + i / 1000
        if z > haut and not (c and (x < c[1] or x > c[3] or y < c[2] or y > c[4])) then haut, mieux = z, f end
      end
    end
  end
  MEMO = nil
  return mieux
end
local function joue(f, k, ...) if f and f.scripts[k] then f.scripts[k](f, ...) end end
function PASFILM(dt)
  if trajet then
    local g = trajet g[5] = math.min(1, g[5] + dt / g[6])
    local v = g[5] v = v * v * v * (v * (v * 6 - 15) + 10)
    SOURIS = { g[1] + (g[3] - g[1]) * v, g[2] + (g[4] - g[2]) * v }
    if g[5] >= 1 then trajet = nil end
  end
  local d = DESSOUS()
  if d ~= survole then local a = survole survole = d if a then joue(a, "OnLeave") end joue(d, "OnEnter") end
  for _, f in ipairs(CADRES) do
    if f.vise_ then
      f.valeur = f.valeur + (f.vise_ - f.valeur) * (1 - math.exp(-dt * 12))
      if math.abs(f.valeur - f.vise_) < 1e-3 * math.max(1, math.abs(f.vise_)) then f.valeur, f.vise_ = f.vise_, nil end
    end
  end
end
function APPUIE(b) CLICVU = T joue(survole, "OnMouseDown", b or "LeftButton") end
function RELACHE(b)
  local f = survole
  if not f then return end
  joue(f, "OnMouseUp", b or "LeftButton") joue(f, "OnClick", b or "LeftButton") joue(f, "PostClick", b or "LeftButton")
end
function CLIQUE(b) APPUIE(b) AVANCEFILM(.08) RELACHE(b) end
function MOLETTE(n) local f = DESSOUS(true) joue(f, "OnMouseWheel", n) end
StaticPopup_Hide = StaticPopup_Hide or function() end
