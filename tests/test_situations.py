# Situations rares, chacune dans une session neuve : raid rempli en combat, sort glissé, posture avec Maj, double clic, écran étroit.
import os, sys, pathlib
ici = pathlib.Path(__file__).resolve().parent; sys.path.insert(0, str(ici))
sys.stdout.reconfigure(encoding="utf-8")
os.environ.setdefault("BIGILUA_PUBLIC", "1")
import client
ko = 0
def ok(nom, lua, **k):
    global ko
    try: v = client.monte(**k).execute(lua)
    except Exception as e: v = str(e)[:400]
    ko += v is not True; print("ok  " if v is True else "KO  ", nom, "" if v is True else v)
VUS = "local function vus() local n, t = 0, {} for i = 1, 40 do local c = _G['BIGILUALame' .. i] if c and c.shown and c.attrs.base then n = n + 1 t[c.attrs.base] = c end end return n, t end "
ok("raid : 40 places distinctes, même pour un joueur arrivé en combat", """
GR = { 1, 1, 1, 1, 2, 2, 2, 2, 5, 5 } IsInRaid = function() return true end
GetRaidRosterInfo = function(i) if GR[i] then return 'J' .. i, 0, GR[i] end end EV('GROUP_ROSTER_UPDATE')
local function lieux() local vu, n = {}, 0 for i = 1, 40 do for _, x in pairs(_G['BIGILUAUnite_raid' .. i].points) do local k = x[4] .. '/' .. x[5] if x[1] ~= 'TOPLEFT' then return 'ancre' end if vu[k] then return i .. ' sur ' .. vu[k] end vu[k] = i n = n + 1 break end end return n end
local a = lieux() if a ~= 40 then return a end
COMBAT = true GR[11] = 2 EV('GROUP_ROSTER_UPDATE') local b = lieux() COMBAT = false EV('PLAYER_REGEN_ENABLED') return b == 40 and lieux() == 40 or b""")
ok("lames : le sort part au relâchement", "return BIGILUALame1.attrs.useOnKeyDown == false")
ok("lames : Maj suit la posture, comme la touche seule", """
for k in pairs(LIAISONS) do if k:find('BUTTON') then LIAISONS[k] = nil end end LIAISONS.ACTIONBUTTON1 = 'A' LIAISONS.ACTIONBUTTON2 = 'SHIFT-A'
for _, s in ipairs { 1, 2, 73, 74 } do ACTIONS[s] = { 'spell', s } end EV('UPDATE_BINDINGS') AVANCE(2) local c = BIGILUALame1
local a = c.attrs.action .. ' ' .. tostring(c.attrs['shift-action1']) BIGILUATete.Posture(BIGILUATete, 7) EV('UPDATE_BINDINGS') AVANCE(2)
local b = c.attrs.action .. ' ' .. tostring(c.attrs['shift-action1']) return a == '1 2' and b == '73 74' or a .. ' puis ' .. b""")
ok("lames : retrait avec Maj quand cette page est vide", """CVARS.lockActionBars = '1' IsModifiedClick = function(a) return a == 'PICKUPACTION' and MAJ end
local vus = 0 for i = 1, 24 do local c = _G['BIGILUALame' .. i] if c and c.shown and c.attrs.base then local pris PickupAction = function(x) pris = x end
MAJ = true EV('MODIFIER_STATE_CHANGED') AVANCE(.05) c.scripts.OnDragStart(c) MAJ = false EV('MODIFIER_STATE_CHANGED') AVANCE(.05) if not pris then return 'lame ' .. i .. ' : rien de pris' end if pris ~= c.attrs.action and pris ~= c.attrs['shift-action1'] then return 'lame ' .. i .. ' : ' .. pris end vus = vus + 1 end end return vus > 0""")
ok("lames : barres libres, Maj sur une page vide ne retire pas un sort invisible", """CVARS.lockActionBars = '0' IsModifiedClick = function() return false end
for k in pairs(LIAISONS) do if k:find('BUTTON') then LIAISONS[k] = nil end end LIAISONS.ACTIONBUTTON1 = 'A' LIAISONS.ACTIONBUTTON3 = 'B' LIAISONS.ACTIONBUTTON2 = 'SHIFT-A' for _, i in ipairs { 1, 2, 3 } do ACTIONS[i] = { 'spell', i } end EV('UPDATE_BINDINGS') AVANCE(2)
local pris PickupAction = function(x) pris = x end local c = BIGILUALame2 c.scripts.OnDragStart(c) if pris ~= 3 then return 'sans Maj : ' .. tostring(pris) end pris = nil
MAJ = true EV('MODIFIER_STATE_CHANGED') AVANCE(.1) c.scripts.OnDragStart(c) return pris == nil or pris""")
ok("lames : plus de 24 places, aucun sort ne disparaît pendant un déplacement", VUS + """
for i = 1, 12 do LIAISONS['ACTIONBUTTON' .. i] = 'A' .. i LIAISONS['MULTIACTIONBAR1BUTTON' .. i] = 'B' .. i LIAISONS['MULTIACTIONBAR2BUTTON' .. i] = 'C' .. i end
for s = 1, 200 do ACTIONS[s] = nil end for _, d in ipairs { 0, 60, 48 } do for s = 1, 6 do ACTIONS[d + s] = { 'spell', s } end end EV('UPDATE_BINDINGS') AVANCE(2)
local _, avant = vus() CURSEUR = { 'spell', 5 } EV('ACTIONBAR_SHOWGRID') AVANCE(1) local n, apres = vus() for s in pairs(avant) do if not apres[s] then return 'disparu : ' .. s end end return n <= 24 and n > 18 or n""")
ok("lames : devant le grimoire quand un sort est au curseur, pas pour un objet", """NS.fenetres.grimoire.temoin:Show() AVANCE(1) local function plan() local n = 0 for _, f in ipairs(CADRES) do if rawget(f, 'plan') == 'TOOLTIP' then n = n + 1 end end return n end
CURSEUR = { 'spell', 5 } EV('ACTIONBAR_SHOWGRID') AVANCE(1) local a = plan() CURSEUR = nil EV('ACTIONBAR_HIDEGRID') AVANCE(1) local b = plan() CURSEUR = { 'item', 5 } EV('ACTIONBAR_SHOWGRID') AVANCE(1) return a == 2 and b == 0 and plan() == 0 or a .. '/' .. b .. '/' .. plan()""")
ok("lames : combat pendant un déplacement, les zones de clic repassent derrière les fenêtres", """CURSEUR = { 'spell', 5 } EV('ACTIONBAR_SHOWGRID') AVANCE(1) if BIGILUASecurise.strate ~= 'TOOLTIP' then return 'pas devant' end
EV('PLAYER_REGEN_DISABLED') COMBAT = true AVANCE(1) return BIGILUASecurise.strate == 'MEDIUM' or BIGILUASecurise.strate""")
ok("maître du butin : choisir un autre objet ferme l'attribution en cours", """EV('LOOT_OPENED', false) AVANCE(1) local r = NS.fenetres.butin.liste.rangs local vu LootSlot = function() vu = MasterLooterFrame.shown end
r[1].scripts.OnClick(r[1]) MasterLooterFrame:Show() r[2].scripts.OnClick(r[2]) return vu == false""", avant="MasterLooterFrame = CreateFrame('Frame', 'MasterLooterFrame', UIParent) MasterLooterFrame:Hide()")
ok("profil : un double clic ne supprime pas", """BIGILUA_DB.profils.Essai = {} local t = 10 NS.SupprimeProfil('Général') if not BIGILUA_DB.profils['Général'] then return 'profil en service supprimé' end
NS.Arme() if not NS.Double() then return 'double clic accepté' end AVANCE(.5) return not NS.Double()""")
ok("fenêtre ouverte : la scène suit un changement d'écran", """NS.fenetres.grimoire.temoin:Show() AVANCE(1) local a = NS.fenetres.grimoire.parent local avant = a.echelle or 1
local l = getmetatable(UIParent) local f = UIParent.GetWidth UIParent.GetWidth = function() return 1440 end EV('DISPLAY_SIZE_CHANGED') local apres = a.echelle UIParent.GetWidth = f EV('DISPLAY_SIZE_CHANGED')
return apres < avant and math.abs(apres - 1440 / 1860) < .02 and (a.echelle or 1) == avant or avant .. '/' .. tostring(apres)""")
ok("talents indisponibles : l'ancien arbre ne reste pas cliquable", """NS.fenetres.talents.temoin:Show() AVANCE(1) local f = NS.fenetres.talents if not f.arbre.shown then return 'absent au départ' end
local g = C_SpecializationInfo.GetCombatConfigIDForSpecGroup C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function() end f.o.maj(f) local a = f.arbre.shown for _, x in ipairs(CADRES) do if rawget(x, 'filets') and x.shown then a = true end end C_SpecializationInfo.GetCombatConfigIDForSpecGroup = g f.o.maj(f) return not a and f.arbre.shown == true""")
ok("véhicule : ses sorts ont une lame, même sur une touche vide d'habitude", VUS + """
for i = 1, 12 do LIAISONS['ACTIONBUTTON' .. i] = 'A' .. i end for s = 1, 200 do ACTIONS[s] = nil end for s = 1, 3 do ACTIONS[s] = { 'spell', s } end EV('UPDATE_BINDINGS') AVANCE(2)
local a = vus() for s = 1, 6 do ACTIONS[180 + s] = { 'spell', s } end BIGILUATete.Posture(BIGILUATete, 16) AVANCE(1) local b = vus() BIGILUATete.Posture(BIGILUATete, 1) AVANCE(1) local c = vus()
return a == 3 and b == 6 and c == 3 or a .. '/' .. b .. '/' .. c""")
ok("réglages ouverts en combat : la capture de touche marche ensuite", """COMBAT = true local bon, e = pcall(NS.Fenetre) COMBAT = false return bon or e""")
ok("social : listes du jeu indisponibles", """local faute C_FriendList.GetNumFriends = function() end C_FriendList.GetNumIgnores = function() end local p = print print = function(t) if tostring(t):find('erreur dans') then faute = t end end
local f = NS.fenetres.social f.temoin:Show() AVANCE(1) for i = 1, #f.segments.boutons do f.segments.Va(i) AVANCE(.5) end print = p return faute == nil or faute""")
COURRIER = """local L = {} local function lettre(id, or_, objets, cr) return { id = id, or_ = or_ or 0, n = objets or 0, cr = cr or 0 } end
GetInboxNumItems = function() return #L end
GetInboxHeaderInfo = function(i) local d = L[i] return 1, 1, 'Hotel', 'Vente', d.or_, d.cr, 29.5, d.n, true, false, true, true, false end
HasInboxItem = function(i, k) return L[i] ~= nil and k <= L[i].n end GetInboxItem = function() return 'Objet', 2589, 1, 1, 1 end InboxItemCanDelete = function() return true end
local f = NS.fenetres.courrier local fait DeleteInboxItem = function(i) fait = L[i].id end AutoLootMailItem = function(i) fait = L[i].id end
local function clic(i) local r = f.liste.rangs[i] r.scripts.OnClick(r, 'LeftButton') end """
ok("courrier : lettres jumelles, le clic ouvre et supprime la bonne", COURRIER + """
L = { lettre('a'), lettre('b'), lettre('c') } EV('MAIL_SHOW') f.temoin:Show() AVANCE(1) EV('MAIL_INBOX_UPDATE') AVANCE(1)
clic(2) f.jeter.scripts.OnClick(f.jeter) if fait ~= 'b' then return 'supprime ' .. tostring(fait) end
table.remove(L, 1) fait = nil clic(2) f.jeter.scripts.OnClick(f.jeter) return fait == nil or 'doute ignoré : ' .. fait""")
ok("courrier : sacs pleins, l'or se ramasse quand même", COURRIER + """
local pris, objet = 0, false TakeInboxMoney = function(i) pris = pris + L[i].or_ L[i].or_ = 0 end TakeInboxItem = function() objet = true end C_Mail.IsCommandPending = function() return false end C_Container.CalculateTotalNumberOfFreeBagSlots = function() return 0 end
L = { lettre('a', 0, 2), lettre('b', 500), lettre('c', 70) } EV('MAIL_SHOW') f.temoin:Show() AVANCE(1) EV('MAIL_INBOX_UPDATE') AVANCE(1) f.tout.scripts.OnClick(f.tout) AVANCE(2) return pris == 570 and not objet or pris .. tostring(objet)""")
ok("pause : ouverte avant le combat, un panneau du jeu attend la fin", """local n = 0 ShowMacroFrame = function() n = n + 1 end GameMenuFrame:Show() AVANCE(1.5) local f, b = NS.fenetres.pause for _, x in ipairs(CADRES) do local t = rawget(x, 't') if type(t) == 'table' and t.texte == 'Macros' and x.scripts.OnClick then b = x end end
if not f.shown or not b then return 'menu absent' end COMBAT = true b.scripts.OnClick(b) COMBAT = false if n ~= 0 or not f.temoin.shown then return 'ouvert en combat' end b.scripts.OnClick(b) return n == 1 or n""")
sys.exit(1 if ko else 0)
