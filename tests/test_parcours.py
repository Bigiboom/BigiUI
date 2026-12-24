# Parcours entiers : états rendus d'une ouverture à l'autre. Même usage que test_addon.py, dont il reprend l'amorce.
import pathlib
exec((pathlib.Path(__file__).resolve().parent / "test_addon.py").read_text(encoding="utf-8").split("# --- fin de l'amorce")[0])
rt.execute("""if NS.fenetre then NS.fenetre:Hide() end V, C, VRAIIN = NS.VueCarte, NS.fenetres.carte, IsInInstance
function ENTRE() DONJON, JOUEUR = 43, { 279, .5, .5 } IsInInstance = function() return true end EV('ZONE_CHANGED_NEW_AREA') AVANCE(1) end
function SORT() DONJON, IsInInstance, JOUEUR = nil, VRAIIN, { 2482, .717, .487 } EV('ZONE_CHANGED_NEW_AREA') AVANCE(1.5) end
function NEUF(z) NS.CarteFerme() NS.db.carteZoomPetit, NS.db.carteZoomGrand = nil, nil V.be = z AVANCE(.5) end
function DEHORS(z) return not V.plan and math.abs(V.be - z) < .01 and V.suit and math.abs(V.cx - V.mx) < 1 or ('plan %s zoom %.2f suit %s centre %.0f joueur %.0f'):format(tostring(V.plan and V.plan.nom), V.be, tostring(V.suit), V.cx, V.mx or -1) end""")
ok("carte : petit format ouvert et fermé en donjon, le zoom du monde reste", "NS.CarteOuvre('petite') AVANCE(1.5) NEUF(13) ENTRE() NS.CarteOuvre('petite') AVANCE(1) if not V.plan then return 'sans plan' end NS.CarteFerme() AVANCE(1) local z = NS.db.carteZoomPetit SORT() NS.CarteOuvre('petite') AVANCE(1.5) return z == 13 and DEHORS(13) or z")
ok("carte : ouverte avant d'entrer, le plan arrive, puis le monde revient", "NEUF(13) NS.CarteOuvre('petite') AVANCE(1) ENTRE() if not V.plan then return 'sans plan' end EV('ZONE_CHANGED_NEW_AREA') AVANCE(.5) if not V.plan then return 'plan perdu' end SORT() return DEHORS(13)")
ok("carte : grand format ouvert et fermé en donjon", "NEUF(13) V.suit = true NS.CarteOuvre('grande') AVANCE(1.5) V.Suis() NS.CarteFerme() AVANCE(1) ENTRE() NS.CarteOuvre('grande') AVANCE(1.5) if not V.plan then return 'sans plan' end NS.CarteFerme() AVANCE(1) SORT() NS.CarteOuvre('grande') AVANCE(1.5) return DEHORS(13)")
ok("carte : plan consulté puis « Revenir à la carte »", "V.suit = false V.Va(330, 230, 9) AVANCE(2.5) V.Plan({ { 43, 'Essai', '', false, 0, 0 } }) AVANCE(1) V.Plan() AVANCE(1) return math.abs(V.cx - 330) < 1 and math.abs(V.be - 9) < .01 or V.cx .. ' ' .. V.be")
ok("carte : le personnage n'est pas dessiné sur le plan d'un donjon où il n'est pas", "local function vu() for _, c in ipairs(CADRES) do if type(c.f) == 'table' and type(c.n) == 'table' and c.onde and c.halo and tostring(c.f.texture):find('cap') then return VISIBLE(c) end end end V.Suis() AVANCE(1) local a = vu() V.Plan({ { 43, 'Essai', '', false, 0, 0 } }) AVANCE(1) local b = vu() V.Plan() AVANCE(1) return a == true and b == false and vu() == true or tostring(a) .. tostring(b)")
ok("carte : petite carte ouverte, d'une île au continent, puis d'une île à l'autre", """NS.CarteFerme() AVANCE(1) JOUEUR = { 2521, .5, .5 } NS.CarteOuvre('petite') AVANCE(1) local a = V.nomCentre EV('ZONE_CHANGED_NEW_AREA') AVANCE(.5) local reste = V.plan and V.nomCentre == a JOUEUR = { 2482, .717, .487 } EV('ZONE_CHANGED_NEW_AREA') AVANCE(1.5) local b, p = V.nomCentre, V.plan
  JOUEUR = { 2521, .5, .5 } EV('ZONE_CHANGED_NEW_AREA') AVANCE(1) local c = V.nomCentre JOUEUR = { 2482, .717, .487 } EV('ZONE_CHANGED_NEW_AREA') AVANCE(1) return a == 'Île de Zéphras' and reste and b == 'Mont Hyjal' and not p and c == a or tostring(a) .. ' ' .. tostring(reste) .. ' ' .. tostring(b) .. ' ' .. tostring(c)""")
