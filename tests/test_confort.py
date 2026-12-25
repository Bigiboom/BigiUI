# Confort : ajout à la roue, objets du décor, dégâts à venir, rangs, vols. Même usage que test_addon.py, dont il reprend l'amorce.
import pathlib
# Ce que le module « objets » et les vols cherchent au chargement.
AVANT = '''rt.execute("""
CHAT = {} CVARS.SoftTargetInteract, CVARS.SoftTargetInteractRange, CVARS.nameplateGameObjectMaxDistance, CVARS.SoftTargetIconGameObject = "1", "10", "30", "0"
OBJET, CURSEUR_OBJET, LIEES, BULLES, SORTS_SUS = nil, nil, {}, {}, {}
function UnitIsGameObject(u) return OBJET ~= nil and (u == "softinteract" or u == "nameplate9") end
function UnitIsInInteractRange() return PRES or false end
function SetUnitCursorTexture(t, u) t.texture = CURSEUR_OBJET return CURSEUR_OBJET ~= nil end
C_QuestLog.UnitIsRelatedToActiveQuest = function(u) return LIEES[u] or false end
C_TooltipInfo = C_TooltipInfo or {} C_TooltipInfo.GetUnit = function(u) return { lines = BULLES[u] or {} } end
C_SpellBook.IsSpellKnown = function(id) return SORTS_SUS[id] or false end
C_Item.GetItemSpell = function(id) if id % 2 == 0 then return "Effet", id end end
C_Item.PickupItem = function(id) CURSEUR = { "item", id } end
bit = bit or { band = function(a, b) return math.floor(a / b) % 2 == 1 and b or 0 end }
function GetSpellBonusDamage() return PUISSANCE or 0 end
C_Spell.GetSpellDescription = function(id) return DESCRIPTIONS and DESCRIPTIONS[id] or "" end
local nom = C_Spell.GetSpellName C_Spell.GetSpellName = function(id) return NOMS_SORTS and NOMS_SORTS[id] or nom(id) end
C_Spell.GetSpellSubtext = function(id) return RANGS and RANGS[id] end
C_Spell.PickupSpell = function(id) CURSEUR = { "spell", id } end
-- Un monde plat de mille mètres, une caméra et le repère du jeu à l'écran.
WorldFrame = WorldFrame or CreateFrame("Frame", "WorldFrame")
MOI_, VUE_ = { 500, 500 }, { lacet = .4, incl = .5, zoom = 15 }
function UnitPosition() return MOI_[1], MOI_[2], 0, 1 end function GetPlayerFacing() return MOI_.face or .4 end function GetCameraZoom() return VUE_.zoom end
function IsIndoors() return false end function IsSwimming() return false end function IsInInstance() return false end function UnitRace() return "Orc", "Orc" end
function CreateVector2D(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
C_Map.GetBestMapForUnit = function() return 10 end C_Map.CanSetUserWaypointOnMap = function() return true end
C_Map.GetWorldPosFromMapPos = function(_, v) return 1, CreateVector2D(1000 - v.y * 1000, 1000 - v.x * 1000) end
C_Map.GetMapPosFromWorldPos = function(_, v, m) return m, CreateVector2D((1000 - v.y) / 1000, (1000 - v.x) / 1000) end
C_Map.HasUserWaypoint = function() return REPERE ~= nil end C_Map.GetUserWaypoint = function() return REPERE end
C_Map.SetUserWaypoint = function(p) REPERE = p EV("USER_WAYPOINT_UPDATED") end C_Map.ClearUserWaypoint = function() REPERE, SUIVI = nil, SUIVI ~= true and SUIVI or nil EV("USER_WAYPOINT_UPDATED") end
C_SuperTrack.SetSuperTrackedUserWaypoint = function(v) SUIVI = v or nil EV("SUPER_TRACKING_CHANGED") end C_SuperTrack.IsSuperTrackingUserWaypoint = function() return SUIVI == true end
C_SuperTrack.SetSuperTrackedQuestID = function(q) SUIVI = q ~= 0 and q or nil EV("SUPER_TRACKING_CHANGED") end C_SuperTrack.GetSuperTrackedQuestID = function() return SUIVI ~= true and SUIVI or 0 end
C_Navigation = { GetFrame = function() return NAVIG end, WasClampedToScreen = function() return BORNE or false end, GetDistance = function() return REPERE and math.sqrt((1000 - REPERE.position.y * 1000 - MOI_[1]) ^ 2 + (1000 - REPERE.position.x * 1000 - MOI_[2]) ^ 2) or 0 end }
NAVIG = { GetEffectiveScale = function() return UIParent:GetEffectiveScale() end, GetCenter = function()
  local P = NS.Projection local x, y = 1000 - REPERE.position.y * 1000, 1000 - REPERE.position.x * 1000
  P.prepare(VUE_.lacet, VUE_.incl, VUE_.zoom, UIParent:GetWidth(), UIParent:GetHeight(), 1.85) return P.projette(x - MOI_[1], y - MOI_[2], 0) end }
""")
'''
amorce = (pathlib.Path(__file__).resolve().parent / "test_addon.py").read_text(encoding="utf-8").split("# --- fin de l'amorce")[0]
exec(amorce.replace("toc = [", AVANT + "toc = [", 1))
rt.execute("""if NS.fenetre then NS.fenetre:Hide() end
DANS = function(id) for _, g in ipairs(NS.roueContenu) do for _, s in ipairs(g.l) do local _, i = GetActionInfo(s) if i == id then return s end end end end
TOUCHE = function() local b = _G[TOUCHES[NS.db.roue]] b.scripts.OnClick(b, 'LeftButton', true) end
VUE = function(f) while f do if not f.shown then return false end f = f.parent end return true end""")

