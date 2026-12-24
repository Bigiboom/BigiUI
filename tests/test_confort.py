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
C_Navigation = { GetFrame = function() return NAVIG end, WasClampedToScreen = function() return BORNE or false end, GetDistance = function() return 50 end }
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
BigiUI.Trace("bigitools") SUIVI, REPERE = nil, nil OUBLIEE = function() local n = 0 for _, t in ipairs({ NS.trainee:GetRegions() }) do if t.shown and (t.texture or ""):find("fumee") then n = n + 1 end end return n end""")
ok("traînée : son repère se pose cinquante mètres devant, la vue est retrouvée", "AVANCE(3) local b, v, n = NS.traineeEtat() if not REPERE then return 'pas de repère' end local x, y = 1000 - REPERE.position.y * 1000, 1000 - REPERE.position.x * 1000 local d = math.sqrt((x - 500) ^ 2 + (y - 500) ^ 2) return math.abs(d - 50) < 1 and v.sur and math.abs(v.incl - .5) < .01 and math.abs(v.ecart) < .01 and n > 8 or d .. ' ' .. tostring(v.sur) .. ' ' .. tostring(v.incl) .. ' ' .. v.ecart .. ' ' .. n")
if len(sys.argv) > 3: image("trainee")
ok("traînée : la vue tournée au clic gauche est mesurée aussi", "VUE_.lacet, VUE_.incl = .75, .8 AVANCE(.5) local _, v, n = NS.traineeEtat() VUE_.lacet, VUE_.incl = .4, .5 return math.abs(v.ecart - .35) < .01 and math.abs(v.incl - .8) < .01 and n > 8 or v.ecart .. ' ' .. v.incl .. ' ' .. n")
ok("traînée : repère hors de l'écran et caméra en mouvement, rien n'est dessiné", "AVANCE(.5) BORNE = true local m = IsMouselooking IsMouselooking = function() return true end AVANCE(1.5) local _, v, n = NS.traineeEtat() IsMouselooking = m BORNE = false AVANCE(1.5) local _, w, k = NS.traineeEtat() return not v.sur or n == 0 and w.sur and k > 8 or n .. ' ' .. k")
ok("traînée : but dans le dos, le repère passe devant la caméra et la brume reste", "local m = IsMouselooking IsMouselooking = function() return true end VUE_.lacet, MOI_.face = 3.6, 3.6 AVANCE(2.5) IsMouselooking = m AVANCE(1) local _, v, n = NS.traineeEtat() local r = v.sur and math.abs(v.incl - .5) < .01 and n > 0 IsMouselooking = function() return true end VUE_.lacet, MOI_.face = .4, .4 AVANCE(2.5) IsMouselooking = m AVANCE(1) return r or tostring(v.sur) .. ' ' .. n")
ok("traînée : la carte n'affiche pas son repère", "return NS.RepereAuto() == true")
ok("traînée : viser une quête garde le repère et change la route", "NS.ViseQuete(78) AVANCE(1.5) local b = NS.traineeEtat() local a = NS.QueteVisee() == 78 and SUIVI == true and math.abs(b.y - 200) < 1 NS.ViseQuete(0) AVANCE(1) return a and NS.QueteVisee() == nil and SUIVI == true or tostring(SUIVI)")
ok("traînée : le repère du joueur n'est jamais remplacé, il devient la destination", "C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(10, .45, .42)) SUIVI = true AVANCE(2) local b, v, n = NS.traineeEtat() local a = REPERE.position.x == .45 and math.abs(b.y - 550) < 1 and math.abs(b.x - 580) < 1 and n > 8 and not NS.RepereAuto() C_Map.ClearUserWaypoint() AVANCE(1.5) return a and NS.RepereAuto() or tostring(a) .. ' ' .. n")
ok("traînée : l'itinéraire de BigiTools passe avant tout", "BigiUI.Trace('bigitools', { c = 1, pts = { { 500, 500 }, { 540, 500 }, { 540, 600 } } }) AVANCE(2) local b, v, n = NS.traineeEtat() BigiUI.Trace('bigitools') return b.x == 540 and b.y == 600 and n > 8 or b.x .. ' ' .. b.y .. ' ' .. n")
ok("traînée : le chemin sur la carte coupé, elle le suit encore et la carte l'ignore", "BigiUI.Trace('bigitools', { c = 1, cache = true, pts = { { 500, 500 }, { 540, 500 } }, but = { 540, 500, 'Test' } }) AVANCE(1) local b = NS.traineeEtat() local l = NS.VueCarte and NS.VueCarte.Destinations and NS.VueCarte.Destinations() or {} BigiUI.Trace('bigitools') AVANCE(1) return b.x == 540 and #l == 0 or #l")
ok("traînée : près du but, le repère se pose au-delà", "local x = MOI_[1] MOI_[1], MOI_[2] = 680, 626 AVANCE(2) local a, b = 1000 - REPERE.position.y * 1000, 1000 - REPERE.position.x * 1000 local d = math.sqrt((a - 680) ^ 2 + (b - 626) ^ 2) MOI_[1], MOI_[2] = 500, 500 AVANCE(2) return d > 45 or d")
ok("traînée : le jeu cesse de suivre le repère, le suivi reprend", "SUIVI = nil EV('SUPER_TRACKING_CHANGED') AVANCE(1.5) local _, v, n = NS.traineeEtat() return SUIVI == true and v.sur and n > 8 or tostring(SUIVI)")
ok("traînée : mort avec son propre repère, le joueur le garde suivi", "NS.ViseQuete(78) C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(10, .45, .42)) SUIVI = true AVANCE(1) local m = UnitIsDeadOrGhost UnitIsDeadOrGhost = function() return true end AVANCE(1) local a, r = SUIVI, REPERE UnitIsDeadOrGhost = m C_Map.ClearUserWaypoint() NS.ViseQuete(0) AVANCE(1.5) return a == true and r ~= nil and r.position.x == .45 or tostring(a)")
ok("traînée : entrée en donjon, position muette, le repère est rendu", "local i, p = IsInInstance, UnitPosition IsInInstance = function() return true, 'party' end UnitPosition = function() end AVANCE(1) local a = REPERE IsInInstance, UnitPosition = i, p AVANCE(1.5) return a == nil and REPERE ~= nil")
ok("traînée : trois mille points, la route reste courte et juste", "local l = { { 500, 500 } } for k = 1, 3000 do l[k + 1] = { 500 + k * 2, 500 + (k % 2) } end BigiUI.Trace('bigitools', { c = 1, pts = l }) local t = os.clock() AVANCE(2) local d = os.clock() - t local b, _, n = NS.traineeEtat() BigiUI.Trace('bigitools') AVANCE(1) return n > 8 and b.x == 6500 or n")
ok("traînée : en combat elle s'efface", "COMBAT = true AVANCE(2) local _, _, n = NS.traineeEtat() COMBAT = false AVANCE(2) return n == 0 or n")
ok("traînée : coupée, elle rend le repère et la quête visée", "NS.ViseQuete(78) AVANCE(1) NS.db.trainee = false AVANCE(1) local a = REPERE == nil and SUIVI == 78 and BIGILUA_DB.repereAuto == nil NS.db.trainee = true AVANCE(2) return a and NS.RepereAuto() or tostring(SUIVI)")
ok("traînée : à la déconnexion tout est rendu", "EV('PLAYER_LOGOUT') return REPERE == nil and SUIVI == 78 and BIGILUA_DB.repereAuto == nil or tostring(SUIVI)")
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