rt.execute("NS.CarteFerme() AVANCE(1)")
ok("réglages : ouvrir toutes les pages ne change aucun réglage", """local av, r = {}, {} for _, p in ipairs(NS.catalogue) do for _, o in ipairs(p) do if o.t == 'curseur' then av[o] = NS.LitOption(o) end end end
  for _, p in ipairs(NS.catalogue) do NS.Fenetre(p.cle) AVANCE(.3) end for o, v in pairs(av) do if NS.LitOption(o) ~= v then r[#r + 1] = o.cle end end BIGILUAFenetre:Hide() return #r == 0 and not NS.PeutAnnuler() or table.concat(r, ' ')""")
ok("grimoire : choisir une école vide la recherche affichée", """local f = NS.fenetres.grimoire f.temoin:Show() AVANCE(1.5) local e for _, c in ipairs(CADRES) do if c.genre == 'EditBox' and VISIBLE(c) then e = c end end
  local function nb() local n = 0 for _, r in ipairs(f.sorts.rangs) do if r.shown and r.donnee then n = n + 1 end end return n end
  e:SetText('zzz') e.scripts.OnTextChanged(e) AVANCE(.5) local n1 = nb() local b = f.familles.rangs[1] b.scripts.OnClick(b) AVANCE(.5) local r = n1 == 0 and nb() > 0 and e:GetText() == '' f.temoin:Hide() AVANCE(.5) return r or n1 .. ' ' .. nb() .. ' ' .. tostring(e:GetText())""")
ok("historique ouvert : un message reçu s'affiche", """local f = NS.fenetres.historique local function recoit(s, n) EV('CHAT_MSG_WHISPER', s, 'Zed', '', '', 'Zed', '', 0, 0, '', 0, n, 'Player-1') AVANCE(.5) end
  recoit('un', 1) NS.Messages.Historique(nil) AVANCE(1) local a = f.note.texte recoit('deux', 2) local b = f.note.texte f.temoin:Hide() AVANCE(.5) return a:find('^1 message ') ~= nil and b:find('^2 messages') ~= nil or a .. ' / ' .. b""")
ok("message reçu pendant une page plein écran : pastille, pas de fenêtre par-dessus", """local M, f = NS.Messages, NS.fenetres.pause local function vues() local n = 0 for _, w in ipairs(M.fenetres) do if w:IsShown() and w.but ~= 0 then n = n + 1 end end return n end
  for _, w in ipairs(M.fenetres) do if w:IsShown() then w.Ferme() end end AVANCE(1) f.temoin:Show() AVANCE(1.5) EV('CHAT_MSG_WHISPER', 'coucou', 'Yan', '', '', 'Yan', '', 0, 0, '', 0, 3, 'Player-2') AVANCE(1) local a, b = vues(), nil
  for _, c in ipairs(CADRES) do if c.qui_ and c.qui_.texte == 'Yan' and VISIBLE(c) then b = c end end if not b then return 'sans pastille ' .. a end f.temoin:Hide() AVANCE(1) b.scripts.OnClick(b, 'LeftButton') AVANCE(1) local c = vues() for _, w in ipairs(M.fenetres) do if w:IsShown() then w.Ferme() end end AVANCE(1)
  EV('CHAT_MSG_WHISPER', 'encore', 'Yan', '', '', 'Yan', '', 0, 0, '', 0, 4, 'Player-2') AVANCE(1) local d = vues() for _, w in ipairs(M.fenetres) do if w:IsShown() then w.Ferme() end end AVANCE(1) return a == 0 and c == 1 and d == 1 or a .. ' ' .. c .. ' ' .. d""")