ok("discussion : une famille de polices couvre les autres écritures et garde la couleur", """local m, pose CreateFontFamily = function(n, x) m = x return { SetTextColor = function() end } end
  local o = { SetFont = function() end, GetTextColor = function() return .2, .4, .6, 1 end, SetFontObject = function(_, f) pose = f end, SetTextColor = function(s, r) s.r = r end }
  NS.Lettres(o, 14.25, '') CreateFontFamily = nil local a = {} for _, x in ipairs(m or {}) do if x.height ~= 14.25 or not x.file:find('ttf') and not x.file:find('TTF') then return x.file end a[x.alphabet] = true end
  return pose ~= nil and o.r == .2 and #m == 5 and a.roman and a.russian and a.korean and a.simplifiedchinese and a.traditionalchinese or 'incomplet'""")
# --- La roue
rt.execute("NS.fenetres.grimoire.temoin:Show() AVANCE(1.5) L = nil for _, r in ipairs(NS.fenetres.grimoire.sorts.rangs) do if r.donnee and not r.donnee.passif and not r.donnee.futur and not r.donnee.menu and not NS.RoueOu('spell', r.donnee.id) then L = L or r end end C_SpellBook.PickupSpellBookItem = function(i) CURSEUR = { 'spell', L.donnee.id } end")
ok("roue : la touche sur un sort survolé l'ajoute", "if not L then return 'aucun sort libre' end L.scripts.OnEnter(L) BIGILUAPrise.scripts.OnEnter(BIGILUAPrise) local a = TOUCHES[NS.db.roue] TOUCHE() local s = DANS(L.donnee.id) return a == 'BIGILUARoueAjout' and s ~= nil and CURSEUR == nil or tostring(a) .. ' ' .. tostring(s)")
if len(sys.argv) > 3: image("roue-ajout")
ok("roue : la même touche le retire", "TOUCHE() return DANS(L.donnee.id) == nil and CURSEUR == nil")
ok("roue : hors du sort, la touche ouvre de nouveau la roue", "NS.LachePrise() L.scripts.OnLeave(L) return NS.roueSurvol == nil and TOUCHES[NS.db.roue] == 'BIGILUARoue' or tostring(TOUCHES[NS.db.roue])")
ok("roue : le combat commence sur un sort survolé, la touche ouvre la roue", "L.scripts.OnEnter(L) BIGILUAPrise.scripts.OnEnter(BIGILUAPrise) EV('PLAYER_REGEN_DISABLED') local a = TOUCHES[NS.db.roue] COMBAT = true EV('PLAYER_REGEN_DISABLED') COMBAT = false EV('PLAYER_REGEN_ENABLED') NS.LachePrise() NS.RoueSurvol(nil) NS.fenetres.grimoire.temoin:Hide() AVANCE(1) return a == 'BIGILUARoue' or tostring(a)")
ok("roue : la cible de dépôt suit la souris", """local c = NS.roueCible if c.shown then return 'visible au repos' end CURSEUR = { 'spell', 7777 } EV('CURSOR_CHANGED') local a = c.shown AVANCE(.5) c.scripts.OnReceiveDrag(c) local s = DANS(7777) EV('CURSOR_CHANGED') local b = c.shown
  if s then ACTIONS[s] = nil NS.RoueRemplit() end return a and s ~= nil and not b or tostring(a) .. tostring(s) .. tostring(b)""")
ok("roue : une pièce d'équipement tenue ne fait rien apparaître", "CURSEUR = { 'item', 11 } EV('CURSOR_CHANGED') local a = NS.roueCible.shown CURSEUR = { 'item', 12 } EV('CURSOR_CHANGED') local b = NS.roueCible.shown CURSEUR = nil EV('CURSOR_CHANGED') return not a and b and not NS.roueCible.shown")

