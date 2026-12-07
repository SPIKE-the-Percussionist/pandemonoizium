-- pandemoNOIZium :: FACTORY
-- a horn at the top (the end of the Regurgitator's pipe) drops skulls onto four
-- conveyor belts that zigzag down the screen, stepping on the clock. one imp works
-- each belt, and every skull plays its bite when he works on it:
--   belt 1 ... scrubbing: brighter, cleaner
--   belt 2 ... hammering: knocked down in pitch
--   belt 3 ... sawing: chopped shorter
--   belt 4 ... tar: dark and muffled
-- at the end of belts 1-3 a trapdoor drops the skull to the next belt, or it goes on
-- into that belt's monster:
--   the Echo creature (belt 1) .... the bite echoes on, in time
--   the Furnace Belly (belt 2) .... it burns up inside: rising distortion
--   the Grinder (belt 3) .......... ground into a granular smear
--   the Regurgitator (belt 4) ..... spits it back up the pipe into the horn, changes and all
-- imps slack off now and then (laziness) and skulls pile up behind them. when the pile
-- reaches the jam size, the boss comes down from his office and beats the imp back to
-- work, and the whole pile rushes on together: the monster gobbles it in a fast burst
-- (8ths, 16ths or triplets, faster for a bigger pile).
-- the 16 little skulls on the wall between the horn and the office are the 16 bites.
-- upright screen, 64 x 128 (the norns is turned 90 deg clockwise).

local FB = include("lib/fb")
local S

local F = {}

function F.init(fb, snd)
  FB, S = fb, snd
end

local function p(id) return params:get(id) end
local function lerp(a, b, t) return a + (b - a) * t end

-- ---------- layout ----------
-- belts: y of the belt top, frame x0..x1, direction, skull slots (skull left edge),
-- where skulls land on it, where its imp works, whether it ends in a trapdoor
local BELTS = {
  { y = 36, x0 = 4, x1 = 47, dir = 1, slots = { 10, 16, 22, 28, 34, 40 }, entry = 1, station = 2, trap = true,
    mouth = { 47, 30 } },
  { y = 64, x0 = 16, x1 = 59, dir = -1, slots = { 53, 47, 41, 35, 29, 23, 17 }, entry = 1, station = 3, trap = true,
    mouth = { 9, 58 } },
  { y = 92, x0 = 4, x1 = 47, dir = 1, slots = { 5, 11, 17, 23, 29, 35, 41 }, entry = 1, station = 3, trap = true,
    mouth = { 47, 86 } },
  { y = 120, x0 = 16, x1 = 59, dir = -1, slots = { 53, 47, 41, 35, 29, 23, 17 }, entry = 1, station = 4, trap = false,
    mouth = { 12, 111 } },
}
F.BELTS = BELTS

-- the imps: one per belt, standing behind it beside his station
local IMPS = {
  { x = 22, y = 28, flip = true, job = "SCRUB" },     -- v0.4.2: moved left, by the horn
  { x = 34, y = 56, flip = false, job = "BASH" },     -- v0.4.2: moved right
  { x = 23, y = 84, flip = true, job = "SAW" },       -- v0.4.2: moved left
  { x = 26, y = 112, flip = false, job = "TAR" },
}
F.IMPS = IMPS

-- the horn: a curl at the top of the pipe, the bell facing down onto belt 1
local CX, CY, R = 7, 14, 5
local BELL_X, BELL_Y = CX + R, CY + 1
local OFFICE = { x = 50, y = 10 }

-- skulls in a pile on one slot: where each sits
local STACK = { { 0, 0 }, { -2, -5 }, { 2, -5 }, { 0, -10 }, { -2, -15 }, { 2, -15 }, { 0, -20 } }

-- ---------- sprites ----------
local SKULL = FB.sprite({ ".cfc.", "cfffc", "cffca", "f0c0a", "cfffa", ".a5a.", ".a.a." })
-- v0.4.4: sawn on belt 3: the top of the skull is sliced off flat (its own sprite, so the
-- outline fits what's left). drawn 2 px lower than a whole skull, so its jaw stays on the belt
local SKULL_SAWN = FB.sprite({ "cffca", "f0c0a", "cfffa", ".a5a.", ".a.a." })
local IMP = FB.sprite({ "9...9.", ".aaa..", "af2aa.", ".a0a..", "..aaa.", ".aaaa.", ".a.a8.", ".a..a.", "a8..a8" })
-- slacking: slumped, eyes shut
local IMP_SLACK = FB.sprite({ "......", "9...9.", ".aaa..", "a55aa.", ".a0a..", "aaaaa.", ".aaaa.", "aa.aa8", "a8..a8" })
local MINI = FB.sprite({ ".c.", "ccc", "c0c", ".c." })
local BOSS = FB.sprite({
  ".....5.....",
  "....555....",
  "...55555...",
  "..5500055..",
  "..50f0f05..",
  "..5000005..",
  ".550000055.",
  ".555000555.",
  "55555555555",
  "55555555555",
})
local ECHO = FB.sprite({   -- facing left: a hunched dark thing, pinprick eyes, jaw hanging open
  "......4.4.4.....",
  ".....4545454....",
  "...44555555544..",
  "..455f55f555554.",
  ".45555555555554.",
  ".455f55f5555554.",
  "4555555555555554",
  "777777755555554.",
  "f2f2f2f25555554.",
  "222222222555554.",
  "2222222225555544",
  "2f2f2f2f2555544.",
  "777777777554....",
  ".......44..44...",
})
local ECHO_SHUT = FB.sprite({  -- jaw snapped shut on a skull
  "......4.4.4.....",
  ".....4545454....",
  "...44555555544..",
  "..455f55f555554.",
  ".45555555555554.",
  ".455f55f5555554.",
  "4555555555555554",
  "777777755555554.",
  "f2f2f2f25555554.",
  ".f2f2f2f5555554.",
  "..77777775555544",
  "......4555555...",
  ".......4554.....",
  ".......44..44...",
})
local FURNACE = FB.sprite({  -- facing right: the belly is a furnace with its door open
  "..9........9..",
  "..99......99..",
  "...97777779...",
  "...77777777...",
  "...7f7777f7...",
  "...77000077...",
  "....777777....",
  "..7777777777..",
  ".777777777777.",
  "77777777777777",
  "777799999999..",
  "7777900000000.",
  "7777000000000.",
  "7777000000000.",
  "777799999999..",
  ".777777777777.",
  "..7777777777..",
  "..55......55..",
})
local GRINDER = FB.sprite({  -- facing left: the jaws are two toothed rollers
  ".....444444.....",
  "...4466666644...",
  "..466666666664..",
  ".46666f66f66664.",
  ".46666666666664.",
  "bbbbb6666666664.",
  "........6666664.",
  "........6666664.",
  "000000666666664.",
  "........6666664.",
  "........6666664.",
  "bbbbb6666666664.",
  ".46666666666664.",
  "..466666666664..",
  "...4466666644...",
  "....55....55....",
})
local REGURG = FB.sprite({   -- facing right: a lamprey mouth
  "..8888888...",
  ".888888888..",
  "88888888fff.",
  "88f8888f000f",
  "8888888f000f",
  "88888888fff.",
  ".888888888..",
  "..8888888...",
})
local REGURG_GAPE = FB.sprite({
  "..8888888...",
  ".88888888ff.",
  "8888888f000f",
  "88f888f00000",
  "888888f00000",
  "8888888f000f",
  ".88888888ff.",
  "..8888888...",
})

-- ---------- state ----------
F.skulls = {}
F.running = true
F.frame = 0
F.id = 0
F.step = 0
F.step_beat = 0
F.frac = 0
F.horn_n = 0
F.gen = 0
F.bite_flash = {}
F.msg, F.msg_t = nil, 0
F.gest = { strike = false, overtime = false, nofloor = false, feed = false }
F.trap = { 1, 1, 1 }            -- 1 auto, 2 locked open, 3 locked shut
F.trap_flash = { 0, 0, 0 }
F.mon = { 0, 0, 0, 0 }          -- monster busy (frames)
F.mon_flash = { 0, 0, 0, 0 }
F.horn_flash = 0
F.slack_flash = 0
local boss = { state = "home", x = OFFICE.x, y = OFFICE.y, fx = OFFICE.x, fy = OFFICE.y, tx = OFFICE.x, ty = OFFICE.y,
  t = 0, b = nil, hits = 0 }
F.boss = boss

for _, imp in ipairs(IMPS) do imp.state, imp.prog, imp.anim, imp.kick, imp.wsk = "work", 0, 0, 0, nil end

function F.say(s, frames) F.msg, F.msg_t = s, frames or 36 end

function F.count()
  return #F.skulls
end

local function remove(sk)
  sk.gone = true
  for i, s in ipairs(F.skulls) do if s == sk then table.remove(F.skulls, i) return end end
end

local function fresh_bite(except)
  local used, free = {}, {}
  for _, sk in ipairs(F.skulls) do used[sk.bite] = true end
  for b = 1, S.N do if not used[b] and b ~= except then free[#free + 1] = b end end
  if #free == 0 then for b = 1, S.N do if b ~= except then free[#free + 1] = b end end end
  return free[math.random(#free)]
end

local function clean(sk)
  sk.semi, sk.chop, sk.tone, sk.bits, sk.saws = 0, 0, 0, 16, 0
end

-- ---------- timing ----------
local BELT_BEATS = { 1, 2 / 3, 1 / 2, 1 / 3, 1 / 4, 1 / 6 }
F.BELT_NAMES = { "1/4", "1/4T", "1/8", "1/8T", "1/16", "1/16T" }
-- v0.4.6: skull gap, small to big (option 1 = a skull every tick ... 8 = every 16 ticks)
F.RATE_TICKS = { 1, 2, 3, 4, 6, 8, 12, 16 }

function F.step_beats() return BELT_BEATS[p("fac_belt")] or 0.5 end
local function step_sec() return F.step_beats() * clock.get_beat_sec() end
local function rate_ticks() return F.RATE_TICKS[p("fac_rate")] or 4 end
local function work_ticks()
  if F.gest.overtime then return 1 end
  return math.floor(1 + 3 * (1 - p("fac_work")) + 0.5)
end
local function amount(id) return util.clamp(p(id) * 2 * p("fac_bite"), 0, 1) end

-- ---------- where things are ----------
local function slot_xy(b, k, j)
  local bl = BELTS[b]
  local o = STACK[math.min(j or 1, #STACK)]
  return bl.slots[k] + o[1], bl.y - 7 + o[2]
end

local function on_belt(b)
  local occ = {}
  for _, sk in ipairs(F.skulls) do
    if sk.state == "belt" and sk.b == b then
      occ[sk.k] = occ[sk.k] or {}
      table.insert(occ[sk.k], sk)
    end
  end
  return occ
end

-- skulls at or behind an imp's station (the pile he's holding up)
function F.pile(b)
  local n = 0
  for _, sk in ipairs(F.skulls) do
    if sk.state == "belt" and sk.b == b and sk.k <= BELTS[b].station and not sk.worked then n = n + 1 end
  end
  return n
end

local function restack(group)
  for j, sk in ipairs(group) do sk.j = j end
end

-- move a skull: from where it's drawn now to a new spot, over the next tick
local function move_to(sk, x, y)
  sk.fx, sk.fy = sk.dx or sk.x, sk.dy or sk.y
  sk.x, sk.y = x, y
end

local function pan_of(x) return util.clamp((x - 30) / 28, -1, 1) end

-- ---------- sound ----------
local function opts(sk, extra)
  local cuts = sk.saws or 0
  local o = { semi = sk.semi, chop = sk.chop, bits = sk.bits, tone = sk.tone, pan = pan_of(sk.x + 2),
    dur = math.min(step_sec() * 2, 0.6),
    splinter = math.min(3, cuts), rasp = math.min(1, cuts * 0.35) }   -- v0.4.5: sawn: splintered, raspy
  if extra then for k, v in pairs(extra) do o[k] = v end end
  return o
end

local function flash_bite(sk)
  F.bite_flash[sk.bite] = 6
end

-- how fast a pile is played: bigger pile, faster burst
-- 2 = 8ths, 3 = 8th triplets, 4-5 = 16ths, 6+ = 16th triplets
local function burst_beats(n)
  if n <= 2 then return 1 / 2 elseif n == 3 then return 1 / 3 elseif n <= 5 then return 1 / 4 end
  return 1 / 6
end
F.burst_beats = burst_beats

-- an imp does his job on a skull. loud = play it now (a rushed pile is played as a burst instead)
local function do_job(b, sk, loud)
  if b == 1 then sk.tone = math.min(1, sk.tone + 0.5); sk.bits = 16
  elseif b == 2 then sk.semi = math.max(-12, sk.semi - 2)
  elseif b == 3 then sk.chop = math.min(3, sk.chop + 1); sk.saws = (sk.saws or 0) + 1
  else sk.tone = math.max(-1, sk.tone - 0.6) end
  sk.worked = true
  if loud then
    S.fac(sk.bite, opts(sk, { amp = (b == 2) and 1.15 or 1 }))
    flash_bite(sk)
    IMPS[b].anim = 8
    IMPS[b].wsk = sk
  end
end

-- ---------- adding / taking away ----------
local function new_skull(bite)
  F.id = F.id + 1
  local sk = { id = F.id, bite = bite, state = "hold" }
  clean(sk)
  F.skulls[#F.skulls + 1] = sk
  return sk
end

function F.add(bite)
  if not S.ready then F.say("LOADING") return false end
  if F.count() >= p("fac_skulls") then F.say("FULL") return false end
  new_skull(bite)
  return true
end

function F.add_random() return F.add(fresh_bite()) end

-- grid: toss a skull straight onto a belt
function F.add_at(b, k)
  if not S.ready then F.say("LOADING") return false end
  if F.count() >= p("fac_skulls") then F.say("FULL") return false end
  local sk = new_skull(fresh_bite())
  local x, y = slot_xy(b, k, 1)
  sk.state, sk.b, sk.k = "fall", b, k
  sk.fx, sk.fy, sk.x, sk.y = x, y - 14, x, y
  sk.worked = false
  return true
end

function F.remove_one()
  local pick
  for _, sk in ipairs(F.skulls) do if not pick or sk.id > pick.id then pick = sk end end
  if not pick then F.say("NO SKULLS") return false end
  remove(pick)
  F.say("BEGONE")
  return true
end

function F.remove_bite(b)
  local any = false
  local list = {}
  for i, sk in ipairs(F.skulls) do list[i] = sk end
  for _, sk in ipairs(list) do if sk.bite == b then remove(sk); any = true end end
  if any then F.say("BEGONE") end
  return any
end

function F.has_bite(b)
  for _, sk in ipairs(F.skulls) do if sk.bite == b then return true end end
  return false
end

function F.trim()
  local over = F.count() - p("fac_skulls")
  for _ = 1, over do F.remove_one() end
end

-- used up by a monster: back to the horn queue as a new bite (or the same, PARAMS > tower > reborn)
local function recycle(sk)
  if sk.gone then return end
  if p("reborn") == 1 then sk.bite = fresh_bite(sk.bite) end
  clean(sk)
  sk.state, sk.back, sk.rush = "hold", false, false
end

-- ---------- the monsters ----------
local function eat(b, sk)
  if sk.gone or sk.state ~= "gulp" then return end
  local pan = pan_of(BELTS[b].mouth[1])
  local o = opts(sk, { pan = pan })
  if b == 1 then
    o.delay = util.clamp(step_sec() * 3, 0.06, 1.9)
    o.fb = amount("fac_echo") * 0.92
    S.echo(sk.bite, o)
    F.mon[1] = math.floor(30 * util.clamp(o.delay * 6, 0.5, 4))
  elseif b == 2 then
    o.time, o.drive = 1.2, amount("fac_drive")
    S.furnace(sk.bite, o)
    F.mon[2] = 36
  elseif b == 3 then
    o.time, o.smear = 1.6, amount("fac_smear")
    S.grind(sk.bite, o)
    F.mon[3] = 48
  else
    S.bite(sk.bite, { semi = sk.semi, semi_end = sk.semi - 12, glide = 0.4, rev = true, dur = 0.45, pan = pan,
      chop = sk.chop })
    F.mon[4] = 20
  end
  F.mon_flash[b] = 6
  flash_bite(sk)
  if b == 4 and math.random() < p("fac_regurg") then
    -- back up the pipe into the horn, changes and all
    sk.state, sk.pipe_t, sk.rush = "pipe", 0, false
  else
    recycle(sk)
  end
end

local function to_mouth(b, list)
  local mx, my = BELTS[b].mouth[1], BELTS[b].mouth[2]
  for j, sk in ipairs(list) do
    sk.state, sk.j = "gulp", j
    local o = STACK[math.min(j, #STACK)]
    move_to(sk, mx + o[1] // 2, my + o[2] // 2)
  end
  local gen = F.gen
  local div = burst_beats(#list)
  clock.run(function()
    clock.sync(F.step_beats())            -- lands on the next tick, as the skull reaches the mouth
    for i, sk in ipairs(list) do
      if F.gen ~= gen then return end
      eat(b, sk)
      if i < #list then clock.sleep(div * clock.get_beat_sec()) end
    end
  end)
end

-- ---------- trapdoors ----------
local function drops(b)
  if b >= 4 then return false end
  if F.gest.nofloor then return true end
  if F.gest.feed then return false end
  if F.trap[b] == 2 then return true elseif F.trap[b] == 3 then return false end
  return math.random() < p("fac_trap")
end

function F.cycle_trap(b)
  if b < 1 or b > 3 then return end
  F.trap[b] = F.trap[b] % 3 + 1
  F.say(({ "TRAP AUTO", "TRAP OPEN", "TRAP SHUT" })[F.trap[b]])
end

-- the end of a belt: each skull of the group drops on, or goes into the monster
local function resolve(b, group)
  local down, eats = {}, {}
  -- v0.4.6: a rushed pile stays together: one trapdoor call for the whole group
  local rushed = false
  for _, sk in ipairs(group) do if sk.rush then rushed = true end end
  local all = rushed and drops(b)
  for _, sk in ipairs(group) do
    local d
    if rushed then d = all else d = drops(b) end
    if d then down[#down + 1] = sk else eats[#eats + 1] = sk end
  end
  if #down > 0 then
    F.trap_flash[b] = 6
    local nb = BELTS[b + 1]
    local bl = BELTS[b]
    for j, sk in ipairs(down) do
      sk.state, sk.b, sk.k, sk.worked, sk.lazy_checked = "fall", b + 1, nb.entry, false, false
      local x, y = slot_xy(b + 1, nb.entry, j)
      move_to(sk, x, y)
      -- v0.4.2: it drops, then swings out to the start of the next belt
      sk.cx, sk.cy = sk.fx + 3 * bl.dir, y - 7
    end
  end
  if #eats > 0 then to_mouth(b, eats) end
end

-- ---------- the boss ----------
local function boss_spot(b)
  local imp = IMPS[b]
  return imp.flip and (imp.x + 7) or (imp.x - 12), imp.y - 2
end

local function send_boss(b)
  if boss.state ~= "home" then return false end
  boss.state, boss.t, boss.b, boss.hits = "go", 0, b, 0
  boss.fx, boss.fy = OFFICE.x, OFFICE.y
  boss.tx, boss.ty = boss_spot(b)
  F.say("THE BOSS")
  return true
end

-- the pile behind an imp rushes on together (after a beating, or the end of a STRIKE)
local function rush(b)
  local bl = BELTS[b]
  local imp = IMPS[b]
  imp.state, imp.prog = "work", 0
  local group = {}
  for _, sk in ipairs(F.skulls) do
    if sk.state == "belt" and sk.b == b and sk.k <= bl.station and not sk.worked then group[#group + 1] = sk end
  end
  table.sort(group, function(a, c) return (a.k > c.k) or (a.k == c.k and (a.j or 1) < (c.j or 1)) end)
  -- the ones already worked at the station come along too
  for _, sk in ipairs(F.skulls) do
    if sk.state == "belt" and sk.b == b and sk.k == bl.station and sk.worked then table.insert(group, 1, sk) end
  end
  local burst = {}
  for j, sk in ipairs(group) do
    if not sk.worked then
      do_job(b, sk, #group == 1)   -- v0.4.1: a pile of one is just worked, out loud
      if #group > 1 then burst[#burst + 1] = sk end
    end
    sk.k, sk.j, sk.rush = bl.station, j, true
    local x, y = slot_xy(b, bl.station, j)
    move_to(sk, x, y)
  end
  -- v0.4.6 (SPIKE): back to work = the imp races through the pile, each bite in time,
  -- as a burst of 8ths / 8th triplets / 16ths / 16th triplets (bigger pile, faster),
  -- starting on the next beat division
  if #burst > 1 then
    local gen, div = F.gen, burst_beats(#burst)
    F.bursts = (F.bursts or 0) + 1
    clock.run(function()
      for _, sk in ipairs(burst) do
        clock.sync(div)                    -- every hit on the grid, so it never drifts
        if F.gen ~= gen then return end
        if not sk.gone then
          S.fac(sk.bite, opts(sk, { amp = (b == 2) and 1.15 or 1 }))
          flash_bite(sk)
          imp.anim, imp.wsk = 8, sk
          if F.on_burst_hit then F.on_burst_hit(div, #burst) end   -- test hook
        end
      end
    end)
  end
  return #group
end

-- call him down: to the imp holding up the biggest pile (slackers first)
function F.call_boss()
  if boss.state ~= "home" then F.say("HE'S BUSY") return end
  local best, bn = 1, -1
  for b = 1, 4 do
    local n = F.pile(b) + ((IMPS[b].state == "slack") and 100 or 0)
    if n > bn then best, bn = b, n end
  end
  send_boss(best)
end

-- grid: kick an imp. a slacker gets back to work, a worker hurries
function F.kick(b)
  local imp = IMPS[b]
  imp.kick = 8
  if imp.state == "slack" then imp.state = "work"; F.say("BACK TO WORK") end
  imp.prog = work_ticks()
end

-- STRIKE let go: every pile rushes on
function F.end_strike()
  for b = 1, 4 do if F.pile(b) >= 2 then rush(b) end end
end

-- ---------- one tick of the belts (on the clock) ----------
function F.on_step()
  F.step = F.step + 1
  F.step_beat = clock.get_beats()
  F.frac = 0
  -- remember where everything is drawn right now (the start of this tick's moves)
  for _, sk in ipairs(F.skulls) do
    sk.fx, sk.fy = sk.x or 0, sk.y or 0
    sk.dx, sk.dy = nil, nil
  end
  -- falling skulls land
  for _, sk in ipairs(F.skulls) do
    if sk.state == "fall" then
      sk.state, sk.landed, sk.cx, sk.cy = "belt", F.step, nil, nil
      local n = 0
      for _, o in ipairs(F.skulls) do
        if o ~= sk and o.state == "belt" and o.b == sk.b and o.k == sk.k then n = n + 1 end
      end
      sk.j = n + 1
      sk.x, sk.y = slot_xy(sk.b, sk.k, sk.j)
      sk.fx, sk.fy = sk.x, sk.y
    end
  end
  -- the belts, front to back
  for b = 1, 4 do
    local bl = BELTS[b]
    local imp = IMPS[b]
    local occ = on_belt(b)
    local n = #bl.slots
    for k = n, 1, -1 do
      local g = occ[k]
      if g then
        table.sort(g, function(a, c) return (a.j or 1) < (c.j or 1) end)
        local fresh = false
        for _, sk in ipairs(g) do if sk.landed == F.step then fresh = true end end
        if k == n then
          if not fresh then occ[k] = nil; resolve(b, g) end
        elseif k == bl.station and not fresh then
          local done = true
          for _, sk in ipairs(g) do if not sk.worked then done = false end end
          if done then
            if not occ[k + 1] then
              occ[k + 1], occ[k] = g, nil
              for j, sk in ipairs(g) do sk.k = k + 1; sk.j = j; move_to(sk, slot_xy(b, k + 1, j)) end
            end
          elseif not F.gest.strike and imp.state == "work" then
            local nxt
            for _, sk in ipairs(g) do if not sk.worked then nxt = sk break end end
            if nxt and not nxt.lazy_checked then
              nxt.lazy_checked = true
              -- v0.4.1: the harder they work, the less they slack (none at 100% work speed)
              if not F.gest.overtime and math.random() < p("fac_lazy") * 0.4 * (1 - p("fac_work")) then
                imp.state, imp.slack_t = "slack", 0
                F.slack_flash = 10
              end
            end
            if imp.state == "work" then
              imp.prog = imp.prog + 1
              if imp.prog >= work_ticks() then
                imp.prog = 0
                do_job(b, nxt, true)
              end
            end
          end
        elseif k ~= bl.station or fresh then
          if not occ[k + 1] and not fresh then
            occ[k + 1], occ[k] = g, nil
            for j, sk in ipairs(g) do sk.k = k + 1; sk.j = j; move_to(sk, slot_xy(b, k + 1, j)) end
          end
        end
      end
    end
    -- a pile big enough: here comes the boss (not during a STRIKE)
    -- v0.4.1: a slacker sitting on skulls for 8 ticks gets the boss anyway, so the skulls
    -- can't end up split between slackers in piles too small to ever reach the jam size
    local need = p("fac_jam")
    if imp.state == "slack" then
      imp.slack_t = (imp.slack_t or 0) + 1
      if imp.slack_t >= 8 then need = 1 end
    end
    if not F.gest.strike and F.pile(b) >= need then send_boss(b) end
  end
  -- the horn lets the next skull go
  F.horn_n = F.horn_n + 1
  if F.horn_n >= rate_ticks() then
    local pick
    for _, sk in ipairs(F.skulls) do
      if sk.state == "hold" then
        if not pick or (sk.back and not pick.back) or (sk.back == pick.back and sk.id < pick.id) then pick = sk end
      end
    end
    local occ1 = 0
    for _, sk in ipairs(F.skulls) do
      if (sk.state == "belt" or sk.state == "fall") and sk.b == 1 and sk.k == 1 then occ1 = occ1 + 1 end
    end
    if pick and occ1 < 3 then
      pick.state, pick.b, pick.k, pick.worked, pick.lazy_checked = "fall", 1, 1, false, false
      pick.fx, pick.fy = BELL_X - 2, BELL_Y + 2
      pick.x, pick.y = slot_xy(1, 1, occ1 + 1)
      F.horn_n = 0
      F.horn_flash = 5
    else
      F.horn_n = rate_ticks()
    end
  end
end

-- ---------- per frame ----------
function F.tick(dt)
  F.frame = F.frame + 1
  if F.msg_t > 0 then F.msg_t = F.msg_t - 1 end
  for b, v in pairs(F.bite_flash) do if v > 0 then F.bite_flash[b] = v - 1 end end
  for i = 1, 4 do
    if F.mon[i] > 0 then F.mon[i] = F.mon[i] - 1 end
    if F.mon_flash[i] > 0 then F.mon_flash[i] = F.mon_flash[i] - 1 end
  end
  for i = 1, 3 do if F.trap_flash[i] > 0 then F.trap_flash[i] = F.trap_flash[i] - 1 end end
  if F.horn_flash > 0 then F.horn_flash = F.horn_flash - 1 end
  if F.slack_flash > 0 then F.slack_flash = F.slack_flash - 1 end
  for _, imp in ipairs(IMPS) do
    if imp.anim > 0 then imp.anim = imp.anim - 1 end
    if imp.kick > 0 then imp.kick = imp.kick - 1 end
  end
  F.frac = util.clamp((clock.get_beats() - F.step_beat) / F.step_beats(), 0, 1)
  -- skulls going back up the pipe
  local list = {}
  for i, sk in ipairs(F.skulls) do list[i] = sk end
  for _, sk in ipairs(list) do
    if sk.state == "pipe" then
      sk.pipe_t = sk.pipe_t + dt / 1.6
      if sk.pipe_t >= 1 then sk.state, sk.back = "hold", true; F.horn_flash = 6 end
    end
  end
  if not F.running then return end
  -- the boss
  boss.t = boss.t + dt
  if boss.state == "go" then
    local t = util.clamp(boss.t / 0.6, 0, 1)
    boss.x, boss.y = lerp(boss.fx, boss.tx, t), lerp(boss.fy, boss.ty, t)
    if t >= 1 then boss.state, boss.t = "beat", 0 end
  elseif boss.state == "beat" then
    local h = math.floor(boss.t / 0.3)
    if h > boss.hits and boss.hits < 3 then
      boss.hits = h
      IMPS[boss.b].kick = 6
    end
    if boss.t >= 0.95 then
      rush(boss.b)
      boss.state, boss.t = "back", 0
      boss.fx, boss.fy = boss.x, boss.y
    end
  elseif boss.state == "back" then
    local t = util.clamp(boss.t / 0.6, 0, 1)
    boss.x, boss.y = lerp(boss.fx, OFFICE.x, t), lerp(boss.fy, OFFICE.y, t)
    if t >= 1 then boss.state, boss.t, boss.b = "home", 0, nil end
  end
end

-- ---------- start / stop / reset ----------
function F.reset()
  F.gen = F.gen + 1
  F.skulls = {}
  F.bite_flash = {}
  F.horn_n = 0
  F.trap = { 1, 1, 1 }
  for i = 1, 4 do F.mon[i], F.mon_flash[i] = 0, 0 end
  for _, imp in ipairs(IMPS) do imp.state, imp.prog, imp.anim, imp.kick, imp.wsk = "work", 0, 0, 0, nil end
  boss.state, boss.x, boss.y, boss.t, boss.b = "home", OFFICE.x, OFFICE.y, 0, nil
end

function F.start()
  F.reset()
  local n = math.min(p("fac_start"), p("fac_skulls"))
  for _ = 1, n do new_skull(fresh_bite()) end
  F.horn_n = rate_ticks() - 1
  F.step_beat = clock.get_beats()
end

-- ---------- drawing ----------
local bg = nil
local spr = {}
for k, v in pairs({ SKULL = SKULL, IMP = IMP, IMP_SLACK = IMP_SLACK, BOSS = BOSS, ECHO = ECHO, ECHO_SHUT = ECHO_SHUT,
  FURNACE = FURNACE, GRINDER = GRINDER, REGURG = REGURG, REGURG_GAPE = REGURG_GAPE }) do spr[k] = v end

local function osprite(sp, x, y, flip, lv)
  FB.outline(sp, x, y, flip)
  FB.draw(sp, x, y, flip, lv)
end

local function draw_bg()
  FB.clear()
  local px, hline, vline = FB.px, FB.hline, FB.vline
  -- back wall rivets
  for y = 7, 127 do for x = 0, 63 do if x % 16 == 8 and y % 14 == 10 then px(x, y, 2) end end end
  -- the Regurgitator's pipe up the left wall, the curl and the horn
  vline(1, 14, 118, 6); vline(2, 14, 118, 9); vline(3, 14, 118, 4)
  for y = 24, 117, 9 do hline(0, 4, y, 11) end
  local N = 70
  local pts = {}
  for i = 0, N do
    local t = i / N
    local a = math.pi - math.pi * t
    pts[#pts + 1] = { CX + R * math.cos(a), CY - R * math.sin(a), 1.4 + 1.8 * t ^ 1.5, a }
  end
  for _, q in ipairs(pts) do
    local cx, cy, r, a = q[1], q[2], q[3], q[4]
    for y = math.floor(cy - r) - 1, math.floor(cy + r) + 1 do
      for x = math.floor(cx - r) - 1, math.floor(cx + r) + 1 do
        local dx, dy = x - cx, y - cy
        if dx * dx + dy * dy <= r * r then
          local out = dx * math.cos(a) - dy * math.sin(a)
          px(x, y, (out > r * 0.4) and 11 or ((out < -r * 0.4) and 5 or 8))
        end
      end
    end
  end
  for _, k in ipairs({ 21, 45 }) do
    local q = pts[k]
    for m = -math.floor(q[3]), math.floor(q[3]) do
      px(math.floor(q[1] + m * math.cos(q[4]) + 0.5), math.floor(q[2] - m * math.sin(q[4]) + 0.5), 13)
    end
  end
  for k = 0, 3 do
    local w = 2 + k
    hline(BELL_X - w, BELL_X + w, BELL_Y + k, 8)
    px(BELL_X - w, BELL_Y + k, 11); px(BELL_X + w, BELL_Y + k, 5)
  end
  hline(BELL_X - 6, BELL_X + 6, BELL_Y + 4, 13)
  hline(BELL_X - 5, BELL_X + 5, BELL_Y + 5, 2)
  for x = BELL_X - 4, BELL_X + 4, 3 do px(x, BELL_Y + 5, 0) end
  -- the Regurgitator's neck, up into the pipe
  for y = 98, 111 do
    hline(7, 11, y, (y % 3 ~= 0) and 8 or 5)
    px(6, y, 0); px(12, y, 0)
  end
  hline(2, 10, 95, 6); hline(2, 10, 96, 9); hline(2, 10, 97, 4); hline(1, 11, 94, 0)
  -- the boss's office
  for y = 8, 21 do hline(49, 62, y, 2) end
  hline(49, 62, 8, 9); hline(49, 62, 21, 9); vline(49, 8, 21, 9); vline(62, 8, 21, 9)
  for y = 9, 20 do hline(50, 61, y, 0) end
  hline(50, 61, 20, 7)
  -- belt legs
  for _, bl in ipairs(BELTS) do
    for _, x in ipairs({ bl.x0 + 3, bl.x1 - 3 }) do vline(x, bl.y + 4, math.min(127, bl.y + 7), 3) end
  end
  -- the tar pail, hung under belt 3
  for i = 0, 12 do
    local x = 31 + i
    px(x, 101 - math.floor(4 * math.sin(math.pi * i / 12) + 0.5), 9)
  end
  -- the monsters that never change shape (their fire / rollers are drawn on top each frame)
  FB.outline(FURNACE, 2, 51); FB.draw(FURNACE, 2, 51)
  FB.outline(GRINDER, 48, 82); FB.draw(GRINDER, 48, 82)
  -- HUD
  hline(0, 63, 6, 3)
  bg = FB.save()
end

local function draw_pail()
  local px, hline = FB.px, FB.hline
  for y = 102, 111 do
    local k = (y - 102) * 2 // 10
    local x0, x1 = 31 + k, 43 - k
    hline(x0, x1, y, 6)
    px(x0, y, 8); px(x0 + 1, y, 7); px(x1, y, 4)
  end
  hline(30, 44, 101, 11)
  hline(31, 43, 104, 9); hline(32, 42, 109, 9)
  px(39, 106, 3); px(40, 107, 3)
  FB.vline(35, 102, 104, 1); px(35, 105, 1); FB.vline(41, 102, 103, 1)
end

local function draw_belt(b)
  local bl = BELTS[b]
  local ph = F.step * bl.dir
  FB.hline(bl.x0, bl.x1, bl.y, 10)
  for x = bl.x0, bl.x1 do FB.px(x, bl.y + 1, ((x + ph) % 3 == 0) and 7 or 4) end
  FB.hline(bl.x0, bl.x1, bl.y + 2, 5)
  for x = bl.x0 + 1, bl.x1 - 1, 5 do FB.px(x, bl.y + 3, 6); FB.px(x + 1, bl.y + 3, 6) end
  for _, x in ipairs({ bl.x0, bl.x1 }) do
    FB.px(x, bl.y, 8); FB.px(x, bl.y + 1, 9); FB.px(x, bl.y + 2, 8)
  end
  -- trapdoor at the end
  if bl.trap then
    local tx = bl.slots[#bl.slots]
    local open = F.trap_flash[b] > 0 or F.trap[b] == 2 or F.gest.nofloor
    if F.gest.feed then open = false end
    if open then
      FB.hline(tx, tx + 4, bl.y, 0); FB.hline(tx, tx + 4, bl.y + 1, 0)
      local hx = (bl.dir > 0) and tx or (tx + 4)
      FB.line(hx, bl.y + 1, hx, bl.y + 5, 10)
    else
      FB.px(tx - 1, bl.y, 13); FB.px(tx + 5, bl.y, 13)          -- the seams
      if F.trap[b] == 3 or F.gest.feed then FB.px(tx + 2, bl.y + 1, 15) end   -- bolted shut
    end
  end
end

-- the four jobs (tools move while the imp works)
local function draw_imp(b)
  local imp = IMPS[b]
  local x, y = imp.x, imp.y
  local slack = imp.state == "slack" or F.gest.strike
  if imp.kick > 0 then y = y - ((imp.kick // 2) % 2) end
  if slack then
    osprite(IMP_SLACK, x, y, imp.flip)
    local zt = (F.frame // 8) % 3
    FB.text("Z", x + (imp.flip and -3 or 6), y - 5 - zt, 6 + zt * 2)
  else
    osprite(IMP, x, y, imp.flip)
  end
end

local function draw_tool(b)
  local imp = IMPS[b]
  local x, y = imp.x, imp.y
  local w = imp.anim > 0
  local wig = w and (((F.frame // 2) % 2 == 0) and 1 or -1) or 0
  if b == 1 then
    -- scrubbing brush held over the station
    FB.line(x, y + 3, x - 3 + wig, y - 1, 7)
    FB.hline(x - 8 + wig, x - 3 + wig, y - 2, 13)
    for i = 0, 5 do FB.px(x - 8 + wig + i, y - 1, (i % 2 == 0) and 9 or 6) end
    if w then
      for _, d in ipairs({ { -9, -4 }, { -5, -6 }, { -2, -3 } }) do
        FB.px(x + d[1], y + d[2] - (imp.anim // 3), 9)
      end
    end
  elseif b == 2 then
    -- a plain hammer: raised, then down on the skull
    local down = imp.anim >= 5
    local hx = x + 6
    if down then
      FB.vline(hx, y - 1, y + 2, 8)
      FB.rect(hx - 1, y - 2, hx + 4, y, 11); FB.hline(hx - 1, hx + 4, y - 2, 13); FB.vline(hx + 4, y - 2, y, 14)
      FB.px(hx + 6, y - 1, 15); FB.px(hx + 2, y + 1, 14); FB.px(hx + 7, y + 1, 12)
    else
      FB.vline(hx, y - 6, y + 2, 8); FB.vline(hx, y, y + 2, 6)
      FB.hline(hx - 3, hx + 2, y - 9, 13); FB.hline(hx - 3, hx + 2, y - 8, 11)
      FB.hline(hx - 3, hx + 2, y - 7, 9); FB.vline(hx + 2, y - 9, y - 7, 14)
    end
  elseif b == 3 then
    -- a hand saw, sawing back and forth
    local s = w and (((F.frame // 2) % 3) - 1) * 2 or 0
    for xx = x - 13, x - 5 do
      local top = y + 1 + (x - 5 - xx) * 2 // 9
      for yy = top, y + 4 do FB.px(xx + s, yy, 10) end
      FB.px(xx + s, top, 13)
      if xx % 2 == 0 then FB.px(xx + s, y + 5, 9) end
    end
    FB.hline(x - 4 + s, x - 1 + s, y, 6); FB.hline(x - 4 + s, x - 1 + s, y + 5, 6)
    FB.vline(x - 4 + s, y, y + 5, 7); FB.vline(x - 1 + s, y, y + 5, 6)
    if w then FB.px(x - 8, y + 7 + (imp.anim // 2) % 2, 8); FB.px(x - 11, y + 8, 7) end
  end
end

local function skull_lv(sk)
  local dark = (sk.tone or 0) < 0 and (1 + sk.tone * 0.55) or 1
  local dent = (sk.semi or 0) <= -4
  if dark == 1 and not dent then return nil end
  return function(v, i, j)
    if dent and j == 0 and i == 2 then return 4 end
    return math.max(1, math.floor(v * dark + 0.5))
  end
end

local function skull_pos(sk)
  local f = F.frac
  if sk.state == "fall" and sk.cx then
    local u = 1 - f
    local x = u * u * sk.fx + 2 * u * f * sk.cx + f * f * sk.x
    local y = u * u * sk.fy + 2 * u * f * sk.cy + f * f * sk.y
    sk.dx, sk.dy = x, y
    return x, y
  end
  if sk.state == "fall" then f = f * f end
  local x = lerp(sk.fx or sk.x, sk.x, f)
  local y = lerp(sk.fy or sk.y, sk.y, f)
  sk.dx, sk.dy = x, y
  return x, y
end

local function draw_skulls()
  local tar = IMPS[4]
  for _, sk in ipairs(F.skulls) do
    local st = sk.state
    if st == "belt" or st == "fall" or st == "gulp" then
      local x, y = skull_pos(sk)
      -- belt 4: the skull being dipped rises into the pail and back
      if st == "belt" and sk.b == 4 and tar.wsk == sk and tar.anim > 0 then
        y = y - math.floor(10 * math.sin(math.pi * tar.anim / 8) + 0.5)
      end
      local lv = skull_lv(sk)
      local sp = SKULL
      if (sk.chop or 0) >= 1 then sp, y = SKULL_SAWN, y + 2 end    -- the top's gone: same feet, lower head
      FB.outline(sp, x, y)
      FB.draw(sp, x, y, false, lv)
    end
  end
end

local function draw_pipe_lumps()
  for _, sk in ipairs(F.skulls) do
    if sk.state == "pipe" then
      local t = sk.pipe_t
      local x, y
      if t < 0.15 then x, y = 9, lerp(110, 96, t / 0.15)
      elseif t < 0.22 then x, y = lerp(9, 2, (t - 0.15) / 0.07), 96
      elseif t < 0.85 then x, y = 2, lerp(96, CY, (t - 0.22) / 0.63)
      else
        local a = math.pi - math.pi * (t - 0.85) / 0.15
        x, y = CX + R * math.cos(a), CY - R * math.sin(a)
      end
      FB.rect(x - 1, y - 1, x + 1, y + 1, 12); FB.px(x, y, 15)
    end
  end
end

local function draw_monsters()
  -- 1: the Echo creature
  local busy = F.mon[1] > 0
  osprite((F.mon_flash[1] > 0) and ECHO_SHUT or ECHO, 48, 25)
  if busy then
    local ph = (F.frame // 3) % 4
    for r = 2 + ph, 8, 3 do
      for a = 120, 240, 20 do
        local rr = math.rad(a)
        FB.max(49 + math.floor(r * math.cos(rr) + 0.5), 34 + math.floor(r * math.sin(rr) + 0.5), math.max(2, 11 - r))
      end
    end
  end
  -- 2: the Furnace Belly: the fire behind his door
  local hot = F.mon[2] > 0
  for yy = 62, 64 do
    for xx = 7, 14 do
      local n = (xx * 7 + yy * 3 + F.frame // (hot and 2 or 5)) % 5
      local v = hot and ((n < 2) and 15 or 11) or ((n == 0) and 9 or 4)
      FB.px(xx, yy, v)
    end
  end
  local smoke = hot and 4 or 2
  for k = 0, smoke - 1 do
    local yy = 49 - ((F.frame // 4 + k * 3) % 10)
    FB.px(5 + ((yy + k) % 2), yy, 5 - math.min(4, (49 - yy) // 3))
    FB.px(13 + ((yy + k) % 2), yy, 5 - math.min(4, (49 - yy) // 3))
  end
  -- 3: the Grinder: rollers turn while he grinds
  local g = F.mon[3] > 0
  local rot = g and ((F.frame // 2) % 2) or 0
  for i = 0, 4 do
    FB.px(48 + i, 88, ((i + rot) % 2 == 0) and 11 or 3)
    FB.px(48 + i, 89, ((i + rot) % 2 == 0) and 3 or 11)
    FB.px(48 + i, 91, ((i + rot) % 2 == 0) and 3 or 11)
    FB.px(48 + i, 92, ((i + rot) % 2 == 0) and 11 or 3)
  end
  if g then
    for k = 0, 3 do FB.px(46 - (F.frame + k * 5) % 5, 86 + ((F.frame // 2 + k * 3) % 8), 7) end
  end
  -- 4: the Regurgitator
  osprite((F.mon_flash[4] > 0 or F.mon[4] > 10) and REGURG_GAPE or REGURG, 5, 112)
end

local function draw_boss()
  if boss.state == "home" then
    FB.draw(BOSS, OFFICE.x, OFFICE.y)
    -- he blinks now and then
    if (F.frame // 4) % 40 == 0 then FB.px(OFFICE.x + 4, OFFICE.y + 4, 0); FB.px(OFFICE.x + 6, OFFICE.y + 4, 0) end
    return
  end
  local x, y = math.floor(boss.x + 0.5), math.floor(boss.y + 0.5)
  if boss.state == "beat" then
    local ph = boss.t % 0.3
    local d = (ph < 0.12) and 2 or 0
    local imp = IMPS[boss.b]
    x = x + (imp.flip and -d or d)
    if ph < 0.1 then
      local sx = imp.x + 2
      FB.px(sx, imp.y - 2, 15); FB.px(sx - 1, imp.y - 3, 12); FB.px(sx + 2, imp.y - 3, 12); FB.px(sx + 1, imp.y - 4, 9)
    end
  end
  osprite(BOSS, x, y)
end

local function draw_bites()
  -- the 16 bites: little skulls on the wall between the horn and the office
  for b = 1, S.N do
    local c, r = (b - 1) % 8, (b - 1) // 8
    local x, y = 17 + c * 4, 9 + r * 4
    local v = 2 + math.floor((S.heights[b] or 0) * 4)
    if F.has_bite(b) then v = 10 end
    if (F.bite_flash[b] or 0) > 0 then v = 15 end
    FB.px(x + 1, y, v); FB.px(x, y + 1, v); FB.px(x + 1, y + 1, v); FB.px(x + 2, y + 1, v)
    FB.px(x, y + 2, v); FB.px(x + 2, y + 2, v); FB.px(x + 1, y + 2, math.max(1, v - 6))
  end
end

local function draw_hud()
  local left
  if F.msg_t > 0 and F.msg then left = F.msg
  elseif S.loading then left = "LOADING"
  elseif not F.running then left = "II FACTORY"
  else left = "FACTORY" end
  FB.text(left, 1, 0, 15)
  FB.text(string.format("%02d", F.count()), 56, 0, 12)
  FB.draw(MINI, 51, 1)
end

function F.draw()
  if not bg then draw_bg() end
  FB.load(bg)
  draw_bites()
  -- horn: a flash in the bell as it lets one go; skulls waiting show as a glow
  local waiting = 0
  for _, sk in ipairs(F.skulls) do if sk.state == "hold" then waiting = waiting + 1 end end
  if F.horn_flash > 0 then FB.hline(BELL_X - 4, BELL_X + 4, BELL_Y + 5, 12)
  elseif waiting > 0 then FB.px(BELL_X, BELL_Y + 5, 4 + math.min(waiting, 4) * 2) end
  draw_pipe_lumps()
  for b = 1, 4 do draw_belt(b) end
  draw_monsters()
  for b = 1, 4 do draw_imp(b) end
  draw_skulls()
  for b = 1, 3 do draw_tool(b) end
  draw_pail()
  -- the tar imp's pole, down into the pail
  do
    local imp = IMPS[4]
    FB.line(imp.x + 5, imp.y + 3, 35 + ((imp.anim > 0) and 2 or 0), 103 + ((imp.anim > 0) and 0 or 1), 7)
  end
  draw_boss()
  draw_hud()
end

return F