ok("collections : onglet vide, le bouton ne garde pas la monture précédente", """local f, n = NS.fenetres.collections, C_PetJournal.GetOwnedPetIDs f.temoin:Show() AVANCE(1.5) f.segments.Va(1) AVANCE(1) local a = f.agir.d ~= nil and f.agir.shown C_PetJournal.GetOwnedPetIDs = function() return {} end f.segments.Va(2) AVANCE(1)
  local b = f.agir.d == nil and not f.agir.shown and not f.hasard.shown C_PetJournal.GetOwnedPetIDs = n f.segments.Va(1) AVANCE(1) local c = f.agir.d ~= nil and f.agir.shown f.temoin:Hide() AVANCE(.5) return a and b and c or tostring(a) .. tostring(b) .. tostring(c)""")
ok("personnage : le modèle ne se recharge que si l'apparence change", """local f = NS.fenetres.perso f.temoin:Show() AVANCE(1.5) f.segments.Va(1) AVANCE(1) local n, vrai = 0, f.heros.Montre f.heros.Montre = function() n = n + 1 vrai() end EV('UNIT_STATS', 'player') AVANCE(.5) EV('BAG_UPDATE_DELAYED') AVANCE(.5) local a = n
  local id = GetInventoryItemID GetInventoryItemID = function(u, k) return k == 1 and 99999 or id(u, k) end EV('PLAYER_EQUIPMENT_CHANGED') AVANCE(.5) GetInventoryItemID = id f.heros.Montre = vrai f.temoin:Hide() AVANCE(.5) return a == 0 and n == 1 or a .. ' ' .. n""")
ok("tout remettre en place : la disposition et ses tailles repartent aussi", """for _, d in ipairs(NS.DISPOSITIONS) do if d.cle == 'soigneur' then NS.PoseDisposition(d) end end if NS.db.disposition ~= 'soigneur' then return 'non posée' end NS.db.echelles.essai = 1.3 local b
  NS.Deplacer() AVANCE(.5) for _, c in ipairs(CADRES) do if type(c.t) == 'table' and c.t.texte == 'Tout remettre en place' then b = c end end if not b then return 'sans bouton' end
  b.scripts.OnClick(b) AVANCE(1) b.scripts.OnClick(b) AVANCE(.5) local n = 0 for _ in pairs(NS.db.echelles) do n = n + 1 end local r = NS.db.disposition == nil and next(NS.db.places) == nil and n == 1 NS.db.echelles.essai = nil return r or tostring(NS.db.disposition) .. ' ' .. n""")
rt.execute("CIBLE, COMBAT = false, false AVANCE(1)")
ok("compteur : il suit le combat du groupe après la mort du joueur", """local K = NS.Compteur NS.db.modes.degats = 'toujours' local D, vrai, t = 600, C_DamageMeter.GetCombatSessionFromType, nil
  C_DamageMeter.GetCombatSessionFromType = function(a, b) local s = vrai(a, b) s.durationSeconds = D return s end COMBAT = true EV('PLAYER_REGEN_DISABLED') AVANCE(1)
  for _, c in ipairs(CADRES) do if type(c.t) == 'table' and type(c.s) == 'table' and type(c.s.texte) == 'string' and c.s.texte:find('10:00') then t = c end end if not t then return 'sans titre' end
  COMBAT = false EV('PLAYER_REGEN_ENABLED') AVANCE(1) D = 900 for _ = 1, 5 do EV('DAMAGE_METER_COMBAT_SESSION_UPDATED', 0, 1) end AVANCE(1) local r = t.s.texte C_DamageMeter.GetCombatSessionFromType = vrai return r:find('15:00') ~= nil or r""")
ok("compteur : deux morts du même joueur, chacune son récit", """local K = NS.Compteur local vrai, h, ids = C_DamageMeter.GetCombatSessionFromType, C_DeathRecap.HasRecapEvents, {} C_DeathRecap.HasRecapEvents = function(i) ids[#ids + 1] = i return true end
  local function mort(id, t) return { name = 'Tessia', sourceGUID = 'Player-T', classFilename = 'ROGUE', isLocalPlayer = false, totalAmount = 1, amountPerSecond = 0, deathRecapID = id, deathTimeSeconds = t } end
  C_DamageMeter.GetCombatSessionFromType = function(a, t) if t ~= 'Deaths' then return vrai(a, t) end return { maxAmount = 1, totalAmount = 1, durationSeconds = 600, combatSources = { mort(7, 60), mort(9, 300) } } end
  K.Ouvre() AVANCE(1) local f = NS.fenetres.compteur for _, b in ipairs(f.modes.rangs) do if b.donnee and b.donnee.cle == 'morts' then b.scripts.OnClick(b) end end AVANCE(1)
  local l = {} for i = 1, 2 do ids = {} local r = f.joueurs.rangs[i] r.scripts.OnClick(r) AVANCE(.5) l[i] = tostring(ids[#ids]) end f.temoin:Hide() AVANCE(.5) C_DamageMeter.GetCombatSessionFromType, C_DeathRecap.HasRecapEvents = vrai, h return l[1] == '7' and l[2] == '9' or table.concat(l, ' ')""")