# --- Objets du décor
ok("objets : réglages du jeu posés, originaux gardés", "return CVARS.SoftTargetInteract == '3' and BIGILUA_DB.interaction.SoftTargetInteract == '1' and BIGILUA_DB.interaction.nameplateGameObjectMaxDistance == '30' or tostring(CVARS.SoftTargetInteract)")
ok("objets : un objet de quête s'allume, vif à portée", "OBJET, CURSEUR_OBJET, PRES = true, [[Interface\\\\Cursor\\\\QuestInteract]], false EV('PLAYER_SOFT_INTERACT_CHANGED') AVANCE(.8) local a, v = NS.aura.shown and NS.aura.o, NS.aura.vif PRES = true AVANCE(1) return a > .9 and v < .1 and NS.aura.vif > .9 or tostring(a) .. ' ' .. v .. ' ' .. NS.aura.vif")
ok("objets : l'aura s'éteint avec l'objet", "OBJET = nil EV('PLAYER_SOFT_INTERACT_CHANGED') AVANCE(1) return not NS.aura.shown")
ok("objets : un filon sans le métier reste éteint, avec il s'allume", "OBJET, CURSEUR_OBJET = true, [[Interface\\\\Cursor\\\\UnableMine]] EV('PLAYER_SOFT_INTERACT_CHANGED') AVANCE(.5) local a = NS.aura.shown SORTS_SUS[2580] = true EV('PLAYER_SOFT_INTERACT_CHANGED') AVANCE(.5) local b, r = NS.aura.shown, NS.aura.refus return not a and b and r == true")
ok("objets : une boîte aux lettres reste éteinte", "CURSEUR_OBJET = [[Interface\\\\Cursor\\\\Mail]] LIEES.softinteract = true EV('PLAYER_SOFT_INTERACT_CHANGED') AVANCE(1) LIEES.softinteract = nil return not NS.aura.shown")
ok("objets : l'option coupe les objets de quête", "NS.db.objetsQuete = false CURSEUR_OBJET = [[Interface\\\\Cursor\\\\Quest]] EV('PLAYER_SOFT_INTERACT_CHANGED') AVANCE(1) local a = NS.aura.shown NS.db.objetsQuete = true OBJET = nil EV('PLAYER_SOFT_INTERACT_CHANGED') AVANCE(1) return not a")
ok("quête : avancement lu dans l'infobulle, objectif fini ignoré", """local T = Enum.TooltipDataLineType LIEES.nameplate1 = true BULLES.nameplate1 = { { type = T.QuestTitle, leftText = 'La meute' }, { type = T.QuestObjective, leftText = 'Loup tué : 3/8' } } local a, n = NS.QueteUnite('nameplate1')
  BULLES.nameplate1[2].leftText = 'Loup tué : 8/8' local b = NS.QueteUnite('nameplate1') COMBAT = true BULLES.nameplate1[2].leftText = secret('Loup tué : 3/8') local c = NS.QueteUnite('nameplate1') LIEES.nameplate1 = secret(true) local d = NS.QueteUnite('nameplate1') COMBAT = false return a and n == '3/8' and b == false and c == true and d == false or tostring(a) .. tostring(n) .. tostring(b) .. tostring(c) .. tostring(d)""")
ok("quête : le repère se pose à gauche du monstre et suit le compte", """local T = Enum.TooltipDataLineType LIEES.nameplate1 = true BULLES.nameplate1 = { { type = T.QuestObjective, leftText = 'Loup tué : 3/8' } } EV('NAME_PLATE_UNIT_ADDED', 'nameplate1') local c = NS.plaquesActives.nameplate1 local a = c.quete.shown and c.quete.t.texte
  BULLES.nameplate1[1].leftText = 'Loup tué : 4/8' EV('QUEST_LOG_UPDATE') AVANCE(1) local b = c.quete.t.texte LIEES.nameplate1 = nil EV('QUEST_LOG_UPDATE') AVANCE(1) return a == '3/8' and b == '4/8' and not c.quete.shown or tostring(a) .. tostring(b)""")

