-- Moteur de suivi des guides : copie de BigiTools (addon/BigiTools/Steps.lua, GPL-3), écrite par engine/tools/guides-addon.mjs. Ne pas modifier.
-- L'app prépare le guide (Plan.lua, lu à la connexion ou au /reload) ; ici on cherche l'étape en cours d'après le jeu, en direct :
-- journal de quêtes, sacs, niveau, argent, métiers, zone, position. Mêmes règles que le moteur de l'app (engine/src/guides.js) ;
-- l'accord des deux est contrôlé par engine/tests/plan-jeu.test.mjs : changer une règle ici = la changer là-bas, et inversement.
-- Lecture seule : l'addon ne prend, ne rend et ne clique rien à la place du joueur.


local issecret = (type(issecretvalue) == "function") and issecretvalue or function() return false end
local function clean(ok, ...)
    if not ok then return end
    local n = select("#", ...)
    local t = { ... }
    for i = 1, n do if issecret(t[i]) then t[i] = nil end end
    return unpack(t, 1, n)
end
local function R(fn, ...)
    if type(fn) ~= "function" then return end
    return clean(pcall(fn, ...))
end
local function NS(name) local ns = _G[name] return type(ns) == "table" and ns or {} end
local floor, max, min, sqrt, huge = math.floor, math.max, math.min, math.sqrt, math.huge

local S = {}
BIGILUA_Guides.moteur = S