ok("marchand : la quantité par clic repart de 1 chez le suivant", """local f, A, v, ms = NS.fenetres.marchand, {}, BuyMerchantItem, GetMerchantItemMaxStack BuyMerchantItem = function(i, n) A[#A + 1] = tostring(n) end GetMerchantItemMaxStack = function() return 20 end
  local function un() for _, r in ipairs(f.liste.rangs) do local d = r.donnee if d and not d.hasExtendedCost and (d.price or 0) * 20 < 50000 then r.scripts.OnClick(r) return end end end
  EV('MERCHANT_SHOW') AVANCE(1.5) f.nombre.Va(4) AVANCE(.3) un() EV('MERCHANT_CLOSED') f.temoin:Hide() AVANCE(1.5) EV('MERCHANT_SHOW') AVANCE(1.5) un() local c = f.nombre.choisi EV('MERCHANT_CLOSED') f.temoin:Hide() AVANCE(1) BuyMerchantItem, GetMerchantItemMaxStack = v, ms return A[1] == '20' and A[2] == 'nil' and c == 1 or table.concat(A, ' ') .. ' ' .. tostring(c)""")
ok("groupe : un second appel garde ses réponses", """local s, e, g = GetReadyCheckStatus, UnitExists, nil GetReadyCheckStatus = function(u) return u == 'party1' and 'ready' or nil end for _, c in ipairs(CADRES) do if c.pret and c.u == 'party1' then g = c end end if not g then return 'sans cadre' end
  UnitExists = function(u) return u == 'party1' or e(u) end EV('READY_CHECK') AVANCE(1) EV('READY_CHECK_FINISHED') AVANCE(4) EV('READY_CHECK') EV('READY_CHECK_CONFIRM') AVANCE(3) local a = (g.pret.etat or {})[1] EV('READY_CHECK_FINISHED') AVANCE(7) local b = (g.pret.etat or {})[1] GetReadyCheckStatus, UnitExists = s, e return a == 'check' and b == nil or tostring(a) .. '/' .. tostring(b)""")
ok("message envoyé en combat : visible, dans sa fenêtre ou dans la discussion", """local M, F = NS.Messages, FILTRES.CHAT_MSG_WHISPER_INFORM local function ferme() for _, w in ipairs(M.fenetres) do if w:IsShown() then w.Ferme() end end AVANCE(1) end local function vues() local n = 0 for _, w in ipairs(M.fenetres) do if w:IsShown() and w.but ~= 0 then n = n + 1 end end return n end
  local function envoie(n) local r = F(ChatFrame1, 'CHAT_MSG_WHISPER_INFORM', 'j arrive', 'Zorg', '', '', 'Zorg', '', 0, 0, '', 0, n, 'Player-9') EV('CHAT_MSG_WHISPER_INFORM', 'j arrive', 'Zorg', '', '', 'Zorg', '', 0, 0, '', 0, n, 'Player-9') AVANCE(1) return r, vues() end
  ferme() COMBAT = true EV('PLAYER_REGEN_DISABLED') NS.db.messagesCombat = true local a, b = envoie(9) ferme() NS.db.messagesCombat = false local c, d = envoie(10) COMBAT = false EV('PLAYER_REGEN_ENABLED') NS.db.messagesCombat = nil ferme() return a == true and b == 1 and c == false and d == 0 or tostring(a) .. b .. tostring(c) .. d""")