# --- Dégâts à venir
rt.execute("""DESCRIPTIONS = { [172] = "Corrompt la cible et lui inflige 40 points de dégâts d'Ombre en 12 sec.", [133] = "Projette une boule ardente qui inflige 14 à 22 points de dégâts de Feu et 2 points de dégâts de Feu supplémentaires en 4 sec.", [18265] = "Transfère 11\\194\\160points de vie de la cible vers le lanceur ou la lanceuse toutes les 3\\194\\160s. Dure 30 sec.",
  [10894] = "Un mot des ténèbres qui inflige 1\\226\\128\\175132 points de dégâts d'Ombre en 18 sec.", [980] = "Afflige la cible d’une plaie d’agonie qui lui inflige 72\\194\\160points de dégâts d’ombre en 24 sec.",
  [1079] = "Coup de grâce qui inflige des dégâts sur la durée.\\n 1\\194\\160point\\194\\160: 57\\194\\160points de dégâts en 12 sec.\\n 2\\194\\160points\\194\\160: 90\\194\\160points de dégâts en 12 sec.\\n 3\\194\\160points\\194\\160: 123\\194\\160points de dégâts en 12 sec." }
NOMS_SORTS = { [172] = "Corruption", [133] = "Boule de feu", [980] = "Plaie d'agonie", [348] = "Immolation", [15407] = "Fouet mental" }
LANCE_SORT = function(id) EV('UNIT_SPELLCAST_SENT', 'player', UnitName('target'), 'g' .. id, id) EV('UNIT_SPELLCAST_SUCCEEDED', 'player', 'g' .. id, id) end
LIT = function(id, p) local v, d, c = NS.LitDuree(id, p) return tostring(v) .. '/' .. tostring(d) .. '/' .. tostring(c) end""")
ok("dégâts : montants et durées lus dans les descriptions", "local l = { LIT(172), LIT(133), LIT(18265), LIT(10894), LIT(1079, 2), LIT(116) } local s = table.concat(l, ' ') return s == '40/12/4 2/4/2 110/30/10 1132/18/6 90/12/6 nil/nil/nil' or s")
ok("dégâts : la puissance des sorts s'ajoute si le texte l'ignore, jamais deux fois", "PUISSANCE = 100 local a = NS.LitDuree(172) DESCRIPTIONS[172] = DESCRIPTIONS[172]:gsub('40', '120') local b = NS.LitDuree(172) DESCRIPTIONS[172] = DESCRIPTIONS[172]:gsub('120', '40') PUISSANCE = 0 return math.abs(a - 120) < .01 and b == 120 or a .. ' ' .. b")
ok("dégâts : description absente, la table du jeu suffit", "return LIT(589) == '30/18/6' or LIT(589)")
ok("dégâts : la part à venir se retire au bout de la vie, coup après coup", """CIBLE = true EV('PLAYER_TARGET_CHANGED') LANCE_SORT(172) AVANCE(.2) local a = NS.DegatsAVenir('target') AVANCE(3) local b = NS.DegatsAVenir('target') AVANCE(6) local c = NS.DegatsAVenir('target') AVANCE(4) local d = NS.DegatsAVenir('target') return a == 40 and b == 30 and c == 10 and d == 0 or a .. ' ' .. b .. ' ' .. c .. ' ' .. d""")
ok("dégâts : deux effets s'additionnent, le même relancé remplace", "LANCE_SORT(172) LANCE_SORT(980) AVANCE(.2) local a = NS.DegatsAVenir('target') LANCE_SORT(172) local b = NS.DegatsAVenir('target') return a == 112 and b == 112 or a .. ' ' .. b")
ok("dégâts : Plaie d'agonie frappe plus fort à la fin", "AVANCE(12.5) local a = NS.DegatsAVenir('target') return a == 48 or a")
ok("dégâts : changer de cible n'emporte pas les effets", "local g = UnitGUID UnitGUID = function(u) return u == 'target' and 'Creature-2' or g(u) end EV('PLAYER_TARGET_CHANGED') local a = NS.DegatsAVenir('target') UnitGUID = g EV('PLAYER_TARGET_CHANGED') return a == 0 and NS.DegatsAVenir('target') > 0")
ok("dégâts : identifiant caché, rien ne plante et la cible reste suivie", "AVANCE(30) COMBAT = true local g = UnitGUID UnitGUID = function(u) return secret('x') end LANCE_SORT(172) AVANCE(.3) local a = NS.DegatsAVenir('target') EV('PLAYER_TARGET_CHANGED') local b = NS.DegatsAVenir('target') UnitGUID = g COMBAT = false return a == 40 and b == 0 or a .. ' ' .. b")
ok("dégâts : un sort résisté est oublié", "LANCE_SORT(172) EV('UNIT_COMBAT', 'target', 'RESIST', '', 0, 32) return NS.DegatsAVenir('target') == 0")
ok("dégâts : une canalisation arrêtée ne promet plus rien", "LANCE_SORT(15407) local a = NS.DegatsAVenir('target') EV('UNIT_SPELLCAST_CHANNEL_STOP', 'player') return a == 63 and NS.DegatsAVenir('target') == 0 or a")
ok("dégâts : le dessin reçoit la vie cachée sans la lire", "LANCE_SORT(172) AVANCE(.3) local n = 0 for _, f in ipairs(CADRES) do if f.genre == 'StatusBar' and f.inverse and VUE(f) and f.valeur == 40 then n = n + 1 end end return n >= 1 or 'aucune barre'")
ok("dégâts : un sort au survol n'est pas attribué à la cible", "AVANCE(30) EV('UNIT_SPELLCAST_SENT', 'player', 'Ours lointain', 'z1', 172) EV('UNIT_SPELLCAST_SUCCEEDED', 'player', 'z1', 172) return NS.DegatsAVenir('target') == 0 or NS.DegatsAVenir('target')")
ok("dégâts : en raid, l'échec d'un autre joueur n'efface rien", "local r = IsInRaid IsInRaid = function() return true end LANCE_SORT(172) EV('UNIT_COMBAT', 'target', 'RESIST', '', 0, 32) IsInRaid = r return NS.DegatsAVenir('target') > 0")
ok("dégâts : une barre de nom reprise par un autre ennemi repart sans marque", """AVANCE(30) EV('NAME_PLATE_UNIT_ADDED', 'nameplate1') local c = NS.plaquesActives.nameplate1 c.repere = c.repere or NS.Repere(c.vie, 100, 10) c.repere.Met('nameplate1', 40) local a = c.repere.cache.shown
  EV('NAME_PLATE_UNIT_REMOVED', 'nameplate1') EV('NAME_PLATE_UNIT_ADDED', 'nameplate1') return a and not NS.plaquesActives.nameplate1.repere.cache.shown""")

# --- Petites aides
ok("rangs : le nouveau rang remplace le précédent, un vieux rang gardé reste", """AVANCE(30) NOMS_SORTS[501], NOMS_SORTS[502], NOMS_SORTS[503] = 'Soin', 'Soin', 'Soin' RANGS = { [501] = 'Rang 1', [502] = 'Rang\\194\\1602', [503] = 'Rang 3' } local x, y = ACTIONS[145], ACTIONS[146] ACTIONS[145], ACTIONS[146] = { 'spell', 501 }, { 'spell', 502 }
  EV('LEARNED_SPELL_IN_SKILL_LINE', 503, 1, false) AVANCE(1.5) local a, b = ACTIONS[145][2], ACTIONS[146][2] ACTIONS[145], ACTIONS[146] = x, y return a == 501 and b == 503 and CURSEUR == nil or a .. ' ' .. b""")