---------------------------------------------------------------------------
-- Ce que le jeu dit (gardé le temps d'un passage : memo vidé à chaque Tick)
---------------------------------------------------------------------------
local plan -- guide suivi (voir Open)
local memo = {}
local turnedNow = {} -- quêtes rendues à l'instant (le jeu les marque parfois une seconde plus tard)
local function cached(kind, id, fn)
    local t = memo[kind]
    if not t then t = {} memo[kind] = t end
    local v = t[id]
    if v == nil then v = fn(id) if v == nil then v = false end t[id] = v end
    return v
end
local function me() return BIGILUA_Guides.perso or {} end
local function onQ(q) return cached("on", q, function(id) return R(NS("C_QuestLog").IsOnQuest, id) and true or false end) end
local function turned(q)
    return cached("tin", q, function(id)
        if turnedNow[id] then return true end
        return R(NS("C_QuestLog").IsQuestFlaggedCompleted, id) and true or false
    end)
end
local function complete(q) return cached("comp", q, function(id) return onQ(id) and R(NS("C_QuestLog").IsComplete, id) and true or false end) end
local function objs(q)
    return cached("objs", q, function(id)
        if not onQ(id) then return {} end
        local out, l = {}, R(NS("C_QuestLog").GetQuestObjectives, id)
        if type(l) == "table" then
            for k, o in ipairs(l) do
                local function g(f) local v = type(o) == "table" and o[f] if v == nil or issecret(v) then return nil end return v end
                out[k] = type(o) == "table" and { text = g("text"), done = g("finished") and true or false, have = g("numFulfilled") or 0, need = g("numRequired") or 0 } or false
            end
        end
        return out
    end)
end
local function obj(q, k) return q and k and objs(q)[k] or nil end
local function allObjs(q)
    local l = objs(q)
    if #l == 0 then return false end
    for _, o in ipairs(l) do if o and not o.done then return false end end
    return true
end
local function count(item) return cached("item", item, function(id) return R(NS("C_Item").GetItemCount or GetItemCount, id) or 0 end) end
local function level() return cached("me", "level", function() return R(UnitLevel, "player") or 1 end) end
local function xp() return cached("me", "xp", function() return R(UnitXP, "player") or 0 end) end
local function xpMax() return cached("me", "xpmax", function() return R(UnitXPMax, "player") or 1 end) end
local function money() return cached("me", "money", function() return R(GetMoney) or 0 end) end
local function mapID() return cached("me", "map", function() return R(NS("C_Map").GetBestMapForUnit, "player") or false end) end
local function subzone() return cached("me", "sub", function() return R(GetSubZoneText) or false end) end
local function bind() return cached("me", "bind", function() return R(GetBindLocation) or "" end) end
local function hearthLeft()
    return cached("me", "hs", function()
        local s, d = R(NS("C_Container").GetItemCooldown or NS("C_Item").GetItemCooldown, 6948)
        if not s or not d or s == 0 or d <= 3 then return 0 end -- 3 s au plus : la recharge globale d'un sort, pas celle de la pierre
        return max(0, s + d - GetTime())
    end)
end
-- relevés du collecteur (BigiTools.lua), tenus à jour en jeu : compétences, sorts, recettes, réputations
local function skill(id)
    local t = cached("me", "skills", function()
        local out = {}
        for _, s in ipairs(me().skills or {}) do if s.id then out[s.id] = s end end
        return out
    end)
    return id and t[id] or nil
end
local function rank(id) local s = skill(id) return s and s.rank or -1 end
local function knows(id, name)
    local t = cached("me", "spells", function()
        local out = { id = {}, top = {} }
        for _, s in ipairs(me().spells or {}) do
            if s.id then out.id[s.id] = true if s.name then out.top[s.name] = max(out.top[s.name] or 0, s.id) end end
        end
        return out
    end)
    return t.id[id] or (name and (t.top[name] or 0) > id) or false -- ce rang, ou un rang supérieur du même sort
end
local function recipe(id)
    local t = cached("me", "recipes", function()
        local out = {}
        local names, some = {}, false
        for _, s in ipairs(me().skills or {}) do if s.name then names[s.name] = true some = true end end
        for name, p in pairs(me().professions or {}) do
            -- métier abandonné : absent des compétences, ses recettes ne comptent plus
            for _, rc in ipairs(type(p) == "table" and (names[name] or not some) and p.recipes or {}) do
                if rc.id then out[rc.id] = true end
                if rc.itemID then out[-rc.itemID] = true end
            end
        end
        return out
    end)
    return t[id] or false
end
local function reaction(f)
    local t = cached("me", "reps", function()
        local out = {}
        for _, x in ipairs(me().reputations or {}) do if x.id then out[x.id] = x.reaction or 0 end end
        return out
    end)
    return t[f]
end
local function equipped(item)
    local t = cached("me", "equip", function()
        local out = {}
        for s = 1, 19 do local id = R(GetInventoryItemID, "player", s) if id then out[id] = true end end
        return out
    end)
    return t[item] or false
end
-- point de vol connu : relevé de l'app, ou carte d'un maître de vol ouverte depuis
local function taxi(n)
    local t = cached("me", "taxi", function()
        local out = {}
        for k in pairs(plan and plan.taxi or {}) do out[k] = true end
        for _, l in pairs(type(me().taxiMaps) == "table" and me().taxiMaps or {}) do for _, id in ipairs(type(l) == "table" and l or {}) do out[id] = true end end
        return out
    end)
    return t[n] or false
end
-- place libre et valeur du butin gris des sacs
local function bagInfo()
    return cached("me", "bags", function()
        local C, out = NS("C_Container"), { free = 0, junk = 0 }
        for b = 0, 4 do
            local n, genre = R(C.GetContainerNumFreeSlots, b)
            if (genre or 0) == 0 then out.free = out.free + (n or 0) end -- carquois, sac d'âmes, sac de métier : pas de place pour le butin
            for s = 1, R(C.GetContainerNumSlots, b) or 0 do
                local it = R(C.GetContainerItemInfo, b, s)
                if type(it) == "table" and not issecret(it.quality) and it.quality == 0 and it.itemID then
                    local price = select(11, R(NS("C_Item").GetItemInfo or GetItemInfo, it.itemID))
                    out.junk = out.junk + (price or 0) * (it.stackCount or 1)
                end
            end
        end
        return out
    end)
end
local function gold(c)
    local g, s, u = floor(c / 10000), floor(c % 10000 / 100), floor(c % 100)
    local t = {}
    if g > 0 then t[#t + 1] = g .. " po" end
    if s > 0 then t[#t + 1] = s .. " pa" end
    if u > 0 or #t == 0 then t[#t + 1] = u .. " pc" end
    return table.concat(t, " ")
end

---------------------------------------------------------------------------
-- Plan chargé et progression (gardée dans BigiToolsDB : l'app la relit après chaque /reload)
---------------------------------------------------------------------------
local data, byIndex, run -- plan du perso, guide suivi, étapes par numéro, progression
local visited, deferred, behindS = {}, {}, {}
local cur

local function Open(guide)
    plan = guide
    visited, deferred, behindS, byIndex, cur = {}, {}, {}, {}, nil
    if not plan then return end
    for _, st in ipairs(plan.steps) do byIndex[st.i] = st end
    local c = me()
    c.guideRuns = type(c.guideRuns) == "table" and c.guideRuns or {}
    run = c.guideRuns[plan.id]
    -- « revenir » ou « recommencer » dans l'app depuis : elle a le dernier mot
    if type(run) ~= "table" then run = { t = time() } end
    run.done, run.undone, run.hist, run.behind = run.done or {}, run.undone or {}, run.hist or {}, run.behind or {} -- behind : étapes laissées en route
    if plan.at then
        for _, l in ipairs({ run.done, run.undone, run.behind }) do for k, t in pairs(l) do if (tonumber(t) or 0) <= plan.at then l[k] = nil end end end
    end
    c.guideRuns[plan.id] = run
    c.guideCurrent = plan.id
end
-- clé du tableau sauvegardé : texte (« s12 »), pour que l'app ne le lise pas comme une liste à trous
local function K(i) return "s" .. i end
local function isDone(st) return run.done[K(st.i)] ~= nil or (st.d and not ((run.undone[K(st.i)] or 0) > (tonumber(st.d) or 0))) or false end
local function finish(st, why)
    if run.done[K(st.i)] then return end
    run.done[K(st.i)] = time()
    run.undone[K(st.i)] = nil
    run.hist[#run.hist + 1] = st.i
    if #run.hist > 200 then table.remove(run.hist, 1) end
    run.t = time()
    S.lastWhy = why
end

function S.Suit(p, net) data = p and { cur = p, net = net } or nil Open(p) S.reopened = nil end
function S.Plan() return plan end
function S.Age() return data and data.t end

---------------------------------------------------------------------------
-- L'étape vaut-elle maintenant ? nil = oui, "hide" = cachée, "skip" = passée pour de bon
---------------------------------------------------------------------------
local function cmp(v, op, n)
    if op == ">=" then return v >= n elseif op == "<=" then return v <= n elseif op == ">" then return v > n elseif op == "<" then return v < n end
    return v == n
end
local function any(l, fn) for _, q in ipairs(l) do if fn(q) then return true end end return false end
local function all(l, fn) for _, q in ipairs(l) do if not fn(q) then return false end end return true end
-- XP pour passer au niveau suivant (niveaux 1 à 59), comme dans l'app : sert quand le niveau visé n'est pas le tien
local function xpReached(l, x)
    local lv, c, m = level(), xp(), xpMax()
    if x < 0 then return lv >= l or (lv == l - 1 and c >= m + x) end
    if x >= 1 then return lv > l or (lv == l and c >= x) end
    return lv > l or (lv == l and c >= m * x)
end
local function when(w)
    local t = w.t
    if t == "zone" then if not mapID() then return nil end return mapID() == w.m
    elseif t == "subzone" then if not subzone() then return nil end return subzone() == w.nm
    elseif t == "on" then return any(w.q, onQ)
    elseif t == "comp" then return any(w.q, complete)
    elseif t == "tin" then return any(w.q, turned)
    elseif t == "avail" then return all(w.q, function(q) return not turned(q) and not onQ(q) end) and (not w.n or level() >= w.n)
    elseif t == "done" then
        local st = byIndex[w.i]
        return run.done[K(w.i)] ~= nil or (st and (isDone(st) or behindS[w.i])) or false
    elseif t == "has" then return count(w.id) >= w.n
    elseif t == "level" then return cmp(level(), w.op, w.n)
    elseif t == "money" then return cmp(money(), w.op, w.n)
    elseif t == "skill" then return rank(w.id) >= w.n
    elseif t == "taxi" then return taxi(w.n)
    elseif t == "rep" then return (reaction(w.f) or 0) >= w.n
    elseif t == "knows" then return knows(w.s, w.nm) or recipe(w.s)
    elseif t == "equipped" then return equipped(w.id)
    elseif t == "bound" then return bind() == w.nm
    elseif t == "cd" then return hearthLeft() > 0 end
    return nil
end
local function shown(st)
    for _, c in ipairs(st.c or {}) do
        local k = c.k
        if k == "skip" then return "skip"
        elseif k == "maxlevel" then if level() > c.n then return "skip" end
        elseif k == "xpskip" then if xpReached(c.l, c.xp) == not c.rev then return "skip" end
        elseif k == "on" then if not all(c.q, onQ) then return "hide" end
        elseif k == "noton" then if any(c.q, onQ) then return "hide" end
        elseif k == "tin" then if not all(c.q, turned) then return "hide" end
        elseif k == "nottin" then if any(c.q, turned) then return "hide" end
        elseif k == "comp" then if not all(c.q, complete) then return "hide" end
        elseif k == "notcomp" then if any(c.q, complete) then return "hide" end
        elseif k == "item" then if not cmp(count(c.id), c.op or ">=", c.n) then return "hide" end
        elseif k == "spell" then if not knows(c.s, c.nm) then return "hide" end
        elseif k == "zskip" then if mapID() and any(c.z, function(z) return z == mapID() end) == not c.inv then return "skip" end
        elseif k == "szskip" then if subzone() and (subzone() == c.nm) == not c.inv then return "skip" end
        elseif k == "bskip" then if bind() ~= "" and (bind() == c.nm) == not c.inv then return "skip" end
        elseif k == "cdskip" then if (c.op == "<" and hearthLeft() < c.n) or (c.op ~= "<" and hearthLeft() > c.n) then return "skip" end
        elseif k == "skskip" then if (rank(c.id) >= c.n) == not c.below then return "skip" end
        elseif k == "mskip" then if money() < c.n then return "skip" end
        elseif k == "repskip" then if (reaction(c.f) or 0) >= c.n then return "skip" end
        elseif k == "sec" then if rank(c.id) >= c.n and not any(c.learn, function(s) return not recipe(s) and not knows(s) end) then return "hide" end
        elseif k == "w" then
            local r = when(c)
            if r ~= nil and (r and true or false) == (c.neg or false) then return "hide" end
        end
    end
end

---------------------------------------------------------------------------
-- Une action du guide, maintenant : faite ? vérifiable par le jeu ? progression
---------------------------------------------------------------------------
local pos -- { c, X, Y } : continent, nord, ouest (yards)
local function dist(a) if not pos or not a or a.c ~= pos.c then return huge end local x, y = a.X - pos.X, a.Y - pos.Y return sqrt(x * x + y * y) end
-- passage sur un lieu : arrivé, resté au moins 5 s, reparti = fait (pour ce que le jeu ne peut pas confirmer)
local DWELL = 5
local function visit(k, d, r, now, vol) -- vol : l'étape est de prendre un vol d'ici, en être parti en vol suffit
    local v = visited[k]
    if v and v.left then return end
    if d < r then
        if not v then v = { first = now } visited[k] = v end
        v.last, v.here = now, true
    elseif v and v.here and d > 30 then
        if v.last - v.first >= DWELL or vol and UnitOnTaxi and UnitOnTaxi("player") then v.left = true v.here = nil else visited[k] = nil end
    end
end
local function qname(q) local x = plan.quests and plan.quests[q] return x and x.n or R(NS("C_QuestLog").GetTitleForQuestID, q) or ("quête " .. q) end
-- lieu d'une action ; plusieurs possibles (maîtres, marchands…) : le plus proche, gardé tant qu'un autre n'est pas deux fois plus près
local function place(a, key)
    if not a.cs then return a.at end
    if not pos then return a.cs[1] end
    local best, bd
    for _, c in ipairs(a.cs) do local d = dist(c) if not best or d < bd then best, bd = c, d end end
    local kept = visited[key]
    if kept and kept.pick and not (bd <= dist(kept.pick) / 2 and bd < dist(kept.pick)) then best = kept.pick end
    visited[key] = { pick = best }
    return best
end

-- zone de chasse (a.mz : points d'apparition des mobs de l'objectif, calculés par l'app) : le point le plus proche du joueur,
-- gardé tant qu'un autre n'est pas deux fois plus près (la flèche ne saute pas d'un mob à l'autre)
local function huntSpot(a, key, c)
    if not pos or pos.c ~= c or not a.mz then return nil end
    local best, bd, bn
    for _, m in ipairs(a.mz) do
        local p = m.p
        for k = 1, #p - 1, 2 do
            local d = sqrt((p[k] - pos.X) ^ 2 + (p[k + 1] - pos.Y) ^ 2)
            if not best or d < bd then best, bd, bn = { c = c, X = p[k], Y = p[k + 1], r = 30 }, d, m.n end
        end
    end
    local kept = visited[key]
    if kept and kept.pick and not (bd <= dist(kept.pick) / 2) then best, bn = kept.pick, kept.hn end
    visited[key] = { pick = best, hn = bn }
    return best, bn
end

local function evalAct(st, a, n)
    local t, q, e = a.t, a.q, { a = a, act = a.t, text = a.x, quest = a.q, info = a.info, travel = a.tr, opt = a.opt, kind = a.kd }
    e.at = place(a, st.i .. "#" .. n .. "=c")
    local function done(d) e.done, e.check = d and true or false, true end
    if a.pa and t == "complete" then e.done, e.check, e.text = true, true, "" return e end -- quête passée dans l'app
    if t == "accept" then
        done(a.pa or onQ(q) or turned(q))
        local info = plan.quests and plan.quests[q]
        if not e.done and info then
            -- l'autre quête du choix : rendue, celle-ci est fermée pour de bon ; seulement dans le journal, elle revient si l'autre est abandonnée
            if info.cl and any(info.cl, function(x) return onQ(x) or turned(x) end) then
                e.done, e.missing, e.explicit, e.text = true, q, (any(info.cl, turned) or info.bc and onQ(info.bc)) and true or false, "" return e
            end
            if info.l and level() < info.l then e.done, e.missing, e.notYet, e.text = true, q, ("« %s » (niveau %d)"):format(info.n, info.l), "" return e end
            if plan.known and a.pre then
                for _, p in ipairs(a.pre) do
                    if not turned(p) and not onQ(p) then e.done, e.missing, e.notYet, e.text = true, q, ("« %s » (après « %s »)"):format(info.n, qname(p)), "" return e end
                end
            end
        end
    elseif t == "turnin" then
        done(a.pa or turned(q))
        if not e.done and onQ(q) and not complete(q) then -- pas finie : on la finit d'abord, là où le guide la faisait faire
            for k, o in ipairs(objs(q)) do
                if o and o.need > 0 and o.have < o.need then
                    local f = a.f and a.f[k]
                    local said = o.text and o.text ~= "" and o.text:gsub("%s*:?%s*%d+/%d+%s*", " "):gsub("%s+$", "") or ("« " .. qname(q) .. " »")
                    e.text, e.prog, e.act, e.finish = f and f.x or ("Terminer d'abord : " .. said), o, "complete", true
                    f = f or (a.f and a.f[1]) -- objectif que la base ne connaît pas : au moins le lieu de la quête
                    if f and f.at then e.at = f.at end
                    break
                end
            end
        end
    elseif t == "complete" then
        local o = obj(q, a.o or 1)
        if not a.o then -- la quête entière : tous ses objectifs comptent, le premier qui manque est montré
            for k, x in ipairs(objs(q)) do
                if x and not x.done then
                    if k > 1 and x.text and x.text ~= "" then e.text = x.text:gsub("%s*:?%s*%d+/%d+%s*", " "):gsub("%s+$", "") end
                    o = x
                    break
                end
            end
        end
        done(turned(q) or complete(q) or (o and o.done))
        if o and o.need > 0 then e.prog = o end
        if not e.done and a.mz then
            local c = (e.at and e.at.c) or (st.g and st.g.c)
            local spot, mob = huntSpot(a, st.i .. "#" .. n .. "=h", c)
            if spot then e.at, e.hunt = spot, mob end
        end
    elseif t == "xp" then
        done(xpReached(a.l, a.xp or 0) == not a.rev)
        if a.xp and a.xp > 0 and a.xp < 1 then e.prog = { have = level() == a.l and floor(xp() / max(1, xpMax()) * 100) or 0, need = floor(a.xp * 100 + 0.5), unit = " %" }
        elseif not a.xp then e.prog = { have = level(), need = a.l } end
    elseif t == "money" then
        done(money() >= a.n)
        e.ready = money() + bagInfo().junk >= a.n
        if e.ready then e.text = ("Butin suffisant : le vendre pour obtenir %s"):format(gold(a.n))
        else e.text = ("Réunir %s (actuellement %s, butin gris compris)"):format(gold(a.n), gold(money() + bagInfo().junk)) end
    elseif t == "collect" or t == "buy" or t == "auction" then
        done(count(a.it) >= a.n or (t == "collect" and a.fq and turned(a.fq)))
        e.prog = { have = count(a.it), need = a.n }
    elseif t == "craft" then
        if a.u then done(rank(a.sk) >= a.u) e.prog = { have = max(0, rank(a.sk)), need = a.u }
        else done(count(a.it) >= a.n) e.prog = { have = count(a.it), need = a.n } end
    elseif t == "train" then e.done = knows(a.sp, a.nm) e.check = e.done
    elseif t == "spec" then e.done = knows(a.sp) e.check = e.done
    elseif t == "learn" then e.done = recipe(a.sp) or (a.mk and recipe(-a.mk)) or knows(a.sp) or false e.check = e.done
    elseif t == "trainer" then
        if a.sk then local s = skill(a.sk) done(s and (not a.mx or (s.max or 0) >= a.mx)) end
    elseif t == "vendor" then e.vendor = true
    elseif t == "skill" then
        local v = max(0, rank(a.sk))
        if a.below then done(v < a.n) else done(v >= a.n) end
        e.prog = { have = v, need = a.n }
    elseif t == "rep" then done((reaction(a.fa) or 0) >= a.n)
    elseif t == "fp" then e.done = a.nd and taxi(a.nd) or false e.check = e.done
    elseif t == "home" then e.done = a.loc ~= nil and bind() == a.loc e.check = e.done
    elseif t == "hs" then e.hs = true
    elseif t == "use" or t == "interact" then
        local o = obj(q, a.o)
        if q and (turned(q) or complete(q) or (o and o.done)) then done(true) e.text = ""
        elseif o then e.check = true if o.need > 0 then e.prog = o end end
    elseif t == "zone" then e.done = mapID() and any(a.z, function(z) return z == mapID() end) or false e.check = e.done
    elseif t == "subzone" then e.done = a.loc ~= nil and subzone() == a.loc e.check = e.done
    elseif t == "equip" then e.done = equipped(a.it) e.check = e.done
    elseif t == "destroy" then done(count(a.it) == 0)
    elseif t == "abandon" then done(not onQ(q)) end
    return e
end

---------------------------------------------------------------------------
-- Recherche de l'étape en cours
---------------------------------------------------------------------------
local QACT = { accept = true, complete = true, turnin = true, collect = true, use = true, interact = true }
local CHECKED = { xp = true, skill = true, money = true, rep = true, collect = true, buy = true, auction = true, craft = true, learn = true, equip = true, trainer = true }
local QUESTY = { accept = true, turnin = true, complete = true, collect = true }
local function qidOf(a) return a.q or a.fq end
-- première étape où le guide fait prendre chaque quête
local function firstAccept(q)
    if not plan.first then
        plan.first = {}
        for _, st in ipairs(plan.steps) do for _, a in ipairs(st.a or {}) do if a.t == "accept" and a.q and not plan.first[a.q] then plan.first[a.q] = st.i end end end
    end
    return plan.first[q] or huge
end
-- action de quête déjà derrière le joueur (étape d'avant la progression du joueur)
local function questDone(a, i)
    local q = qidOf(a)
    local on, skipped = onQ(q), firstAccept(q) < i
    if a.t == "accept" or ((a.t == "use" or a.t == "interact") and not a.o) then return on or turned(q) end
    if a.t == "turnin" then return turned(q) or (not on and skipped) end
    if a.t == "collect" and a.it and count(a.it) >= (a.n or 1) then return true end
    local o = obj(q, a.o)
    if o and o.done then return true end
    if not on then return turned(q) or skipped end
    return turned(q) or complete(q) or allObjs(q)
end
-- quête ni au journal ni rendue : ses objectifs et son rendu ne comptent pas
local function absent(a, accepts)
    local q = a.q
    if not q or accepts[q] or onQ(q) or turned(q) then return false end
    return a.t == "complete" or a.t == "turnin" or ((a.t == "use" or a.t == "interact") and a.o ~= nil) or ((a.t == "use" or a.t == "interact" or a.t == "collect") and a.e) or false
end
local function evalStep(st)
    local accepts, stepQ, out = {}, {}, {}
    for _, a in ipairs(st.a or {}) do if a.t == "accept" then accepts[a.q] = true end end
    for _, a in ipairs(st.a or {}) do if a.q and QACT[a.t] then stepQ[#stepQ + 1] = a end end
    local orphan = #stepQ > 0 and all(stepQ, function(a) return absent(a, accepts) end) and stepQ[1].q or nil
    local qDone, qSeen, qAbs = true, false, true
    for _, a in ipairs(stepQ) do
        if a.t ~= "accept" then
            qSeen = true
            local ab, o = absent(a, accepts), obj(a.q, a.o)
            if not ab then qAbs = false end
            if not (turned(a.q) or complete(a.q) or (o and o.done) or ab) then qDone = false end
        end
    end
    local stepQDone = qSeen and qDone and not qAbs
    for n, a in ipairs(st.a or {}) do
        local e
        local useIt = a.t == "use" or a.t == "interact"
        if absent(a, accepts) then e = { check = true, done = true, missing = a.q, explicit = a.s, text = "", act = a.t, quest = a.q }
        elseif orphan and not a.q and useIt then e = { check = true, done = true, missing = orphan, text = "", act = a.t }
        elseif a.si and any(a.si, function(q) return onQ(q) or turned(q) end) then e = { check = true, done = true, text = "", act = a.t }
        elseif useIt and not a.q and stepQDone then e = { check = true, done = true, text = "", act = a.t }
        else e = evalAct(st, a, n) end
        out[#out + 1] = e
    end
    -- quête pas encore disponible : ses objectifs et son rendu, dans la même étape, ne sont pas demandés non plus
    local ny
    for _, e in ipairs(out) do if e.notYet then ny = ny or {} ny[e.missing] = true end end
    if ny then for _, e in ipairs(out) do if not e.notYet and e.quest and ny[e.quest] and (e.act == "complete" or e.act == "turnin") then e.done, e.check, e.text, e.missing, e.nyDep = true, true, "", e.quest, true end end end
    return out
end
local function firstOpen(acts) -- objectif pas fini le plus proche, les quêtes d'abord
    local best, bp, bd
    for _, e in ipairs(acts) do
        if e.at and not e.done and not e.info then
            local p, d = QUESTY[e.act] and 0 or 1, pos and dist(e.at) or 0
            if not best or p < bp or (p == bp and d < bd) then best, bp, bd = e, p, d end
        end
    end
    return best
end
-- lieux d'une étape (pour savoir si le joueur est déjà plus loin)
local function locsOf(st)
    local l = {}
    for _, a in ipairs(st.a or {}) do if a.at then l[#l + 1] = a.at end end
    if st.g then l[#l + 1] = st.g end
    return l
end

-- quêtes à PRENDRE ici, loin du joueur, alors qu'une quête d'une étape suivante est déjà prise ou rendue : laissées en route
local function leftBehind(idx, st, acts, tg)
    if not pos then return false end
    local pend, takenHere = {}, {}
    for _, e in ipairs(acts) do if not e.info and not e.done and not e.opt then pend[#pend + 1] = e end end
    if #pend == 0 or not all(pend, function(e) return e.act == "accept" end) then return false end
    for _, a in ipairs(st.a) do if a.t == "accept" then takenHere[a.q] = true end end
    local loc0 = pend[1].at or tg
    local function apart(l) return not loc0 or l.c ~= loc0.c or sqrt((l.X - loc0.X) ^ 2 + (l.Y - loc0.Y) ^ 2) > 1500 end
    local ahead, there = false, false
    for j = idx + 1, #plan.steps do
        local sj = plan.steps[j]
        if sj.i >= st.i + 16 or ahead then break end
        local locs = locsOf(sj)
        if any(locs, apart) then
            for _, a in ipairs(sj.a or {}) do
                if a.q and not takenHere[a.q] and ((a.t == "accept" and (onQ(a.q) or turned(a.q))) or (a.t == "turnin" and turned(a.q))) then ahead = true break end
            end
            if ahead then there = any(locs, function(l) return apart(l) and dist(l) <= 600 end) end
        end
    end
    if ahead and there and not run.behind[K(st.i)] then run.behind[K(st.i)] = time() end
    local known = run.behind[K(st.i)] ~= nil
    if not (ahead and (there or known)) then return false end
    return all(pend, function(e) local l = e.at or tg return not l or dist(l) > (known and 200 or 600) end)
end

-- Où en est-il dans ce guide ? Renvoie la première et la dernière étape « derrière lui ».
--  - étapes enregistrées faites : la plus loin ;
--  - reprise (guide pas suivi jusqu'ici, mais des quêtes déjà faites) : la quête faite la plus loin qui en a une autre, à une autre
--    étape, parmi les 20 d'avant, si au moins 15 % des quêtes jusque-là sont faites (mêmes seuils que l'app).
local function progress() -- 3e valeur : fin de la reprise seule
    local top = -1
    for _, st in ipairs(plan.steps) do if st.i > top and isDone(st) then top = st.i end end
    local ek, first, last = plan.ek or {}, -1, -1
    local n, ok, at = floor(#ek / 3), {}, {}
    for j = 1, n do
        local q = ek[j * 3]
        at[j] = ek[j * 3 - 2]
        ok[j] = turned(q) or (ek[j * 3 - 1] == 1 and onQ(q)) or false
    end
    for j = 1, n do
        if ok[j] then
            if first < 0 then for m = max(1, j - 20), min(n, j + 20) do if ok[m] and at[m] ~= at[j] then first = at[j] break end end end
            for m = max(1, j - 20), j - 1 do if ok[m] and at[m] ~= at[j] then last = max(last, at[j]) break end end
        end
    end
    if last >= 0 then
        local upto, done = 0, 0
        for j = 1, n do if at[j] <= last then upto = upto + 1 if ok[j] then done = done + 1 end end end
        if done / upto >= 0.15 and top < first then return first, max(last, top), last end
    end
    return -1, top, -1
end
-- étape « en même temps que… jusqu'à X » : derrière le joueur seulement une fois X passée
local function limite(idx, st)
    if not st.cw or st.cw == "next" then return st.i end
    if st.cwi == nil then
        st.cwi = st.i
        for j = idx + 1, #plan.steps do if plan.steps[j].lb == st.cw then st.cwi = plan.steps[j].i break end end
    end
    return st.cwi
end

S.Progress = function() return progress() end -- diagnostic (tests)
local function walk(now)
    local side, notYet, leftQ, jumpTo = {}, {}, {}, nil
    local engagedFrom, behindTo, engagedTo = progress()
    behindS = {}
    for idx, st in ipairs(plan.steps) do
        local i = st.i
        repeat -- « break » = étape suivante
            if jumpTo then if st.lb ~= jumpTo then break end jumpTo = nil end
            if st.hid or isDone(st) then break end
            local sh = shown(st)
            if sh == "skip" then finish(st, "condition du guide remplie") break end
            if sh then break end
            if (i < engagedTo or limite(idx, st) < behindTo) and i ~= S.reopened then -- derrière la progression du joueur : seules les quêtes encore à faire et ce que le jeu peut vérifier restent
                local ok = true
                for n, a in ipairs(st.a or {}) do
                    if qidOf(a) and QACT[a.t] then if not questDone(a, i) then ok = false end
                    elseif CHECKED[a.t] and not qidOf(a) then local e = evalAct(st, a, n) if e.check and not e.done then ok = false end end
                end
                if ok then behindS[i] = true break end
                if i < engagedFrom then -- avant la première quête faite : celles jamais prises sont laissées en route
                    local only, pend = true, {}
                    for _, a in ipairs(st.a or {}) do if qidOf(a) and QACT[a.t] then if a.t ~= "accept" then only = false elseif not onQ(a.q) and not turned(a.q) then pend[#pend + 1] = a.q end end end
                    if only and #pend > 0 then for _, q in ipairs(pend) do leftQ[#leftQ + 1] = qname(q) end break end
                end
            end
            if st.sk then
                for _, s in ipairs(st.sk) do
                    local r = true
                    if s.w then r = when(s.w) if r ~= nil then r = (r and true or false) ~= (s.w.neg or false) end end
                    if r then jumpTo = s.to break end
                end
                if jumpTo then break end
            end
            if not st.a and not st.g then break end
            local acts = evalStep(st)
            -- quêtes de l'étape absentes du journal : cachée, pas enregistrée (elle revient si la quête apparaît)
            local anyMiss, allMiss, allExpl = false, #acts > 0, true
            for _, e in ipairs(acts) do
                if e.missing then anyMiss = true if not e.explicit then allExpl = false end elseif not e.info then allMiss = false end
                if e.notYet then notYet[#notYet + 1] = e.notYet end
            end
            if anyMiss and allMiss then if allExpl then finish(st, "ne concerne pas ce personnage") end break end
            local later = {}
            for k = #acts, 1, -1 do
                if acts[k].notYet then later[#later + 1] = acts[k] end
                if acts[k].text == "" then table.remove(acts, k) end
            end
            local vendorOnly, other = false, false
            for _, e in ipairs(acts) do if e.vendor then vendorOnly = true elseif not e.info and not e.done then other = true end end
            local vendorSkip = vendorOnly and not other and bagInfo().free > 4
            if pos then
                for n, e in ipairs(acts) do
                    if e.at and not e.check and not e.info and not e.done then
                        local vk = i .. "#" .. n
                        visit(vk, dist(e.at), max(12, e.at.r or 10), now, e.act == "fly")
                        if visited[vk] and visited[vk].left then e.done = true end
                    end
                end
            end
            local best = firstOpen(acts)
            local tg = best and best.at or st.g
            if not tg then for _, e in ipairs(acts) do if e.at then tg = e.at break end end end
            if tg and pos then visit(i .. "", dist(tg), max(10, tg.r or 8), now, any(acts, function(e) return e.act == "fly" end)) end
            local pureGoto = true
            for _, e in ipairs(acts) do if not e.info and not e.travel then pureGoto = false end end
            local v = visited[i .. ""]
            if not tg and pos then -- sans point sur la carte (pierre de foyer, vol…) : faite une fois loin d'où elle a été montrée
                if not visited[i .. "@"] then visited[i .. "@"] = { c = pos.c, X = pos.X, Y = pos.Y }
                elseif dist(visited[i .. "@"]) > (any(acts, function(e) return e.hs end) and hearthLeft() == 0 and bind() ~= subzone() and 800 or 150) then v = { left = true } visited[i .. ""] = v end
            end
            local left, hereNow = v and v.left or false, v ~= nil
            local moneyDone, allDone = false, true
            for _, e in ipairs(acts) do
                if e.kind == "money" and e.done then moneyDone = true end
                if not e.info then
                    if e.check then if not e.done then allDone = false end
                    elseif not e.opt and not (e.done or (e.travel and hereNow) or (not e.at and left)) then allDone = false end
                end
            end
            if pureGoto then allDone = hereNow or not tg end
            if moneyDone or allDone or vendorSkip then
                for _, e in ipairs(later) do deferred[e.missing] = e.a.pre or true end
                finish(st, pureGoto and "arrivé sur place" or "fait")
                for k = #side, 1, -1 do -- « en même temps que » : fini avec celle-ci
                    if side[k].until_ == "next" or (st.lb and side[k].until_ == st.lb) then finish(side[k].st, "fait en chemin") table.remove(side, k) end
                end
                break
            end
            if st.cw then side[#side + 1] = { st = st, acts = acts, tg = tg, until_ = st.cw } break end
            if leftBehind(idx, st, acts, tg) then
                for _, e in ipairs(acts) do if e.act == "accept" and not e.done then leftQ[#leftQ + 1] = qname(e.quest) end end
                break
            end
            return { st = st, acts = acts, tg = tg, side = side, idx = idx, notYet = notYet, left = leftQ }
        until true
    end
    return nil
end

-- Argent à réunir en tuant des monstres (étape « en chemin ») :
local function mobsOf(st) local m, l = {}, {} for _, a in ipairs(st.a or {}) do if a.mb and not m[a.mb] then m[a.mb] = true l[#l + 1] = a.mn or a.mb end end return m, l end
local function hasMob(st, mobs) return any(st.a or {}, function(a) return a.mb ~= nil and mobs[a.mb] ~= nil end) end
-- une quête plus loin demande ces monstres et n'est pas prise : l'étape qui la donne (tués avant, ils ne compteraient pas)
local function questFirst(idx, mobs)
    local from = plan.steps[idx].i
    for j = idx + 1, #plan.steps do
        local st = plan.steps[j]
        if st.i >= from + 40 then return end
        if not st.hid and hasMob(st, mobs) and not shown(st) then
            for _, a in ipairs(st.a) do
                if a.t == "complete" and not a.pa and not onQ(a.q) and not turned(a.q) then
                    for k = idx + 1, j - 1 do
                        local s2 = plan.steps[k]
                        if not s2.hid and not shown(s2) then for _, b in ipairs(s2.a or {}) do if b.t == "accept" and b.q == a.q then if isDone(s2) then return end return s2, a.q end end end
                    end
                    break
                end
            end
        end
    end
end
-- une quête du journal compte ces monstres : sa progression, et où elle se rend
local function questCounting(idx, mobs)
    local from = plan.steps[idx].i
    for j = idx + 1, #plan.steps do
        local st = plan.steps[j]
        if st.i >= from + 40 then return end
        if hasMob(st, mobs) then
            for _, a in ipairs(st.a) do
                if a.t == "complete" and onQ(a.q) then
                    local o, turn = obj(a.q, a.o or 1), nil
                    for k = j, #plan.steps do for _, b in ipairs(plan.steps[k].a or {}) do if b.t == "turnin" and b.q == a.q and not turn then turn = plan.steps[k].g end end if turn then break end end
                    return { q = a.q, o = o, done = complete(a.q) or (o and o.done) or false, turn = turn }
                end
            end
        end
    end
end

-- première consigne de l'étape d'après (aperçu « Ensuite »)
local function peek(c)
    for j = c.idx + 1, min(#plan.steps, c.idx + 25) do
        local st = plan.steps[j]
        if not st.hid and not st.cw and not isDone(st) and not shown(st) then
            local keep = visited -- l'aperçu ne compte pas comme un passage
            visited = {}
            local acts = evalStep(st)
            visited = keep
            for _, e in ipairs(acts) do if not e.done and not e.info and e.text ~= "" then return e.text end end
            if #acts == 0 and st.gx then return st.gx end
        end
    end
end

local function line(e) return { text = e.text, have = e.prog and e.prog.have, need = e.prog and e.prog.need, unit = e.prog and e.prog.unit, act = e.act, quest = e.quest, npc = not e.finish and e.a and (e.a.np or (e.a.cs and e.at and e.at.nm)) or nil } end

-- À appeler régulièrement (2 fois par seconde). now : secondes ; p : { c, X, Y } ou nil (donjon, position cachée).
-- Renvoie l'étape en cours : { i, lines, also, target, zone, notes, next, route } ; { finished = true } à la fin ; nil sans guide.
function S.Tick(now, p)
    if not plan then return nil end
    memo, pos = {}, p
    for _ = 1, 2 do
        cur = walk(now)
        if cur then break end
        if data and data.next and plan ~= data.next then Open(data.next) else break end -- guide fini : on enchaîne
    end
    if not cur then S.state = { finished = true, guide = plan.title } return S.state end
    local st, tg, main, waiting, ready, feeder = cur.st, cur.tg, {}, nil, nil, nil
    for _, e in ipairs(cur.acts) do if not e.info and not e.done then main[#main + 1] = e if e.kind == "money" then if e.ready then ready = e else waiting = e end end end end
    if waiting or ready then for _, s in ipairs(cur.side) do if s.tg and any(s.acts, function(e) return e.kind == "mob" end) then feeder = s break end end end
    local out = { i = st.i, guide = plan.title, total = #plan.steps, index = cur.idx, lines = {}, also = {}, notes = {}, route = st.rt, nt = st.nt, zone = st.z }
    local seen = {}
    local function add(t, e) if e.text ~= "" and not seen[e.text] then seen[e.text] = true t[#t + 1] = line(e) end end
    local extra -- consigne ajoutée à la fin
    if feeder and ready and not waiting then -- butin suffisant : ces monstres comptent-ils pour une quête qu'on rend juste à côté ?
        local mobs, names = mobsOf(feeder.st)
        local c = questCounting(cur.idx, mobs)
        if c and not c.done and c.turn and tg and c.turn.c == tg.c and sqrt((c.turn.X - tg.X) ^ 2 + (c.turn.Y - tg.Y) ^ 2) < 80 then
            tg, out.route, out.nt, out.zone = feeder.tg, nil, nil, feeder.st.z
            add(out.lines, { text = ("Terminer « %s » : tuer encore des %s"):format(qname(c.q), table.concat(names, ", ")), prog = c.o, act = "complete", quest = c.q })
            add(out.lines, { text = "Ensuite : rendre la quête et vendre le butin au même endroit" })
            main = {}
        end
        feeder, cur.noMobs = nil, true
    elseif feeder and waiting then
        local mobs, names = mobsOf(feeder.st)
        local s2, q = questFirst(cur.idx, mobs)
        if s2 then
            local acts = evalStep(s2)
            local best = firstOpen(acts)
            cur.vu = s2 -- « Fait » porte sur l'étape montrée
            st, tg, main, feeder = s2, best and best.at or s2.g, {}, nil
            cur.side, cur.acts = {}, acts
            out.i, out.route, out.nt, out.zone, out.promoted = s2.i, s2.rt, s2.nt, s2.z, true
            for _, e in ipairs(acts) do if not e.info and not e.done then main[#main + 1] = e end end
            extra = { text = ("Ensuite, tuer : %s. Ils compteront pour « %s » et leur butin paiera les sorts."):format(table.concat(names, ", "), qname(q)) }
        end
    end
    if #out.lines > 0 then -- déjà rempli
    elseif feeder then -- il manque de l'argent : d'abord les monstres indiqués « en chemin »
        tg, out.route, out.nt, out.zone = feeder.tg, nil, nil, feeder.st.z
        for _, e in ipairs(feeder.acts) do if e.kind == "mob" then add(out.lines, e) end end
        add(out.lines, waiting)
        for _, e in ipairs(main) do if e ~= waiting then add(out.lines, e) end end
    else
        local best = firstOpen(cur.acts)
        if best then add(out.lines, best) end -- la consigne que vise la flèche, en premier
        for _, e in ipairs(main) do add(out.lines, e) end
    end
    if extra then add(out.lines, extra) end
    if #out.lines == 0 then out.lines[1] = { text = st.gx or (st.z and "Aller au point indiqué : " .. st.z) or "Aller au point indiqué", act = "goto" } end
    for _, e in ipairs(cur.acts) do if e.a and e.a.free then add(out.also, e) end end
    for _, s in ipairs(cur.side) do if s ~= feeder and not (cur.noMobs and any(s.acts, function(e) return e.kind == "mob" end)) then for _, e in ipairs(s.acts) do if not e.done then add(out.also, e) end end end end
    -- objectif de chasse en tête : la flèche vise le point d'apparition le plus proche, et la minicarte montre la zone
    if not feeder then
        local hb = firstOpen(cur.acts)
        if hb and hb.hunt then tg, out.hunt, out.mz, out.route, out.nt = hb.at, hb.hunt, hb.a.mz, nil, nil end
    end
    if tg then out.target = { c = tg.c, X = tg.X, Y = tg.Y, r = tg.r or 8 } end
    -- quêtes laissées plus tôt faute de niveau ou de quête préalable, prenables maintenant
    for q, pre in pairs(deferred) do
        if onQ(q) or turned(q) then deferred[q] = nil
        else local x = plan.quests and plan.quests[q] if x and (not x.l or level() >= x.l) and not (type(pre) == "table" and any(pre, function(p) return not turned(p) and not onQ(p) end)) then out.notes[#out.notes + 1] = ("Disponible maintenant (laissée plus tôt) : « %s »"):format(x.n) end end
    end
    if #cur.notYet > 0 then out.notes[#out.notes + 1] = "Pas encore disponible, le guide y reviendra : " .. table.concat(cur.notYet, ", ", 1, min(3, #cur.notYet)) end
    if #cur.left > 0 then out.notes[#out.notes + 1] = "Laissée en route : " .. table.concat(cur.left, ", ", 1, min(3, #cur.left)) end
    for _, n in ipairs(st.n or {}) do out.notes[#out.notes + 1] = n end
    out.next = peek(cur)
    S.state = out
    return out
end

-- Chemin vers la cible : pts = { {x, y, hauteur ou nil}, ... }, calculé en jeu (Nav.lua) ou par l'app depuis le lieu de l'étape d'avant.
-- La flèche prend le tronçon le plus proche du joueur, vise le point suivant vers la cible, puis la cible.
function S.Route(pts)
    local X, Y, P, Z = {}, {}, {}, {}
    if not pts or #pts == 0 then return nil end
    -- le dernier point d'abord (parent = la cible, 0), puis en remontant
    for k = #pts, 1, -1 do local n = #X + 1 X[n], Y[n], P[n], Z[n] = pts[k][1], pts[k][2], n - 1, pts[k][3] end
    return { X = X, Y = Y, P = P, Z = Z, pts = pts }
end
local ONROUTE, REJOIN = 70, 160 -- mètres : sur le chemin / assez près pour le rejoindre plutôt que filer tout droit
-- Renvoie le point à viser (X, Y), la distance restante en suivant le chemin, et l'écart au chemin (nil sans chemin).
-- Loin de tout chemin : tout droit.
function S.Aim(p, t, rt)
    local function d(ax, ay, bx, by) return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end
    local direct = d(p.X, p.Y, t.X, t.Y)
    -- à un autre étage que la cible, le chemin compte jusqu'au bout (maître de vol en haut de sa tour)
    local function loin(z) return p.z and z and math.abs(z - p.z) or 0 end
    -- les derniers mètres, tout droit ; mais pas à travers un mur (cible dans une maison, derrière une palissade)
    if not rt or not rt.X or direct < 25 and loin(rt.Z and rt.Z[1]) < 5 and (direct < 4 or not p.vue or p.vue(t.X, t.Y, rt.Z and rt.Z[1])) then return t.X, t.Y, direct end
    local X, Y, P, n = rt.X, rt.Y, rt.P, #rt.X
    local function at(i) if i == 0 then return t.X, t.Y end return X[i], Y[i] end
    if rt.tx ~= t.X or rt.ty ~= t.Y then -- longueur restante de chaque point jusqu'à la cible (parents d'abord)
        local R = { [0] = 0 }
        for i = 1, n do local px, py = at(P[i]) R[i] = d(X[i], Y[i], px, py) + (R[P[i]] or 0) end
        rt.R, rt.tx, rt.ty, rt.e = R, t.X, t.Y, nil
    end
    local R = rt.R
    local function proj(i) -- tronçon i -> parent : point le plus proche du joueur
        local ax, ay = X[i], Y[i]
        local bx, by = at(P[i])
        local vx, vy = bx - ax, by - ay
        local k = max(0, min(1, ((p.X - ax) * vx + (p.Y - ay) * vy) / max(1, vx * vx + vy * vy)))
        local qx, qy = ax + k * vx, ay + k * vy
        return d(p.X, p.Y, qx, qy), qx, qy, k
    end
    -- autre étage que celui du joueur (rampe en colimaçon, pont) : le tronçon compte comme plus loin
    local function ecart(i)
        local dd, _, _, k = proj(i)
        local za = rt.Z and rt.Z[i]
        if not p.z or not za then return dd end
        local zb = rt.Z[P[i]] or za
        return dd + 3 * max(0, math.abs(za + (zb - za) * k - p.z) - 3)
    end
    -- tronçon le plus proche, recherché après un déplacement ; à quelques mètres près, celui qui reste le plus court jusqu'à la cible
    -- (un chemin qui repasse près de lui-même ne renvoie pas en arrière), sauf si un mur ou une marche trop haute l'en sépare
    if not rt.e or not rt.lx or d(p.X, p.Y, rt.lx, rt.ly) > 4 then
        local D, lo = {}, math.huge
        for i = 1, n do local dd = ecart(i) D[i] = dd if dd < lo then lo = dd end end
        local best, score, pres
        for i = 1, n do
            if D[i] <= lo + 8 then
                local dd, qx, qy, k = proj(i)
                local px, py = at(P[i])
                local s = d(qx, qy, px, py) + R[P[i]]
                local z = rt.Z and rt.Z[i]
                if z then z = z + ((rt.Z[P[i]] or z) - z) * k end
                if D[i] == lo then pres = i end
                if (not best or s < score) and (dd < 1.5 or not p.vue or p.vue(qx, qy, z)) then best, score = i, s end
            end
        end
        best = best or pres
        rt.e, rt.lx, rt.ly = best, p.X, p.Y
    end
    local e = rt.e
    local bd, qx, qy, qk = proj(e)
    local za, zb = rt.Z and rt.Z[e], rt.Z and rt.Z[P[e]]
    rt.qx, rt.qy, rt.qz = qx, qy, za and za + ((zb or za) - za) * qk -- point du chemin le plus proche du joueur
    rt.follow, rt.jx, rt.jy = true, nil, nil
    if bd > REJOIN or (bd > ONROUTE and direct < bd * 1.5) then rt.follow = false return t.X, t.Y, direct, bd end
    if bd > ONROUTE then -- à côté du chemin : on le rejoint au plus court
        local px, py = at(P[e])
        rt.jx, rt.jy = qx, qy
        return qx, qy, bd + d(qx, qy, px, py) + R[P[e]], bd
    end
    local i = P[e]
    local x, y = at(i)
    -- un peu à côté du chemin, et le prochain virage derrière un obstacle : le chemin d'abord, trois mètres plus loin si l'on y va droit
    if bd > 0.3 and p.vue and not p.vue(x, y, rt.Z and rt.Z[max(1, i)]) then
        local reste = d(qx, qy, x, y)
        rt.jx, rt.jy = qx, qy
        local f = min(1, 3 / max(reste, 0.01))
        local vx, vy = qx + (x - qx) * f, qy + (y - qy) * f
        if bd > 1.5 and not p.vue(vx, vy, rt.qz) then vx, vy = qx, qy end
        return vx, vy, bd + reste + R[i], bd
    end
    -- un virage tout proche est passé pour viser le suivant, sauf si un mur le cache encore (p.vue)
    while i ~= 0 and loin(rt.Z and rt.Z[i]) < 4 do
        local dd = d(p.X, p.Y, x, y)
        if dd >= 14 then break end
        local sx, sy = at(P[i])
        if dd > 1.5 and p.vue and not p.vue(sx, sy, rt.Z and rt.Z[max(1, P[i])]) then break end
        i, x, y = P[i], sx, sy
    end
    return x, y, d(p.X, p.Y, x, y) + R[i], bd
end

-- Points du chemin que suit la flèche, du joueur à la cible (à appeler après S.Aim, qui a choisi le tronçon) : tracé sur la minicarte.
-- { X, Y, hauteur ou nil } : sans elle, sous une ville souterraine, le tracé serait posé sur la surface.
function S.Trail(p, t, rt)
    local out = { { p.X, p.Y } }
    if rt and rt.X and rt.e and rt.follow then
        local X, Y, P, Z = rt.X, rt.Y, rt.P, rt.Z or {}
        -- la hauteur du joueur, pas celle d'un point voisin : elle dit l'étage à qui lit ce tracé
        out[1][3] = p.z or rt.qz or Z[rt.e]
        if rt.jx then out[#out + 1] = { rt.jx, rt.jy, rt.qz or Z[rt.e] } end
        local i, n = P[rt.e], 0
        while i and i ~= 0 and n < 3000 do out[#out + 1] = { X[i], Y[i], Z[i] } i = P[i] n = n + 1 end
    end
    out[#out + 1] = { t.X, t.Y, out[#out][3] }
    return out
end

-- Trajet le plus rapide vers la cible, même modèle que l'app (engine\src\travel.js route) : vols connus, bateaux, zeppelins, portails,
-- pierre de foyer (prête, liée là), téléportations. Marches : vrais trajets calculés par l'app entre points du réseau (net.g) et entre
-- la cible de l'étape et ces points (nt) ; seule la marche depuis la position du joueur est estimée (vol d'oiseau × 1,3). Réseau : plan.net.
-- Renvoie la 1re étape : { c, X, Y, text } (point à rejoindre ; text = ce qu'on y prend), { now = true, text } (pierre, téléportation),
-- nil (aller droit à la cible).
local reseau -- points, liaisons et marches du réseau : préparés une fois par plan
local SOL = { nil, nil, "sol" }
local best, prev, how, done = {}, {}, {}, {}
local function prepare(net)
    local R = { net = net, N = {}, adj = {}, GP = {} }
    for k, n in ipairs(net.n or {}) do R.N[k + 2] = { c = n.c, X = n.X, Y = n.Y, i = n.i or 0, n = n.n, t = n.t } end
    for _, e in ipairs(net.e or {}) do local u, L = e[1] + 2, nil L = R.adj[u] if not L then L = {} R.adj[u] = L end L[#L + 1] = { e[2] + 2, e[3], e[4], e[5] } end
    local g, GP = net.g or {}, R.GP
    for k = 1, #g - 2, 3 do
        local a, b, y = g[k] + 2, g[k + 1] + 2, g[k + 2]
        GP[a] = GP[a] or {} GP[b] = GP[b] or {}
        GP[a][b] = y -- b vers a : même longueur, sauf s'il est donné plus loin
        if not GP[b][a] then GP[b][a] = y end
    end
    return R
end
function S.Via(p, t, nt, sans)
    local net = data and data.net
    if not net or not p or not t then return nil end
    local sp = me().mountSpeed or (level() >= 40 and 11.2 or 7) -- vitesse mesurée sur monture (Arrow.lua), sinon selon le niveau
    local r = net.isle
    local function isl(c, X, Y) return (r and c == r[1] and X > r[2] and X < r[4] and Y > r[3] and Y < r[5]) and 1 or 0 end
    -- points : 1 = départ, 2 = arrivée, k + 2 = point k du réseau
    if not reseau or reseau.net ~= net then reseau = prepare(net) end
    local N, adj, GP = reseau.N, reseau.adj, reseau.GP
    N[1], N[2] = { c = p.c, X = p.X, Y = p.Y, i = isl(p.c, p.X, p.Y) }, { c = t.c, X = t.X, Y = t.Y, i = isl(t.c, t.X, t.Y) }
    adj[1] = nil
    local function link(u, v, secs, m, l) local L = adj[u] if not L then L = {} adj[u] = L end L[#L + 1] = { v, secs, m, l } end
    local inn = net.hs and net.n[net.hs]
    if inn and bind() == inn.n and count(6948) > 0 and hearthLeft() == 0 then link(1, net.hs + 2, 30, "foyer", "Pierre de foyer · " .. inn.n) end
    if count(17031) > 0 then for _, x in ipairs(net.tp or {}) do link(1, x[1] + 2, 15, "tp", x[2]) end end -- téléportation : rune dans les sacs
    -- vrais trajets au sol (mètres ; -1 = injoignable) : entre points du réseau, et de la cible vers eux
    local TG = {}
    for k = 1, #(nt or {}) - 1, 2 do TG[nt[k] + 2] = nt[k + 1] end
    local function walk(u, v, A, B) -- sans : la marche directe est déjà connue pour impossible (île, porte fermée)
        if sans and u == 1 and v == 2 then return nil end
        local y = (v == 2 and TG[u]) or (GP[u] and GP[u][v])
        if y then if y < 0 then return nil end return y / sp end
        return sqrt((A.X - B.X) ^ 2 + (A.Y - B.Y) ^ 2) * 1.3 / sp
    end
    local M = #N
    for i = 1, M do best[i], prev[i], how[i], done[i] = huge, nil, nil, nil end
    best[1] = 0
    while true do
        local u, bu = nil, huge
        for i = 1, M do if not done[i] and best[i] < bu then u, bu = i, best[i] end end
        if not u or u == 2 then break end
        done[u] = true
        for _, e in ipairs(adj[u] or {}) do
            local v, nt = e[1], bu + e[2]
            if nt < best[v] then best[v], prev[v], how[v] = nt, u, e end
        end
        if how[u] ~= SOL then -- deux marches de suite : la marche directe existe déjà
            local A = N[u]
            for v = 2, M do
                local B = N[v]
                if v ~= u and not done[v] and B.c == A.c and B.i == A.i then
                    local w = walk(u, v, A, B)
                    if w and bu + w < best[v] then best[v], prev[v], how[v] = bu + w, u, SOL end
                end
            end
        end
    end
    if best[2] == huge then return nil end
    local path, v = {}, 2
    while v ~= 1 do table.insert(path, 1, v) v = prev[v] end
    local first, h = path[1], how[path[1]]
    if h ~= SOL then return { now = true, text = h[4] or h[3], secs = best[2] } end
    if first == 2 then return nil end -- tout au sol : flèche droit vers la cible
    local nx, txt, fly = path[2] and how[path[2]], nil, nil
    if nx and nx[3] == "vol" then
        local k = 2
        while path[k + 1] and how[path[k + 1]][3] == "vol" do k = k + 1 end -- correspondances : destination finale
        txt = ("Vol pour %s · %s"):format(N[path[k]].n or "?", N[first].n or "?")
        fly = { from = N[first].t, to = N[path[k]].t, n = N[path[k]].n }
    elseif nx then txt = ("%s · %s"):format(nx[4] or nx[3], N[first].n or "?") end
    return { c = N[first].c, X = N[first].X, Y = N[first].Y, text = txt or N[first].n, secs = best[2], fly = fly }
end

-- Carte des vols ouverte (Taxi.lua) : points de vol à prendre, par ordre de préférence { { id, n }, ... } — celui que demande l'étape,
-- puis celui du trajet le plus rapide vers la cible. 2e valeur : autre moyen conseillé (texte), sans vol à prendre d'ici.
function S.Flights(p, here)
    local out, other = {}, nil
    for _, e in ipairs(cur and cur.acts or {}) do
        if e.act == "fly" and e.a and e.a.nd and e.a.nd ~= here then out[#out + 1] = { id = e.a.nd } end
    end
    local t = S.state and S.state.target
    if p and t and (p.c ~= t.c or (p.X - t.X) ^ 2 + (p.Y - t.Y) ^ 2 > 600 * 600) then
        local v = S.Via(p, t, S.state.nt)
        if v and v.fly and v.fly.to and (not here or v.fly.from == here) then out[#out + 1] = { id = v.fly.to, n = v.fly.n }
        elseif v then other = v.text end
    end
    return out, other
end

-- Boutons : « Fait » (passe à la suite) et « Retour » (revient à l'étape d'avant)
function S.Done() if plan and cur then finish(cur.vu or cur.st, "marquée faite") end end
local function rouvre()
    local i = table.remove(run.hist)
    while i and not run.done[K(i)] do i = table.remove(run.hist) end
    if not i then -- rien validé en jeu : la dernière étape que l'app avait validée
        for k = (cur and cur.idx or #plan.steps + 1) - 1, 1, -1 do local st = plan.steps[k] if not st.hid and st.d and isDone(st) then i = st.i break end end
    end
    if not i then return false end
    run.done[K(i)], run.behind[K(i)] = nil, nil
    run.undone[K(i)] = time()
    run.t = time()
    for k in pairs(visited) do if k == i .. "" or k:find("^" .. i .. "[#@]") then visited[k] = nil end end
    S.reopened = i -- l'étape rouverte redevient celle à faire : elle ne compte plus comme « dépassée »
    return true
end
-- Une étape que le jeu revalide aussitôt (quête rendue, objet dans les sacs) ne ramène à rien : on remonte jusqu'à une qui reste ouverte.
function S.Back()
    if not plan then return false end
    local avant, hist = cur and cur.st.i, {}
    for k, i in ipairs(run.hist) do hist[k] = i end
    for _ = 1, 200 do
        if not rouvre() then break end
        local i = S.reopened
        S.Tick(GetTime(), pos)
        if not run.done[K(i)] and cur and cur.st.i ~= avant then return true end
        if run.hist[#run.hist] == i then table.remove(run.hist) end
    end
    run.hist = hist -- tout est réellement fait : rien ne change
    return false
end
function S.TurnedIn(q) if q then turnedNow[q] = true end end
function S.Accepted(q) if q then turnedNow[q] = nil end end -- quête répétable reprise : de nouveau à faire

-- Ajouts pour BigiUI
function S.Faite(st) return isDone(st) or behindS[st.i] or false end
-- Reprendre à une étape choisie : tout ce qui précède compte comme fait, la suite est à refaire.
function S.Aller(i)
    if not plan then return end
    run.done, run.undone, run.hist, run.behind = {}, {}, {}, {}
    for _, st in ipairs(plan.steps) do if st.i < i then run.done[K(st.i)] = time() end end
    visited, deferred, behindS, S.reopened = {}, {}, {}, i
    run.t = time()
end