ok("nouvelle cible : aucune traînée de l'ancienne", """local lui, guid, G = nil, UnitGUID, 'Creature-A' UnitGUID = function(u) return u == 'target' and G or guid(u) end VIES.target, CIBLE = 5000, true EV('PLAYER_TARGET_CHANGED') AVANCE(1)
  for _, c in ipairs(CADRES) do if type(c.vie) == 'table' and c.vie.trainee and c.eclat then lui = c end end if not lui then return 'sans cadre' end local t, dernier = lui.vie.trainee, nil local sv = t.SetValue t.SetValue = function(s, v, ...) dernier = v return sv(s, v, ...) end local function k() return CLAIR[dernier] or dernier end
  EV('UNIT_HEALTH', 'target') VIES.target, G = 1000, 'Creature-B' EV('PLAYER_TARGET_CHANGED') local a = k() AVANCE(.6) local b = k() VIES.target = 900 EV('UNIT_HEALTH', 'target') local c = k() AVANCE(.6) local d = k() VIES.target, CIBLE = nil, false EV('PLAYER_TARGET_CHANGED') t.SetValue, UnitGUID = nil, guid
  return a == 1000 and b == 1000 and c == 1000 and d == 900 or tostring(a) .. ' ' .. tostring(b) .. ' ' .. tostring(c) .. ' ' .. tostring(d)""")
ok("recherche de joueurs sans réponse : elle se termine", """local f = NS.fenetres.social f.temoin:Show() AVANCE(1.5) f.segments.Va(3) AVANCE(1) f.chercher:SetText('zone') f.chercher.scripts.OnEnterPressed(f.chercher) AVANCE(1) local a = f.vide.texte AVANCE(6) local b = f.vide.texte f.temoin:Hide() AVANCE(.5) return a:find('en cours') ~= nil and not b:find('en cours') or a .. ' / ' .. b""")
# Chaque bouton visible reçoit bien la souris : rien d'invisible ne le recouvre (onglets du personnage, 24/12/2026).
rt.execute("""COUVERTS = {}
local function dans(e, p) while e do if e == p then return true end e = e.parent end return false end
local function nomme(e) local n = e.nom or type(e.t) == 'table' and e.t.texte if n then return tostring(n) end return ('%s %.0fx%.0f'):format(e.genre, e:GetWidth() or 0, e:GetHeight() or 0) end
function COUVRE(page, onglet)
  local f, vieux, n = NS.fenetres[page], SOURIS, 0
  for _, b in ipairs(CADRES) do
    if (b.genre == 'Button' or b.genre == 'EditBox') and b.souris ~= false and VISIBLE(b) and dans(b, f) and (b.scripts.OnClick or b.genre == 'EditBox') then
      local e, l, bas, r, t = ECHELLE(b), RECT(b)
      if l and r - l > 4 and t - bas > 4 then
        n = n + 1
        local pris, par = 0, nil
        for _, p in ipairs({ { .5, .5 }, { .2, .5 }, { .8, .5 }, { .5, .2 }, { .5, .8 }, { .03, .5 }, { .97, .5 }, { .5, .05 }, { .5, .95 } }) do
          SOURIS = { l + (r - l) * p[1], bas + (t - bas) * p[2] }
          local d = MONTRE(b, SOURIS[1], SOURIS[2]) and DESSOUS()
          if d and not dans(d, b) and not dans(b, d) and dans(d, f) and d.genre ~= 'Button' then pris, par = pris + 1, d end
        end
        if pris > 0 then COUVERTS[#COUVERTS + 1] = ('%s/%s : %s sous %s (%d/9)'):format(page, onglet, nomme(b), nomme(par), pris) end
      end
    end
  end
  SOURIS = vieux return n
end""")
ok("aucun bouton recouvert, sur chaque page et chaque onglet", """local vus = 0
  for _, p in ipairs({ 'perso', 'grimoire', 'talents', 'journal', 'carte', 'metiers', 'groupes', 'social', 'collections', 'pause', 'sacs', 'historique', 'compteur', 'courrier', 'banque', 'marchand', 'maitre' }) do
    local f = NS.fenetres[p]
    if f then f.temoin:Show() AVANCE(2) local s = f.segments local k = s and s.boutons and #s.boutons or 1
      for i = 1, k do if s then s.Va(i) AVANCE(1.5) end vus = vus + COUVRE(p, i) end f.temoin:Hide() AVANCE(1) end
  end
  return vus > 150 and #COUVERTS == 0 or vus .. ' boutons, ' .. #COUVERTS .. ' recouverts : ' .. table.concat(COUVERTS, ' | ')""")
ok("aucune erreur", "for _, l in ipairs(BIGILUA_DB.journal) do if l:find('ERREUR') or l:find('BLOQU') then return l end end return true")
sys.exit(1 if ko else 0)