ok("rangs : appris en combat, posé à la fin", """RANGS[504] = 'Rang 4' NOMS_SORTS[504] = 'Soin' local y = ACTIONS[146] ACTIONS[146] = { 'spell', 503 } COMBAT = true EV('LEARNED_SPELL_IN_SKILL_LINE', 504, 1, false) AVANCE(1.5) local a = ACTIONS[146][2] COMBAT = false EV('PLAYER_REGEN_ENABLED') AVANCE(1.5) local b = ACTIONS[146][2] ACTIONS[146] = y return a == 503 and b == 504 or a .. ' ' .. b""")
ok("vols : durée apprise au premier trajet, compte à rebours au suivant", """local t, n, k = TaxiNodeGetType, TaxiNodeName, NumTaxiNodes NumTaxiNodes = function() return 2 end TaxiNodeGetType = function(i) return i == 1 and 'CURRENT' or 'REACHABLE' end TaxiNodeName = function(i) return i == 1 and 'Fossoyeuse, Tirisfal' or 'Tarides, Plaines' end
  TakeTaxiNode(2) VOL = 'vol' AVANCE(1) local x = NS.trajet.shown AVANCE(60) VOL = nil AVANCE(1) local d = BIGILUA_DB.vols['Fossoyeuse, Tirisfal|Tarides, Plaines'] local y = NS.trajet.shown TakeTaxiNode(2) VOL = 'vol' AVANCE(21) local s = NS.trajet.temps.texte
  VOL = nil AVANCE(1) TaxiNodeGetType, TaxiNodeName, NumTaxiNodes = t, n, k return x and not y and d and d > 55 and d < 65 and s:find('^0:[34]') ~= nil or tostring(x) .. tostring(y) .. ' ' .. tostring(d) .. ' ' .. tostring(s)""")
ok("déconnexion en combat : un réglage refusé par le jeu est gardé pour la prochaine fois", "local s = C_CVar.SetCVar C_CVar.SetCVar = function() end EV('PLAYER_LOGOUT') C_CVar.SetCVar = s return BIGILUA_DB.interaction and BIGILUA_DB.interaction.SoftTargetInteract == '1'")
# --- Traînée
rt.execute("""BUT = { 700, 640 } C_QuestLog.GetNumQuestWatches = function() return 1 end C_QuestLog.GetQuestIDForQuestWatchIndex = function() return 77 end C_QuestLog.GetLogIndexForQuestID = function(q) return (q == 77 or q == 78) and 1 or nil end
C_QuestLog.GetDistanceSqToQuest = function() return 60000, true end C_QuestLog.GetQuestTagInfo = function() end C_QuestLog.IsComplete = function() return false end
C_QuestLog.GetQuestsOnMap = function() return { { questID = 77, x = (1000 - BUT[2]) / 1000, y = (1000 - BUT[1]) / 1000 }, { questID = 78, x = .8, y = .5 } } end
BigiUI.Trace("bigitools") SUIVI, REPERE = nil, nil OUBLIEE = function() local n = 0 for _, t in ipairs({ NS.trainee:GetRegions() }) do if t.shown and (t.texture or ""):find("point") then n = n + 1 end end return n end""")
ok("ligne : son repère se pose devant la caméra, la vue est retrouvée", "AVANCE(3) local b, v, n, e = NS.traineeEtat() if not REPERE then return 'pas de repère' end local x, y = 1000 - REPERE.position.y * 1000, 1000 - REPERE.position.x * 1000 local d, a = math.sqrt((x - 500) ^ 2 + (y - 500) ^ 2), math.atan2(y - 500, x - 500) return d > 18 and d < 49 and math.abs(a - .4) < .05 and v.sur and math.abs(v.incl - .5) < .01 and math.abs(v.ecart) < .01 and n > 3 or d .. ' ' .. a .. ' ' .. tostring(v.incl) .. ' ' .. v.ecart .. ' ' .. n")
ok("ligne : elle part du personnage et va jusqu'au but, dans l'ordre", "local b, v, n, p, k = NS.traineeEtat() local ok = true for i = 2, k do ok = ok and p[i][4] > p[i - 1][4] end return ok and p[1][1] == 500 and p[1][2] == 500 and p[k][4] > 40 and p[k][4] <= 45.1 or k .. ' ' .. p[k][4]")
ok("ligne : relief connu, elle va jusqu'au bout du chemin", "BigiToolsNav = { ground = function(_, x, y) return 10 end } AVANCE(1) local b, _, n, p, k = NS.traineeEtat() local d = math.sqrt(200 ^ 2 + 140 ^ 2) local a = p[k][4] BigiToolsNav = nil AVANCE(1) return math.abs(a - d) < 2 or a .. ' ' .. d")
# Vraies mesures du jeu : les dix repères d'une même vue doivent donner la même caméra.
RELEVE = [l.split(";") for l in (pathlib.Path(__file__).resolve().parent / "releve_camera.txt").read_text(encoding="utf-8").splitlines()[1:]]
ok("caméra : relevé en jeu, une seule vue par série à un demi-degré près", "local P, pire, s = NS.Projection, 0, {} for _, r in ipairs({ " + ", ".join("{ %s }" % ", ".join(r) for r in RELEVE) + """ }) do
  local k = P.focale(1080) local l, i = P.resout(r[4], r[5], 0, (r[6] - 960) / k, (r[7] - 540) / k, r[2], 2.85) if r[4] ^ 2 + r[5] ^ 2 > 150 then
    if not i then return 'sans solution' end local v = s[r[1]] or { l, i } s[r[1]] = v pire = math.max(pire, math.abs(l - v[1]), math.abs(i - v[2])) end end return math.deg(pire) < .5 or math.deg(pire)""")
ok("feu follet : il va jusqu'au but, s'éteint, puis repart du personnage", """AVANCE(1) local avant, tours, haut, bas, ordre = nil, 0, 0, 999, true for _ = 1, 260 do AVANCE(1 / 15) local _, _, _, p, k, q = NS.traineeEtat() if q.reste and q.d then
  if avant and q.d < avant - 5 then tours = tours + 1 ordre = ordre and avant > p[k][4] - 2 and q.d < 5 end haut, bas, avant = math.max(haut, q.d), math.min(bas, q.d), q.d end end return tours >= 2 and ordre and haut > 40 and bas < 3 or tours .. ' ' .. haut .. ' ' .. bas .. ' ' .. tostring(ordre)""")
ok("feu follet : éteint dans les réglages, la ligne reste", "NS.db.traineeFollet = false AVANCE(.3) local _, _, n, _, _, q = NS.traineeEtat() local r = n > 0 and not q.coeur.shown and not q.halo.shown NS.db.traineeFollet = true return r")
ok("relief : un pont est suivi, une cime au-dessus du chemin ne l'est pas", "local t0 = NS.terrain local function essai(t, g) NS.terrain = function(_, x) return t(x) end BigiToolsNav = { ground = function(_, x) return g(x) end } local p = {} for i = 1, 60 do p[i] = { i, 0, 0, i } end NS.poseTrace(1, p, 60) return p end local pont = essai(function(x) return x > 20 and x < 40 and 0 or 10 end, function(x) return 10 end) local cime = essai(function(x) return 10 end, function(x) return x > 20 and x < 40 and 30 or 10 end) NS.terrain, BigiToolsNav = t0, nil for i = 1, 60 do if math.abs(pont[i][3] - 10) > .01 or math.abs(cime[i][3] - 10) > .01 then return i .. ' ' .. pont[i][3] .. ' ' .. cime[i][3] end end return true")
ok("relief : sans cartes de hauteurs, les marches de deux mètres sont adoucies", "BigiToolsNav = { ground = function(_, x) return math.floor(x / 8) * 2 end } local p = {} for i = 1, 60 do p[i] = { i, 0, 0, i } end local r = NS.poseTrace(1, p, 60) BigiToolsNav = nil local m = 0 for i = 2, 60 do m = math.max(m, math.abs(p[i][3] - p[i - 1][3])) end return r and m < .6 or tostring(m)")
if len(sys.argv) > 3: image("trainee")
ok("ligne : la vue tournée au clic gauche est mesurée aussi", "VUE_.lacet, VUE_.incl = .75, .8 AVANCE(.8) local _, v, n = NS.traineeEtat() VUE_.lacet, VUE_.incl = .4, .5 AVANCE(.8) return math.abs(v.sur and 0 or 1) < .1 and n > 3 or n")
ok("ligne : la mesure suit la vue", "VUE_.lacet, VUE_.incl = .75, .8 AVANCE(1) local _, v = NS.traineeEtat() local a, i = v.ecart, v.incl VUE_.lacet, VUE_.incl = .4, .5 AVANCE(1) return math.abs(a - .35) < .01 and math.abs(i - .8) < .01 or a .. ' ' .. i")
ok("ligne : repère hors de l'écran au clic droit, elle reste allumée", "BORNE = true local m = IsMouselooking IsMouselooking = function() return true end local pire = 99 for _ = 1, 15 do AVANCE(.1) local _, v, n = NS.traineeEtat() pire = math.min(pire, n) if math.abs(v.ecart) > .01 then pire = -1 end end IsMouselooking = m BORNE = false AVANCE(1.5) return pire > 0 or pire")
ok("ligne : vue inconnue trop longtemps au clic gauche, elle s'efface, puis revient", "BORNE = true local m = IsMouseButtonDown IsMouseButtonDown = function(b) return b == 'LeftButton' end NS.vueMonde.prise = true AVANCE(5) local _, _, n = NS.traineeEtat() IsMouseButtonDown = m NS.vueMonde.prise = false BORNE = false AVANCE(2.5) local _, w, k = NS.traineeEtat() return n == 0 and w.sur and k > 3 or n .. ' ' .. k")
ok("ligne : but dans le dos, la vue reste connue", "local m = IsMouselooking IsMouselooking = function() return true end VUE_.lacet, MOI_.face = 3.6, 3.6 AVANCE(2.5) IsMouselooking = m AVANCE(1) local _, v, n = NS.traineeEtat() local r = v.sur and math.abs(v.incl - .5) < .01 and n > 0 IsMouselooking = function() return true end VUE_.lacet, MOI_.face = .4, .4 AVANCE(2.5) IsMouselooking = m AVANCE(1) return r or tostring(v.sur) .. ' ' .. n")
ok("ligne : caméra à la verticale, la vue est retrouvée", "VUE_.incl, VUE_.zoom = 1.3, 25 NS.vueMonde.mesuree = nil AVANCE(6) local _, v, n = NS.traineeEtat() VUE_.incl, VUE_.zoom = .5, 15 AVANCE(4) local _, w = NS.traineeEtat() return math.abs(v.incl) > 0 and math.abs(w.incl - .5) < .02 and w.sur and n > 2 or v.incl .. ' ' .. w.incl")
ok("ligne : trop près de son repère, la distance est retenue", "local r = REPERE local x, y = MOI_[1], MOI_[2] EV('NAVIGATION_DESTINATION_REACHED', false) local m = BIGILUA_DB.repereMini BIGILUA_DB.repereMini = nil return m ~= nil and m >= 7 and m <= 24 or tostring(m)")
ok("ligne : la carte n'affiche pas son repère", "return NS.RepereAuto() == true")
ok("ligne : viser une quête garde le repère et change la route", "NS.ViseQuete(78) AVANCE(1.5) local b = NS.traineeEtat() local a = NS.QueteVisee() == 78 and SUIVI == true and math.abs(b.y - 200) < 1 NS.ViseQuete(0) AVANCE(1) return a and NS.QueteVisee() == nil and SUIVI == true or tostring(SUIVI)")
ok("ligne : le repère du joueur n'est jamais remplacé, il devient la destination", "C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(10, .45, .42)) SUIVI = true AVANCE(2) local b, v, n = NS.traineeEtat() local a = REPERE.position.x == .45 and math.abs(b.y - 550) < 1 and math.abs(b.x - 580) < 1 and n > 3 and not NS.RepereAuto() C_Map.ClearUserWaypoint() AVANCE(1.5) return a and NS.RepereAuto() or tostring(a) .. ' ' .. n")
ok("ligne : l'itinéraire de BigiTools passe avant tout", "BigiUI.Trace('bigitools', { c = 1, pts = { { 500, 500 }, { 540, 500 }, { 540, 600 } } }) AVANCE(2) local b, v, n = NS.traineeEtat() BigiUI.Trace('bigitools') return b.x == 540 and b.y == 600 and n > 3 or b.x .. ' ' .. b.y .. ' ' .. n")
ok("ligne : le chemin sur la carte coupé, elle le suit encore et la carte l'ignore", "BigiUI.Trace('bigitools', { c = 1, cache = true, pts = { { 500, 500 }, { 540, 500 } }, but = { 540, 500, 'Test' } }) AVANCE(1) local b = NS.traineeEtat() local l = NS.VueCarte and NS.VueCarte.Destinations and NS.VueCarte.Destinations() or {} BigiUI.Trace('bigitools') AVANCE(1) return b.x == 540 and #l == 0 or #l")
ok("ligne : près du but, elle s'arrête dessus ; le repère reste loin du personnage", "MOI_[1], MOI_[2] = 690, 630 AVANCE(3) local b, _, n, p, k = NS.traineeEtat() local a, c = 1000 - REPERE.position.y * 1000, 1000 - REPERE.position.x * 1000 local d, q = math.sqrt((a - 690) ^ 2 + (c - 630) ^ 2), math.sqrt((p[k][1] - b.x) ^ 2 + (p[k][2] - b.y) ^ 2) MOI_[1], MOI_[2] = 500, 500 AVANCE(3) return d > 7 and q < 1.6 and n > 0 or d .. ' ' .. q")
ok("ligne : le chemin quitté sert encore pendant le calcul du suivant", """BigiToolsNavData = { {} } local prets = 0
  BigiToolsNav = { ensure = function() return true end, ground = function() end, job = function(c, x, y, bx, by) prets = prets + 1 local k = 0 return { step = function() k = k + 1 if k < 60 then return nil, 'busy' end return { pts = { { x, y }, { x, by }, { bx, by } } } end } end }
  local d, coupe, droit = debugprofilestop, 0, 0 debugprofilestop = function() DEBUT_ = (DEBUT_ or 0) + 3 return DEBUT_ end
  AVANCE(4) local p = NS.traineeEtat().pts MOI_[1], MOI_[2] = 560, 520 for _ = 1, 40 do AVANCE(.1) local b, _, n = NS.traineeEtat() if not b.pts then droit = droit + 1 end end
  local q, r = NS.traineeEtat().pts, prets MOI_[1], MOI_[2] = 500, 500 BigiToolsNav, BigiToolsNavData, debugprofilestop = nil, nil, d AVANCE(2)
  return p and q and p ~= q and r == 2 and droit == 0 or tostring(p) .. tostring(q) .. ' ' .. r .. ' ' .. droit""")
ok("ligne : la quête la plus proche ne change pas pour quelques mètres", """local a, b, c = C_QuestLog.GetNumQuestWatches, C_QuestLog.GetQuestIDForQuestWatchIndex, C_QuestLog.GetDistanceSqToQuest
  AVANCE(1) local d = { [77] = 10000, [78] = 9000 } C_QuestLog.GetNumQuestWatches = function() return 2 end C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) return 76 + i end C_QuestLog.GetDistanceSqToQuest = function(q) return d[q], true end
  AVANCE(1) local x = NS.traineeEtat().x d[78] = 2000 AVANCE(1) local y = NS.traineeEtat().x C_QuestLog.GetNumQuestWatches, C_QuestLog.GetQuestIDForQuestWatchIndex, C_QuestLog.GetDistanceSqToQuest = a, b, c AVANCE(1)
  return x == 700 and y ~= 700 and NS.traineeEtat().x == 700 or tostring(x) .. ' ' .. tostring(y)""")
ok("ligne : le jeu cesse de suivre le repère, le suivi reprend", "SUIVI = nil EV('SUPER_TRACKING_CHANGED') AVANCE(1.5) local _, v, n = NS.traineeEtat() return SUIVI == true and v.sur and n > 3 or tostring(SUIVI)")
ok("ligne : mort avec son propre repère, le joueur le garde suivi", "NS.ViseQuete(78) C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(10, .45, .42)) SUIVI = true AVANCE(1) local m = UnitIsDeadOrGhost UnitIsDeadOrGhost = function() return true end AVANCE(1) local a, r = SUIVI, REPERE UnitIsDeadOrGhost = m C_Map.ClearUserWaypoint() NS.ViseQuete(0) AVANCE(1.5) return a == true and r ~= nil and r.position.x == .45 or tostring(a)")
ok("ligne : entrée en donjon, position muette, le repère est rendu", "local i, p = IsInInstance, UnitPosition IsInInstance = function() return true, 'party' end UnitPosition = function() end AVANCE(1) local a = REPERE IsInInstance, UnitPosition = i, p AVANCE(1.5) return a == nil and REPERE ~= nil")
ok("ligne : trois mille points, la route reste courte et juste", "local l = { { 500, 500 } } for k = 1, 3000 do l[k + 1] = { 500 + k * 2, 500 + (k % 2) } end BigiUI.Trace('bigitools', { c = 1, pts = l }) local t = os.clock() AVANCE(2) local d = os.clock() - t local b, _, n = NS.traineeEtat() BigiUI.Trace('bigitools') AVANCE(1) return n > 3 and b.x == 6500 or n")
ok("ligne : en combat elle s'efface", "COMBAT = true AVANCE(2) local _, _, n = NS.traineeEtat() COMBAT = false AVANCE(2) return n == 0 or n")
ok("ligne : coupée, elle rend le repère et la quête visée", "NS.ViseQuete(78) AVANCE(1) NS.db.trainee = false AVANCE(1) local a = REPERE == nil and SUIVI == 78 and BIGILUA_DB.repereAuto == nil NS.db.trainee = true AVANCE(2) return a and NS.RepereAuto() or tostring(SUIVI)")
ok("ligne : à la déconnexion tout est rendu", "EV('PLAYER_LOGOUT') return REPERE == nil and SUIVI == 78 and BIGILUA_DB.repereAuto == nil or tostring(SUIVI)")
ok("déconnexion : les réglages du jeu sont rendus, sauf ceux changés entre-temps", "CVARS.SoftTargetInteractRange = '20' EV('PLAYER_LOGOUT') return CVARS.SoftTargetInteract == '1' and CVARS.nameplateGameObjectMaxDistance == '30' and CVARS.SoftTargetInteractRange == '20' and BIGILUA_DB.interaction == nil or tostring(CVARS.SoftTargetInteract)")
if len(sys.argv) > 3:
    rt.execute("for _, b in ipairs(CADRES) do if type(b.t) == 'table' and b.t.texte == 'Garder cette disposition' then b.scripts.OnClick(b, 'LeftButton') end end AVANCE(2) NS.fenetres.grimoire.temoin:Show() AVANCE(1.5) L.scripts.OnEnter(L) BIGILUAPrise.scripts.OnEnter(BIGILUAPrise) TOUCHE() AVANCE(.35)"); image("roue-ajout")
    rt.execute("NS.LachePrise() NS.RoueSurvol(nil) NS.fenetres.grimoire.temoin:Hide() AVANCE(2) CURSEUR = { 'spell', 7777 } EV('CURSOR_CHANGED') AVANCE(.6)"); image("roue-cible")
    rt.execute("""CURSEUR = nil EV('CURSOR_CHANGED') PLAQUE:ClearAllPoints() PLAQUE:SetPoint('CENTER', UIParent, 'CENTER', 260, 60) PLAQUE:SetSize(168, 20) OBJET, CURSEUR_OBJET, PRES = nil, nil, true UnitGUID = function() return 'Creature-1' end DESCRIPTIONS[172] = "Corrompt la cible et lui inflige 900 points de dégâts d'Ombre en 12 sec."
      NS.DUREES[172] = { 3, 12, 32, 900, 0, 1, 2, '' } LIEES.nameplate1 = true BULLES.nameplate1 = { { type = Enum.TooltipDataLineType.QuestObjective, leftText = 'Loup tué : 3/8' } } EV('NAME_PLATE_UNIT_ADDED', 'nameplate1') LANCE_SORT(172) AVANCE(1)"""); image("degats-venir")
    rt.execute("NS.fenetres.objets_ = nil LANCE_SORT(172) NS.DUREES[172][4] = 90000 DESCRIPTIONS[172] = DESCRIPTIONS[172]:gsub('900', '90000') LANCE_SORT(172) AVANCE(.5)"); image("degats-mort")
    rt.execute("AVANCE(20) EV('NAME_PLATE_UNIT_REMOVED', 'nameplate1') CIBLE = false EV('PLAYER_TARGET_CHANGED') OBJET, CURSEUR_OBJET = true, [[Interface\\Cursor\\QuestInteract]] EV('PLAYER_SOFT_INTERACT_CHANGED') AVANCE(2)"); image("objet")
    with tempfile.TemporaryDirectory() as t:
        f = pathlib.Path(t) / "0"; f.write_bytes(pickle.dumps(TIRAGES)); subprocess.run([sys.executable, "-B", str(P / "tests/dessin.py"), str(f)])
ok("aucune erreur", "for _, l in ipairs(BIGILUA_DB.journal) do if l:find('ERREUR') or l:find('BLOQU') then return l end end return true")
sys.exit(1 if ko else 0)
