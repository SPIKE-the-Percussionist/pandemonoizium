-- pandemoNOIZium :: DUNGEON (v1.3, map area 2: THE DEAD LANDS, place 4)
--
-- A self-running, free-timed (no clock) generative toy. An imp adventurer (sword and shield) works his
-- way down through a dungeon, one room per screen, side view; the screen flips when he leaves by a door
-- or drops off the bottom of a stairwell. Whatever he runs into plays a bite:
--   small creatures (rat, bat, spider, slime, zombie) ... short bites, each its own effect
--   chests .............................................. a bite + an effect (turkey leg, key, potion,
--                                                          gold, or a MIMIC that bites back)
--   spikes .............................................. short clicky hits as he jumps them
--   the imp killed ...................................... a bit-reducing burn-down (like the PACHINKO lava);
--                                                          he rises again at the last FIRE BOWL he passed
--                                                          (PARAMS > respawn: last fire bowl / this room / the start)
-- The dungeon is built from a room kit (SPIKE: option B): corridors (3-4 floors, ladders, jump gaps), stairwells
-- of 1-3 screens, and fire-bowl shrines. A new one is built when he reaches the bottom.
-- Rooms come back the way they were built when he walks them again (creatures too), but opened chests stay open.
-- Safety net: 3 deaths in one room and that room goes easy on him (fewer creatures, a turkey leg).
-- v1.3 round 1; round 2: the big ones (Echo creature, Grinder, in the HALL), keys + gates, the top-down HALL;
-- round 3: the LICH's throne room at the bottom. (round 2 so far: SHAFT, top-down HALL, ROPE BRIDGE, OSSUARY, keys + grated vault niches)

local FB = include("lib/fb")
local LART = include("lib/lich_art")      -- the LICH's throne room + the Lich (from the v11 mock-up)
local S

local D = {}

function D.init(fb, snd) FB = fb; S = snd end

local function p(id) return params:get(id) end

local TOP, WL, WR = 7, 3, 60            -- below the HUD; the inner faces of the side walls
local FLOOR = 124                       -- the bottom floor's top row
D.TOP, D.FLOOR = TOP, FLOOR
D.SIZES = { 12, 20, 32, 48 }            -- dungeon size: screens
D.SIZE_NAMES = { "small", "medium", "large", "huge" }
D.RESPAWN = { "last fire bowl", "this room", "the start" }
D.KINDS = { "rat", "bat", "spider", "slime", "zombie" }   -- the grid's picker, row 15 keys 1-5
D.ENERGY = 5                -- (a heart adds one more, up to D.ENERGY_MAX; back to 5 in a new dungeon)
D.ENERGY_MAX = 8
function D.max_energy() return (D.imp and D.imp.max) or D.ENERGY end

-- ---------- sprites (from the approved mock-ups, mock-ups/dungeon_*.py) ----------
local SP = {}
local function sp(name, rows) SP[name] = FB.sprite(rows) end
sp("imp", { "9...9.", ".aaa..", "af2aa.", ".a0a..", "..aaa.", ".aaaa.", ".a.a8.", ".a..a.", "a8..a8" })
sp("imp2", { "9...9.", ".aaa..", "af2aa.", ".a0a..", "..aaa.", ".aaaa.", ".a.a8.", ".a.a..", ".a8a8." })
sp("bat", { "8.......8", "88.4.4.88", ".88555.88", "..8f5f8..", "...555..." })
sp("bat2", { ".........", "...4.4...", "888555888", "8.8f5f8.8", "...555..." })
sp("slime", { "...666...", ".6688886.", "68f88f886", "688888886", "666666666" })
sp("slime2", { ".........", "...6666..", ".6688f8f6", "688888886", "666666666" })
sp("rat", { "....66.......", "...6aa6999...", "..898888889..", ".8f88888886.6", "c888888886666",   -- SPIKE's pick
  ".66.6..6.66.." })                                    -- (B, shortened to 13: dungeon_rat_short.py v1, B 13)
sp("rat2", { "....66.......", "...6aa6999...", "..898888889..", ".8f88888886..", "c888888886666",
  "..6.6.6..6.6." })
sp("spider", { "....6....", "6...6...6", ".6.888.6.", "6.88888.6", ".688f8f86", "6.88888.6", ".6.888.6.", "6.......6" })
sp("zombie", { "..666...", ".69996..", ".9c999..", ".99999..", "..9a9...", "99977...", "..7777..", "9997577.",
  "..7757..", "..7777..", "..7..7..", ".77..7..", ".7...77." })
sp("zombie2", { "..666...", ".69996..", ".9c999..", ".99999..", "..9a9...", "99977...", "..7777..", "9997577.",
  "..7757..", "..7777..", "...77...", "..7.7...", "..77.7.." })
sp("chest", { "..ccccc..", ".c99999c.", "c9999999c", "ccccfcccc", "c999f999c", "c9990999c", "c9999999c", "ccccccccc" })
sp("chest_open", { ".ccccccc.", "c9999999c", ".c55555c.", "ccccccccc", "c999f999c", "c9990999c", "c9999999c", "ccccccccc" })
sp("mimic", { ".ccccccc.", "c9999999c", "c9f999f9c", "cf.f.f.fc", "c.......c", "c.8888...", "cf.f.f.fc", "ccccfcccc",
  "c9990999c", "ccccccccc" })
sp("leg", { "....8888.", "...8aaaa8", "..8aacaa8", "..8aaaaa8", "...8aaa8.", "...ff88..", "..ff.....", "fff......", ".f......." })
sp("key", { "ff....", "f.ffff", "ff.f.f" })
sp("potion", { "..6..", ".666.", "..9..", ".9e9.", "9eee9", "9ece9", ".999." })      -- (round 1: not reviewed yet)
sp("heart", { ".cc.cc.", "cffcccc", "cfccccc", "ccccccc", ".ccccc.", "..ccc..", "...c..." })   -- (SPIKE: heart A)
sp("gold", { "..f..", ".fcf.", "fcccf", ".fcf.", "..f.." })                       -- (round 1: not reviewed yet)
sp("firebowl", { "...e.f.e...", "..e.fff.e..", "...ffbff...", "..9bbfbb9..", "88888888888", ".866666668.",
  "..8666668..", "...86668...", "...86668...", "...86668...", "..8666668..", ".888888888." })
sp("bones", { "8......8", ".666666.", "8......8" })
sp("oss_skull", { ".777.", "7ccc7", "c0c0c", ".ccc.", ".c.c." })     -- the OSSUARY's (dungeon_room3_options.py v3)
sp("oss_lit", { ".fff.", "fffff", "f0f0f", ".fff.", ".f.f." })
-- the big ones (v1.3 round 2): the FACTORY's Echo creature (belt 1) and Grinder (belt 3), copied as they are
sp("echo", { "......4.4.4.....", ".....4545454....", "...44555555544..", "..455f55f555554.", ".45555555555554.",
  ".455f55f5555554.", "4555555555555554", "777777755555554.", "f2f2f2f25555554.", "222222222555554.",
  "2222222225555544", "2f2f2f2f2555544.", "777777777554....", ".......44..44..." })
sp("echo_shut", { "......4.4.4.....", ".....4545454....", "...44555555544..", "..455f55f555554.", ".45555555555554.",
  ".455f55f5555554.", "4555555555555554", "777777755555554.", "f2f2f2f25555554.", ".f2f2f2f5555554.",
  "..77777775555544", "......4555555...", ".......4554.....", ".......44..44..." })
sp("grinder", { ".....444444.....", "...4466666644...", "..466666666664..", ".46666f66f66664.", ".46666666666664.",
  "bbbbb6666666664.", "........6666664.", "........6666664.", "000000666666664.", "........6666664.",
  "........6666664.", "bbbbb6666666664.", ".46666666666664.", "..466666666664..", "...4466666644...",
  "....55....55...." })
-- the LICH (v12 A hood, 2026-12-13: lib/lich_art.lua) and his soul jar (dungeon_lich_mockup.py v11)
SP.lich = FB.sprite(LART.lich.rows)
sp("jar", { "..555..", "..666..", ".99999.", "..9.9..", ".9...9.", "9e.c..9", "9.cfc.9", "9cfffc9", "9.cfc.9",
  ".9.c.9.", "..999.." })
-- (2026-12-13, SPIKE: it flew off screen) the jar tumbling forward on its side, and the soul getting out
-- (mock-ups/dungeon_hud_jar_mockup.py v1)
sp("jar_side", { "..9999...", ".9.c..9..", "6.cfc..99", "5cfffc.9.", "6.cfc..99", ".9.c..9..", "..9999..." })
sp("soul", { ".f.", "fcf", ".c.", ".9.", "..7", ".5." })
sp("hud_heart", { "cc.cc", "ccccc", ".ccc.", "..c.." })     -- (SPIKE: HUD pips option B)
-- how tall each creature stands, and where it lives
local KIND = {
  rat = { sp = "rat", sp2 = "rat2", w = 13, h = 6, speed = 16, hp = 1 },
  bat = { sp = "bat", sp2 = "bat2", w = 9, h = 5, speed = 6, hp = 1, air = true },
  spider = { sp = "spider", w = 9, h = 8, speed = 0, hp = 1, hang = true },
  slime = { sp = "slime", sp2 = "slime2", w = 9, h = 5, speed = 3, hp = 1 },
  zombie = { sp = "zombie", sp2 = "zombie2", w = 8, h = 13, speed = 4, hp = 2 },
  mimic = { sp = "mimic", w = 9, h = 10, speed = 0, hp = 3 },
  echo = { sp = "echo", w = 16, h = 14, speed = 3, hp = 4, big = true },
  grinder = { sp = "grinder", w = 16, h = 16, speed = 0, hp = 5, big = true },
}

-- ---------- state ----------
D.running = true
D.frame = 0
D.rooms = {}             -- the dungeon: { kind, seed, k, n, opened = {}, deaths = 0 }
D.ri = 1                 -- the room the imp is in
D.room = nil             -- that room, built: surfaces, track, creatures, chests, picture
D.shrine = 1             -- the last fire bowl he passed (a room index)
D.seed = 1
D.bite_flash = {}
D.last_bite = nil
D.msg, D.msg_t = nil, 0
D.gest = {}
D.puffs = {}
D.pops = {}              -- things popping out of chests
D.drops = {}             -- grid: where something was just dropped { c, r, t }
D.pick = 1               -- the grid's creature picker (D.KINDS)
D.deaths = 0             -- (tests)
D.kills = 0
D.dungeons = 0
D.imp = {}

-- (v1.3, SPIKE: only SLAIN and RISE AGAIN pop up in the game; the knobs still show their values here)
function D.say(s, frames) D.msg, D.msg_t = s, frames or 36 end

-- a small seeded random (rooms rebuild exactly the same each visit)
local function rng(seed)
  local s = math.floor(seed) % 2147483647
  if s <= 0 then s = s + 2147483646 end
  local r = {}
  function r.f() s = (s * 16807) % 2147483647; return (s - 1) / 2147483646 end
  function r.i(a, b) return a + math.floor(r.f() * (b - a + 1)) end
  function r.pick(t) return t[r.i(1, #t)] end
  return r
end

-- ---------- sound ----------
local function pan_of(x) return util.clamp((x - 32) / 26, -1, 1) * p("dg_width") end
local function flash(b, n) if b then D.bite_flash[b] = n or 6; D.last_bite = b end end
-- PARAMS > effects: how far the effects go (pitch shifts, crushing)
local function fx(o)
  local k = 0.3 + 1.4 * p("dg_fx")
  if o.semi then o.semi = o.semi * k end
  if o.semi_end then o.semi_end = o.semi_end * k end
  if o.bits then o.bits = math.floor(util.clamp(16 - (16 - o.bits) * k, 2, 16)) end
  return o
end

-- the bites with something in them (v1.3 notes, SPIKE: sometimes a kill made no sound). a creature or a chest
-- only carries a bite that's loud enough and long enough to hear; if none are, any bite
local function loud(r)
  local ok = {}
  for k = 1, S.N do
    local sl = S.slices and S.slices[k]
    if (S.heights[k] or 0) >= 0.2 and sl and sl.len >= 0.06 then ok[#ok + 1] = k end
  end
  if #ok == 0 then for k = 1, S.N do ok[k] = k end end
  return ok[r and r.i(1, #ok) or math.random(#ok)]
end
D.loud = loud

-- a creature's voice: when the imp hits it ("hit") and when it goes down ("die")
local VOICE = {
  rat = function(b, pan, amp, die)                         -- a squeak: up high, chopped short
    if die then S.stutter(b, fx({ semi = 7, semi_end = 12, glide = 0.2, chop = 1, pan = pan, amp = amp }), 2)
    else S.bite(b, fx({ semi = 9, chop = 2, pan = pan, amp = amp })) end
  end,
  bat = function(b, pan, amp, die)                         -- a flutter: fast chops, high
    S.stutter(b, fx({ semi = 5, chop = 2, pan = pan, amp = amp }), die and 5 or 3)
  end,
  spider = function(b, pan, amp, die)                      -- a creepy slide down as it drops
    S.bite(b, fx({ semi = 3, semi_end = die and -12 or -6, glide = die and 0.6 or 0.35, pan = pan, amp = amp }))
  end,
  slime = function(b, pan, amp, die)                       -- a muffled squelch, low
    S.fac(b, fx({ tone = die and -0.5 or -1, semi = die and -5 or -4, pan = pan, amp = amp, splinter = die and 2 or 0 }))
  end,
  zombie = function(b, pan, amp, die)                      -- the BONEYARD groan
    if die then
      S.loop(b, { semi = -5, hold = 0.4, fade = 2, sink = 0.7, chew = 0.7 * p("dg_fx") + 0.2, pan = pan, amp = amp })
    else
      S.bite(b, fx({ semi = -12, bits = 8, pan = pan, amp = amp }))
    end
  end,
  mimic = function(b, pan, amp, die)                       -- snaps shut: crushed, reversed slam
    S.bite(b, fx({ rev = true, bits = 5, semi = die and -9 or -5, pan = pan, amp = amp }))
  end,
  -- the big ones: longer bites, harsher effects
  echo = function(b, pan, amp, die, c)                     -- the bite echoes on, in its own free time
    S.echo(b, fx({ delay = c.delay or 0.3, fb = die and 0.85 or (0.4 + 0.35 * p("dg_fx")), semi = die and -3 or 0,
      pan = pan, amp = amp }))
  end,
  grinder = function(b, pan, amp, die)                     -- ground into a granular smear
    S.grind(b, { time = die and 1.6 or 0.5, smear = 0.4 + 0.55 * p("dg_fx"), pan = pan, amp = amp })
  end,
}
local function voice(c, die)
  local pan = pan_of(c.x + c.w / 2)
  VOICE[c.kind](c.bite, pan, die and 1 or 0.75, die, c)
  -- every kill lands: a short, low, crushed thump from the same bite under its own death sound
  if die then S.bite(c.bite, { semi = -12, bits = 6, dur = 0.14, pan = pan, amp = 0.55 }) end
  flash(c.bite, die and 10 or 6)
end

D.voice = voice

local function imp_bite() return D.last_bite or loud() end

-- ---------- building a room ----------
-- a room is surfaces to stand on (x0, x1, y = top row), ladders, a track for the imp to follow,
-- creatures, chests, and a picture drawn once
local function surface(R, x0, x1, y) local s = { x0 = x0, x1 = x1, y = y }; R.surf[#R.surf + 1] = s; return s end

-- the imp's track: x is the imp's left edge (6 px wide), y the row his feet stand on (a surface's top)
local function seg(R, k, t) t.k = k; R.track[#R.track + 1] = t end
local function walk(R, x0, x1, y, sag) if x0 ~= x1 then seg(R, "walk", { x0 = x0, x1 = x1, y = y, sag = sag }) end end
-- the rope bridge's deck sags in the middle (mock-ups/dungeon_room3_options.py v3, A)
local BR0, BR1, CL = 17, 47, 56
local function sag(t, depth) return math.floor(depth * math.sin(math.pi * t) + 0.5) end
local function jump(R, x0, x1, y, spikes) seg(R, "jump", { x0 = x0, x1 = x1, y = y, h = 7, spikes = spikes }) end
local function climb(R, x, y0, y1) seg(R, "climb", { x = x, y0 = y0, y1 = y1 }) end
local function drop(R, x, y0, y1) seg(R, "drop", { x = x, y0 = y0, y1 = y1 }) end
-- v1.3 round 2: a leap from one ledge down to another (SHAFT), a march up or down the floor seen from above
-- (HALL), and a gate he unlocks with a key (a stop, no length)
local function leap(R, x0, y0, x1, y1) seg(R, "leap", { x0 = x0, y0 = y0, x1 = x1, y1 = y1, h = 6 }) end
local function march(R, x, y0, y1) if y0 ~= y1 then seg(R, "march", { x = x, y0 = y0, y1 = y1 }) end end
local function gate_stop(R, x, y, g) seg(R, "gate", { x = x, y = y, gate = g }) end
-- the last few segments made belong to a vault: he only goes in with a key (or when the gate's open)
local function vault(R, from, g) for i = from, #R.track do R.track[i].vault = g end end

-- walk a floor from xa to xb, jumping whatever's in the way (gaps, spikes)
local function route(R, xa, xb, y, obst)
  local dir = (xb >= xa) and 1 or -1
  table.sort(obst, function(a, b) return (a[1] - b[1]) * dir < 0 end)
  local x = xa
  for _, o in ipairs(obst) do
    local o0, o1 = o[1], o[2]
    local from, to
    if dir > 0 then from, to = o0 - 8, o1 + 2 else from, to = o1 + 2, o0 - 8 end
    if (from - x) * dir >= 0 and (xb - to) * dir >= 0 then
      walk(R, x, from, y)
      jump(R, from, to, y, o.spikes)
      x = to
    end
  end
  walk(R, x, xb, y)
end


-- a creature, from the room's spawn list (built the same each visit)
local function spawn(R, kind, x, y, bite, extra)
  local K = KIND[kind]
  local c = { kind = kind, x = x, y = y, w = K.w, h = K.h, hp = K.hp, bite = bite, dir = -1, t = 0,
    state = "alive", id = (R.next_id or 0) + 1 }
  R.next_id = c.id                         -- ids only go up (the newest is always the highest)
  if extra then for k, v in pairs(extra) do c[k] = v end end
  c.home_y = c.home_y or y
  if K.hang then
    -- (SPIKE: sometimes the web thread was missing) keep him low enough that his thread always shows,
    -- even at the top of his swing: the swing shrinks where there's little room under the ceiling
    local top = (c.ceil or TOP) + c.h + 3
    c.hang = math.max(c.hang or top, top)
    c.swing = math.max(0, math.min(8, c.hang - top))
  end
  R.cre[#R.cre + 1] = c
  return c
end

local function populate(R, r, floors, avoid, kinds)
  -- floors: { y, x0, x1, ceil } stretches creatures can be put on. avoid: x ranges to keep clear
  local crowd = p("dg_crowd")
  if R.easy then crowd = crowd * 0.4 end
  local danger = p("dg_danger")
  for _, f in ipairs(floors) do
    local n = math.floor(crowd * (f.max or 3) + r.f())
    for _ = 1, n do
      local kind = r.pick(kinds or { "rat", "rat", "bat", "spider", "slime", "zombie", "bat", "slime", "zombie", "rat" })
      if kind == "spider" and f.y - (f.ceil or TOP) < 30 then kind = "rat" end   -- no room for him to hang
      local K = KIND[kind]
      local x
      for _ = 1, 12 do
        local tx = r.i(f.x0, math.max(f.x0, f.x1 - K.w))
        local ok = true
        -- (2026-12-13, SPIKE: corridors mostly empty) a keep-clear spot with a y only counts on that floor
        for _, a in ipairs(avoid) do
          if (not a.y or a.y == f.y) and tx + K.w >= a[1] - 2 and tx <= a[2] + 2 then ok = false end
        end
        for _, c in ipairs(R.cre) do if math.abs(c.home_y - f.y) < 4 and math.abs(c.x - tx) < 12 then ok = false end end
        if ok then x = tx break end
      end
      if x then
        local hp = K.hp + ((r.f() < danger * 0.6) and 1 or 0)
        if kind == "bat" then
          spawn(R, kind, x, f.y, loud(r), { hp = hp, fly = f.y - 16 - r.i(0, 6), floor = f.y })
        elseif kind == "spider" then
          local ceil = f.ceil or TOP
          spawn(R, kind, x, f.y, loud(r), { hp = hp, ceil = ceil, hang = f.y - 16 - r.i(0, 6), floor = f.y,
            ph = r.f() * 6 })
        else
          local c = spawn(R, kind, x, f.y, loud(r), { hp = hp, x0 = f.x0, x1 = f.x1, floor = f.y })
          c.dir = (r.f() < 0.5) and -1 or 1
        end
      end
    end
  end
end

local ITEMS = { "leg", "leg", "leg", "gold", "gold", "potion", "potion", "key", "mimic", "mimic" }
local function chest(R, r, x, y, id, items)
  local item = r.pick(items or ITEMS)
  if item == "mimic" and r.f() > 0.4 + p("dg_danger") * 0.6 then item = "gold" end
  if R.easy and item == "mimic" then item = "leg" end
  R.chests[#R.chests + 1] = { x = x, y = y, item = item, id = id, bite = loud(r) }
end

-- ---------- room kinds ----------
local BUILD = {}

-- a corridor: 3 or 4 floors joined by ladders that swap sides, one floor broken by a jump gap
BUILD.corridor = function(R, r)
  local n = r.i(3, 4)
  local fl = {}
  for i = 0, n - 1 do fl[i + 1] = TOP + 23 + math.floor(i * (FLOOR - TOP - 23) / (n - 1) + 0.5) end
  fl[n] = FLOOR
  R.door_in = { y0 = fl[1] - 12, y1 = fl[1] - 1 }
  R.door_out = { y0 = FLOOR - 12, y1 = FLOOR - 1 }
  local side = r.i(0, 1)
  local broken = r.i(1, n - 1)
  local xa = -6                                          -- in through the left door
  local spawns = {}
  -- (2026-12-13, SPIKE: corridors were usually empty at 100%) each keep-clear spot belongs to its own floor
  -- (the door in, a ladder's top and foot, the vault, the door out), not to every floor of the room
  local avoid = { { -10, 10, y = fl[1] } }
  for i = 1, n do
    local fy = fl[i]
    local ceil = (i > 1) and (fl[i - 1] + 4) or TOP
    if i == n then
      surface(R, WL + 1, WR - 1, fy)
      R.slabs[#R.slabs + 1] = { WL + 1, WR - 1, fy, 4 }
      local obst = {}
      if r.f() < p("dg_danger") * 0.8 then                -- spikes on the way out
        local lo, hi = math.min(xa, 64) + 10, 46
        if hi > lo then
          local sx = r.i(lo, hi)
          R.spikes[#R.spikes + 1] = { sx, sx + 8, fy }
          obst[#obst + 1] = { sx, sx + 8, spikes = true }
        end
      end
      local lo_c = math.max(8, xa + 10)
      if r.f() < p("dg_treasure") * 0.5 and lo_c <= 44 then
        local cx = r.i(lo_c, 44)
        local clash = false
        for _, o in ipairs(obst) do if cx + 9 >= o[1] - 8 and cx <= o[2] + 2 then clash = true end end
        if not clash then chest(R, r, cx, fy, i) end
      end
      -- a vault (v1.3 round 2): behind a gate in the dead end left of where he comes down, a better chest.
      -- he only goes in if he's carrying a key (or it's already open)
      if xa >= 34 and r.f() < 0.25 + p("dg_treasure") * 0.35 then
        -- (v1.3 notes, SPIKE: the cell door looked like a birdcage) a niche in the back wall, the chest inside,
        -- an iron grate across it (dungeon_vault_options.py v1, A). g.x = the niche's left edge
        local g = { id = #R.gates + 1, x = 6, y = fy }
        R.gates[#R.gates + 1] = g
        chest(R, r, 10, fy, 50, { "potion", "gold", "heart", "leg", "potion" })
        g.chest = R.chests[#R.chests]
        g.chest.gate = g
        local from = #R.track + 1
        walk(R, xa, 26, fy)
        gate_stop(R, 26, fy, g.id)
        walk(R, 26, 20, fy)
        walk(R, 20, xa, fy)
        vault(R, from, g.id)
        avoid[#avoid + 1] = { WL, 30, y = fy }
      end
      route(R, math.max(xa, -6), 64, fy, obst)
      spawns[#spawns + 1] = { y = fy, x0 = WL + 1, x1 = WR - 1, ceil = ceil }
    else
      local hole = (side == 1) and r.i(40, 52) or r.i(8, 18)
      side = 1 - side
      local segs = { { WL + 1, hole - 1 }, { hole + 6, WR - 1 } }
      local obst = {}
      -- the jump gap: always on his way, between where he came in and the ladder
      if i == broken and math.abs(hole - xa) > 26 then
        local lo, hi = math.min(xa, hole) + 12, math.max(xa, hole) - 12
        if hi > lo then
          local gx = r.i(lo, hi)
          local new = {}
          for _, s in ipairs(segs) do
            if gx > s[1] and gx + 5 < s[2] then new[#new + 1] = { s[1], gx - 1 }; new[#new + 1] = { gx + 6, s[2] }
            else new[#new + 1] = s end
          end
          segs = new
          obst[#obst + 1] = { gx, gx + 5 }
        end
      elseif r.f() < p("dg_danger") * 0.6 and math.abs(hole - xa) > 26 then     -- or spikes
        local lo, hi = math.min(xa, hole) + 10, math.max(xa, hole) - 16
        if hi > lo then
          local sx = r.i(lo, hi)
          R.spikes[#R.spikes + 1] = { sx, sx + 8, fy }
          obst[#obst + 1] = { sx, sx + 8, spikes = true }
        end
      end
      for _, s in ipairs(segs) do
        if s[2] - s[1] >= 2 then
          surface(R, s[1], s[2], fy)
          R.slabs[#R.slabs + 1] = { s[1], s[2], fy, 3 }
          spawns[#spawns + 1] = { y = fy, x0 = s[1], x1 = s[2], ceil = ceil, max = 2 }
        end
      end
      -- a chest on his way, if the treasure setting says so
      if r.f() < p("dg_treasure") * 0.5 then
        local a, b = math.min(xa, hole), math.max(xa, hole)
        a, b = math.max(a + 8, WL + 2), b - 12
        if b > a then
          local cx = r.i(a, b)
          local clash = false
          for _, o in ipairs(obst) do if cx + 9 >= o[1] - 8 and cx <= o[2] + 2 then clash = true end end
          if not clash then chest(R, r, cx, fy, i) end
        end
      end
      route(R, xa, hole, fy, obst)
      climb(R, hole, fy, fl[i + 1])
      R.ladders[#R.ladders + 1] = { hole, fy - 6, fl[i + 1] - 1 }
      avoid[#avoid + 1] = { hole - 2, hole + 8, y = fy }             -- the ladder's top
      avoid[#avoid + 1] = { hole - 2, hole + 8, y = fl[i + 1] }      -- and its foot
      xa = hole
    end
  end
  avoid[#avoid + 1] = { 54, 70, y = FLOOR }
  for _, c in ipairs(R.chests) do avoid[#avoid + 1] = { c.x, c.x + 9, y = c.y } end
  for _, s in ipairs(R.spikes) do avoid[#avoid + 1] = { s[1], s[2], y = s[3] } end
  populate(R, r, spawns, avoid)
  -- torches here and there
  -- (v1.3 notes, SPIKE: a torch sometimes hung behind a ladder) a spot that hits a ladder is skipped
  for _ = 1, r.i(1, 3) do
    local tx, ty = r.i(8, 54), fl[r.i(1, n)] - 18
    local clear = true
    for _, l in ipairs(R.ladders) do
      if tx + 2 >= l[1] and tx - 2 <= l[1] + 5 and ty + 3 >= l[2] and ty - 2 <= l[3] then clear = false end
    end
    if clear then R.torches[#R.torches + 1] = { tx, ty } end
  end
end

-- a stairwell: screen k of n (mock-ups/dungeon_stretch_mockup.py). two flights zigzag down; all but the
-- last run off the bottom onto the next screen, where he lands at the top left
local function flight(R, x, y, d, n, draw_only)
  local steps = {}
  for i = 0, n - 1 do
    local sx, sy = x + d * i * 4, y + i * 4
    local x0, x1 = sx, sx + 3
    if d < 0 then x0, x1 = sx - 3, sx end
    steps[#steps + 1] = { x0, x1, sy }
    if not draw_only and x0 >= WL + 1 and sy <= 127 then surface(R, math.max(x0, WL + 1), x1, sy) end
  end
  R.flights[#R.flights + 1] = steps
  return steps
end

BUILD.stairs = function(R, r)
  local k, n = R.k or 1, R.n or 1
  local y0
  if k == 1 then
    R.door_in = { y0 = 18, y1 = 29 }
    y0 = 30
    walk(R, -6, 9, y0)
  else
    flight(R, 12, TOP - 8, 1, 3, true)                     -- the last steps of the screen above, cut by the top
    y0 = 14
    R.from_top = true
    drop(R, 6, -4, y0)
    walk(R, 6, 9, y0)
  end
  surface(R, WL + 1, 12, y0)
  R.slabs[#R.slabs + 1] = { WL + 1, 12, y0, 3 }
  -- flight 1: down to the right
  local f1 = flight(R, 13, y0, 1, 11)
  local x, prev = 9, y0
  for _, st in ipairs(f1) do
    if st[3] ~= prev then drop(R, x, prev, st[3]); prev = st[3] end
    walk(R, x, st[1] + 1, prev)
    x = st[1] + 1
  end
  local land = prev + 4
  surface(R, 49, WR - 1, land)
  R.slabs[#R.slabs + 1] = { 49, WR - 1, land, 3 }
  drop(R, x, prev, land)
  prev = land
  -- flight 2: back down to the left
  local last = (k == n)
  local f2 = flight(R, 48, land + 3, -1, last and math.min(11, (107 - (land + 3)) // 4 + 1) or 14)
  for _, st in ipairs(f2) do
    if st[1] < WL + 1 then break end
    walk(R, x, st[1] + 1, prev)
    drop(R, st[1] + 1, prev, st[3])
    x, prev = st[1] + 1, st[3]
  end
  local spawns = {}
  local avoid = {}
  if last then
    -- down onto the floor and out of the door at the bottom right
    surface(R, WL + 1, WR - 1, FLOOR)
    R.slabs[#R.slabs + 1] = { WL + 1, WR - 1, FLOOR, 4 }
    R.door_out = { y0 = FLOOR - 12, y1 = FLOOR - 1 }
    drop(R, x, prev, FLOOR)
    local obst = {}
    local spikes = r.f() < p("dg_danger") * 0.8
    if spikes then
      R.spikes[#R.spikes + 1] = { 36, 52, FLOOR }
      obst[#obst + 1] = { 36, 52, spikes = true }
      avoid[#avoid + 1] = { 28, 54 }
    end
    if r.f() < p("dg_treasure") * 0.6 then
      local cx = r.i(x + 12, spikes and 18 or 44)
      if cx >= x + 12 then chest(R, r, cx, FLOOR, 1); avoid[#avoid + 1] = { cx - 8, cx + 12 } end
    end
    route(R, x, 64, FLOOR, obst)
    avoid[#avoid + 1] = { x - 2, x + 8 }
    avoid[#avoid + 1] = { 54, 70 }
    spawns[#spawns + 1] = { y = FLOOR, x0 = WL + 1, x1 = WR - 1, ceil = prev + 8, max = 2 }
  else
    drop(R, x, prev, 136)                                  -- off the bottom: on down to the next screen
  end
  -- the creatures (v1.3 notes, SPIKE: more of a mix). a handful of spots, filled at random, each from its own
  -- pool: walkers on the steps (they stand their ground), something on the landing, things in the air
  local crowd = p("dg_crowd") * (R.easy and 0.4 or 1)
  local danger = p("dg_danger")
  local function hp(kind) return KIND[kind].hp + ((r.f() < danger * 0.6) and 1 or 0) end
  local spots = {
    function()                                        -- on a step of flight 1
      local st = f1[r.i(4, 9)]
      local kind = r.pick({ "zombie", "slime", "slime", "zombie", "slime" })
      local K = KIND[kind]
      spawn(R, kind, st[1] + 2 - K.w // 2, st[3], loud(r), { hp = hp(kind), dir = -1, still = true, floor = st[3] })
    end,
    function()                                        -- on a step of flight 2
      local st = f2[r.i(3, 7)]
      if st[3] >= 118 or st[1] < WL + 1 then return end
      local kind = r.pick({ "zombie", "slime", "slime", "zombie", "slime" })
      local K = KIND[kind]
      spawn(R, kind, st[1] + 2 - K.w // 2, st[3], loud(r), { hp = hp(kind), dir = 1, still = true, floor = st[3] })
    end,
    function()                                        -- on the landing
      local kind = r.pick({ "rat", "rat", "slime", "zombie" })
      local K = KIND[kind]
      spawn(R, kind, WR - K.w, land, loud(r), { hp = hp(kind), dir = -1, still = true, floor = land })
    end,
    function()                                        -- in the air over flight 1
      local st = f1[r.i(5, 9)]
      if r.f() < 0.5 then
        spawn(R, "spider", st[1] - 2, st[3], loud(r), { ceil = TOP, hang = st[3] - 14 - r.i(0, 6), floor = st[3],
          ph = r.f() * 6, hp = 1 })
      else
        spawn(R, "bat", st[1] - 2, st[3], loud(r), { fly = st[3] - 14 - r.i(0, 4), floor = st[3], hp = 1 })
      end
    end,
    function()                                        -- in the air over flight 2
      local st = f2[r.i(3, 6)]
      if r.f() < 0.5 then
        spawn(R, "bat", st[1] - 2, st[3], loud(r), { fly = st[3] - 14 - r.i(0, 4), floor = st[3], hp = 1 })
      else
        spawn(R, "spider", st[1] - 2, st[3], loud(r), { ceil = TOP, hang = st[3] - 14 - r.i(0, 6), floor = st[3],
          ph = r.f() * 6, hp = 1 })
      end
    end,
  }
  for i = #spots, 2, -1 do local j = r.i(1, i); spots[i], spots[j] = spots[j], spots[i] end
  local n_spots = math.min(#spots, math.floor(crowd * 4 + r.f() * 1.5))
  for i = 1, n_spots do spots[i]() end
  populate(R, r, spawns, avoid)
  R.torches[#R.torches + 1] = { 36, (y0 > 20) and (y0 - 8) or 24 }
  R.torches[#R.torches + 1] = { 20, land + 8 }
end

-- a shrine: one floor, the fire bowl in the middle. he rises here when he dies (PARAMS > respawn)
BUILD.shrine = function(R, r)
  R.door_in = { y0 = FLOOR - 12, y1 = FLOOR - 1 }
  R.door_out = { y0 = FLOOR - 12, y1 = FLOOR - 1 }
  surface(R, WL + 1, WR - 1, FLOOR)
  R.slabs[#R.slabs + 1] = { WL + 1, WR - 1, FLOOR, 4 }
  -- a gallery above, just stonework
  R.slabs[#R.slabs + 1] = { WL + 1, 22, 64, 3 }
  R.slabs[#R.slabs + 1] = { 41, WR - 1, 64, 3 }
  R.bowl = { x = 26, y = FLOOR }
  R.sigil = true                    -- (SPIKE: the chaos sigil on the wall, skull piles on the ledges)
  route(R, -6, 64, FLOOR, {})
  R.torches[#R.torches + 1] = { 12, 96 }
  R.torches[#R.torches + 1] = { 51, 96 }
  R.torches[#R.torches + 1] = { 6, 40 }             -- (the middle torch moved out to the sides for the sigil)
  R.torches[#R.torches + 1] = { 57, 40 }
end

-- a SHAFT (mock-ups/dungeon_rooms_mockup.py v5, A): a tall drop, ledges zigzagging down. he leaps from ledge to
-- ledge, poking along each one, then drops to the floor and out under the last ledge. bats; grit falling
BUILD.shaft = function(R, r)
  R.door_in = { y0 = 10, y1 = 21 }
  R.door_out = { y0 = FLOOR - 12, y1 = FLOOR - 1 }
  local L = { { WL + 1, 20, 22 }, { 40, WR - 1, 38 }, { WL + 1, 22, 56 }, { 36, WR - 1, 74 }, { WL + 1, 26, 92 },
    { 34, WR - 1, 110 } }
  for _, l in ipairs(L) do surface(R, l[1], l[2], l[3]); R.slabs[#R.slabs + 1] = { l[1], l[2], l[3], 3 } end
  surface(R, WL + 1, WR - 1, FLOOR)
  R.slabs[#R.slabs + 1] = { WL + 1, WR - 1, FLOOR, 4 }
  R.grit = true
  local avoid = { { -10, 8 } }
  if r.f() < p("dg_treasure") * 0.8 then
    local cl = r.pick({ 2, 4, 6 })
    chest(R, r, 51, L[cl][3], cl)
    avoid[#avoid + 1] = { 48, 60 }
  end
  walk(R, -6, 14, 22)
  leap(R, 14, 22, 42, 38)
  walk(R, 42, 46, 38); walk(R, 46, 40, 38)
  leap(R, 40, 38, 12, 56)
  walk(R, 12, 6, 56); walk(R, 6, 14, 56)
  leap(R, 14, 56, 40, 74)
  walk(R, 40, 46, 74); walk(R, 46, 40, 74)
  leap(R, 40, 74, 12, 92)
  walk(R, 12, 6, 92); walk(R, 6, 14, 92)
  -- (SPIKE: he skipped the last ledge) onto it, a look along, then off its left end to the floor and out
  leap(R, 14, 92, 40, 110)
  walk(R, 40, 46, 110); walk(R, 46, 29, 110)
  drop(R, 29, 110, FLOOR)
  walk(R, 29, 64, FLOOR)
  local airy = { "bat", "bat", "bat", "rat", "slime", "zombie", "spider", "bat" }
  populate(R, r, {
    { y = 38, x0 = 40, x1 = WR - 1, max = 1 }, { y = 56, x0 = WL + 1, x1 = 22, max = 1 },
    { y = 74, x0 = 36, x1 = WR - 1, max = 1 }, { y = 92, x0 = WL + 1, x1 = 26, max = 1 },
    { y = 110, x0 = 34, x1 = WR - 1, max = 1 },
    { y = FLOOR, x0 = 30, x1 = WR - 1, max = 2, ceil = 113 },
  }, avoid, airy)
  R.torches[#R.torches + 1] = { 52, 28 }
  R.torches[#R.torches + 1] = { 12, 82 }
end

-- the ROPE BRIDGE (SPIKE's first pick to replace the CISTERN; dungeon_room3_options.py v3, A): two cliffs and a
-- plank bridge over a chasm. as he crosses, the planks snap behind him and tumble into the dark, each one a bite
-- sinking in pitch as it falls. (they're back the next time he comes through)
BUILD.bridge = function(R, r)
  R.door_in = { y0 = CL - 12, y1 = CL - 1 }
  R.door_out = { y0 = CL - 12, y1 = CL - 1 }
  R.bridge = true
  surface(R, WL + 1, BR0, CL)
  surface(R, BR0 + 1, BR1 - 1, CL).deck = true
  surface(R, BR1, WR - 1, CL)
  R.planks = {}
  for x = 18, 45, 3 do                            -- 2 wide, a gap, each with its own bite
    local t = (x + 1 - BR0) / 30
    R.planks[#R.planks + 1] = { x = x, y = CL + sag(t, 4), ry = CL - 8 + sag(t, 3), state = "on", bite = loud(r) }
  end
  walk(R, -6, 64, CL, true)
  -- (v1.3 notes, SPIKE: always something on the far side) either cliff, both or neither, at random
  local function cliff(x0, x1)
    local kind = r.pick({ "slime", "zombie", "slime" })
    local K = KIND[kind]
    local c = spawn(R, kind, r.i(x0, x1 - K.w), CL, loud(r),
      { hp = K.hp + ((r.f() < p("dg_danger") * 0.6) and 1 or 0), x0 = x0, x1 = x1, floor = CL })
    c.dir = (r.f() < 0.5) and -1 or 1
  end
  local odds = p("dg_crowd") * 0.6 * (R.easy and 0.4 or 1)
  if r.f() < odds then cliff(WL + 4, BR0) end
  if r.f() < odds then cliff(BR1, WR - 1) end
  if r.f() < p("dg_crowd") * 1.2 then
    spawn(R, "bat", r.i(22, 34), CL, loud(r), { fly = CL - 14 - r.i(0, 4), floor = CL, hp = 1 })
  end
  if r.f() < p("dg_crowd") then
    spawn(R, "bat", r.i(20, 36), 96, loud(r), { fly = 90 + r.i(0, 10), floor = 200, hp = 1 })   -- down in the chasm
  end
  R.torches[#R.torches + 1] = { 9, 36 }
  R.torches[#R.torches + 1] = { 54, 30 }
end

-- the OSSUARY (dungeon_room3_options.py v3, B; SPIKE: the skulls from all the other places come back): the walls
-- are skulls in niches. as he walks by, each column lights and chatters, skull after skull, each its own bite,
-- pitched up the column like a chord spelled out (a skull xylophone playing his path)
BUILD.ossuary = function(R, r)
  R.door_in = { y0 = 30, y1 = 43 }
  R.door_out = { y0 = FLOOR - 12, y1 = FLOOR - 1 }
  surface(R, WL + 1, WR - 1, 44); R.slabs[#R.slabs + 1] = { WL + 1, WR - 1, 44, 4 }
  -- (v1.3 notes, SPIKE: stagger the ladders so he crosses every floor) right ladder down to the middle floor,
  -- the middle floor walked right to left, the left ladder down, the bottom floor walked left to right
  surface(R, 11, WR - 1, 88); R.slabs[#R.slabs + 1] = { 11, WR - 1, 88, 4 }
  surface(R, WL + 1, WR - 1, FLOOR); R.slabs[#R.slabs + 1] = { WL + 1, WR - 1, FLOOR, 4 }
  R.ladders[#R.ladders + 1] = { 50, 38, 87 }
  R.ladders[#R.ladders + 1] = { 5, 82, 123 }
  -- the niches: { floor, first row, last row }
  R.skulls = {}
  for _, band in ipairs({ { 44, TOP + 3, 38 }, { 88, 52, 82 }, { FLOOR, 95, 118 } }) do
    local row = 0
    for ny = band[2], band[3] - 1, 9 do
      row = row + 1
      for nx = 6, 57, 8 do
        local skip = false                    -- no niche where a ladder runs
        for _, l in ipairs(R.ladders) do
          if nx + 6 >= l[1] and nx <= l[1] + 5 and ny + 7 >= l[2] and ny <= l[3] then skip = true end
        end
        if not skip then
          R.skulls[#R.skulls + 1] = { x = nx, y = ny, floor = band[1], row = row, bite = loud(r), lit = 0 }
        end
      end
    end
  end
  R.under = function()
    for _, sk in ipairs(R.skulls) do
      local nx, ny = sk.x, sk.y
      for yy = ny, ny + 6 do
        for xx = nx, nx + 6 do FB.px(xx, yy, (yy == ny or xx == nx or xx == nx + 6) and 1 or 0) end
      end
      FB.hline(nx, nx + 6, ny + 7, 4)
      local s = SP.oss_skull
      FB.outline(s, nx + 1, ny + 1); FB.draw(s, nx + 1, ny + 1)
    end
    for _, a in ipairs({ 24, 40 }) do FB.line(a, 87, a + 4, 86, 7); FB.px(a - 1, 87, 9); FB.px(a + 5, 86, 9) end
  end
  -- (2026-12-13) keep-clear spots per floor (the door in, each ladder's top and foot, the chest), like the corridor
  local avoid = { { -10, 10, y = 44 }, { 46, 58, y = 44 }, { 46, 58, y = 88 }, { 0, 14, y = 88 }, { 0, 14, y = FLOOR } }
  if r.f() < p("dg_treasure") * 0.7 then
    local cx = r.i(18, 34)
    chest(R, r, cx, 88, 1); avoid[#avoid + 1] = { cx - 2, cx + 18, y = 88 }
  end
  walk(R, -6, 50, 44)
  climb(R, 50, 44, 88)
  walk(R, 50, 5, 88)
  climb(R, 5, 88, FLOOR)
  walk(R, 5, 64, FLOOR)
  populate(R, r, { { y = 44, x0 = 12, x1 = 44, max = 1 }, { y = 88, x0 = 14, x1 = 48, max = 2 },
    { y = FLOOR, x0 = 14, x1 = 52, max = 1 } }, avoid)   -- (SPIKE: no torch on the bottom floor)
end

-- the HALL (v5, B: SPIKE "FRACKEN AWESOME"): seen from above. he comes in at the top door, wanders the
-- flagstones along the lanes between the pillars (maybe to a chest in a corner), and leaves by the bottom door.
-- creatures keep their side-on sprites, like the old 8-bit adventure games
local HALL_ROWS, HALL_COLS = { 30, 70, 118 }, { 4, 22, 29, 36, 54 }
BUILD.hall = function(R, r)
  R.topdown = true
  for _, y in ipairs(HALL_ROWS) do surface(R, WL + 1, WR - 1, y) end
  R.torches[#R.torches + 1] = { 10, 11 }
  R.torches[#R.torches + 1] = { 53, 11 }
  local x, y = 29, 30
  march(R, 29, 18, 30)
  local function lane(cx) for _, c in ipairs(HALL_COLS) do if c == cx then return true end end end
  local function go(tx, ty)
    if ty ~= y then
      local col = lane(tx) and tx or 29
      walk(R, x, col, y); march(R, col, y, ty)
      x, y = col, ty
    end
    walk(R, x, tx, y); x = tx
  end
  local stops = {}
  local avoid = {}
  if r.f() < p("dg_treasure") * 0.8 then
    local c = r.pick({ { 50, 30 }, { 50, 118 }, { 5, 118 }, { 5, 30 } })
    chest(R, r, c[1], c[2], 1)
    stops[#stops + 1] = { (c[1] > 30) and (c[1] - 7) or (c[1] + 10), c[2] }
    avoid[#avoid + 1] = { c[1] - 8, c[1] + 18 }
  end
  -- (v1.3 notes, SPIKE: the imp kept clear of everything) the creatures go down first, anywhere on the rows
  -- (the middle runner too), then he heads for one or two of them
  populate(R, r, { { y = 30, x0 = WL + 1, x1 = WR - 1, max = 1 }, { y = 70, x0 = WL + 1, x1 = WR - 1, max = 2 },
    { y = 118, x0 = WL + 1, x1 = WR - 1, max = 2 } }, avoid, { "rat", "rat", "slime", "zombie", "bat", "zombie", "slime" })
  -- (v1.3 round 2, SPIKE: the big ones only in the HALL, one at most) the Echo creature or the Grinder, on the
  -- middle or the bottom row. he always goes to it and fights it out
  local big
  if r.f() < p("dg_big") * (R.easy and 0.3 or 1) then
    local kind = r.pick({ "echo", "grinder" })
    local K = KIND[kind]
    local row = r.pick({ 70, 118 })
    for _ = 1, 12 do
      local tx = r.i(WL + 2, WR - 2 - K.w)
      local ok = true
      for _, a in ipairs(avoid) do if tx + K.w >= a[1] - 2 and tx <= a[2] + 2 then ok = false end end
      if ok then
        -- small ones in its way on that row make room
        for i = #R.cre, 1, -1 do
          local c = R.cre[i]
          if (c.floor or c.y) == row and c.x + c.w >= tx - 6 and c.x <= tx + K.w + 6 then table.remove(R.cre, i) end
        end
        big = spawn(R, kind, tx, row, loud(r), { hp = K.hp + ((r.f() < p("dg_danger")) and 2 or 0), x0 = WL + 1,
          x1 = WR - 1, floor = row, delay = 0.12 + r.f() * 0.45 })
        big.dir = (tx > 29) and -1 or 1
        break
      end
    end
  end
  local prey = {}
  for _, c in ipairs(R.cre) do if c ~= big then prey[#prey + 1] = c end end
  for i = #prey, 2, -1 do local j = r.i(1, i); prey[i], prey[j] = prey[j], prey[i] end
  if big then stops[#stops + 1] = { util.clamp(math.floor(big.x + big.w / 2 - 3), 4, 54), big.floor } end
  for i = 1, math.min(#prey, big and r.i(0, 1) or r.i(1, 2)) do
    local c = prey[i]
    stops[#stops + 1] = { util.clamp(math.floor(c.x + c.w / 2 - 3), 4, 54), c.floor or c.y }
  end
  if #stops == 0 then stops[#stops + 1] = { r.pick({ 4, 22, 36, 54 }), r.pick(HALL_ROWS) } end
  for i = #stops, 2, -1 do local j = r.i(1, i); stops[i], stops[j] = stops[j], stops[i] end
  for _, st in ipairs(stops) do go(st[1], st[2]) end
  go(29, 118)
  march(R, 29, 118, 140)
end

-- the LICH's THRONE ROOM (round 3; v11 mock-up, SPIKE "AWESOME"): the last room of every dungeon, seen from above.
-- he comes in at the bottom door and walks up the carpet. the Lich casts spells at him (fire bolt, ice shard, dark
-- wave) and raises zombies from cracks in the floor; he fights them off, strikes the Lich (it only drives him back),
-- then smashes the soul jar on the pedestal: the glass shatters, the soul escapes, the Lich burns away. then out by
-- the bottom door, and a new dungeon. killed here: he rises at the fire bowl before, the jar whole again
local function event(R, x, y, ev) seg(R, "event", { x = x, y = y, ev = ev }) end
BUILD.throne = function(R, r)
  R.throne, R.topdown = true, true
  for _, y in ipairs({ 62, 86, 104 }) do surface(R, WL + 1, WR - 1, y) end
  march(R, 29, 140, 104)
  event(R, 29, 104, "raise")                   -- zombies claw up out of the floor: he fights them off
  march(R, 29, 104, 62)
  event(R, 29, 62, "strike")                   -- up to the Lich: his blows only drive it back
  event(R, 29, 62, "raise2")                   -- driven back, it raises more of them, right beside him
  march(R, 29, 62, 86)
  walk(R, 29, 39, 86)
  event(R, 39, 86, "raise3")                   -- (2026-12-13) sometimes: one last few, guarding the jar
  event(R, 39, 86, "smash")                    -- the jar on the pedestal: smashed
  walk(R, 39, 29, 86)
  march(R, 29, 86, 140)
  R.lich = { x = 23, y = 22, back = 0, flinch = 0, flash = 0, state = "alive", t = 0 }
  R.jar = { x = 48, y = 65, state = "on" }
  R.lbite = loud(r)
  -- (2026-12-13, SPIKE: the fight was too quick and easy, make it more random) every time he comes in, the
  -- dice are rolled again (math.random, not the room's seed): how many rise in each wave and through which
  -- cracks (from these pools), how many blows it takes, whether the Lich hits back, whether a 3rd wave guards
  -- the jar. R.easy (3 deaths here) still eases all of it.
  R.pools = {
    { { 9, 100 }, { 46, 96 }, { 12, 74 }, { 42, 102 }, { 4, 86 }, { 20, 96 } },
    { { 8, 66 }, { 44, 60 }, { 14, 58 }, { 40, 54 } },
    { { 8, 80 }, { 18, 100 }, { 48, 102 } },
  }
  R.waves = {}                                 -- wave -> the cracks they came up through (drawn from then on)
  R.cast_t = 2.0
  R.spells = {}
end

-- ---------- the picture of a room (drawn once, when he walks in) ----------
local function bricks(x0, y0, x1, y1, base, lit)
  for y = y0, math.min(y1, 127) do
    local row = (y - y0) // 3
    for x = x0, x1 do
      local off = (row % 2 == 1) and 3 or 0
      local mortar = (y - y0) % 3 == 2 or (x + off) % 6 == 5
      FB.px(x, y, mortar and 1 or (base + (((x * 7 + row * 5) % 11 == 0) and 1 or 0)))
    end
  end
  if lit then FB.hline(x0, x1, y0, lit) end
end

local SKULL = FB.sprite({ ".c.", "cfc", "0c0" })
-- the HALL from above, exactly as the v5 mock-up draws it
local function paint_hall(R)
  local FT, FBm, FL, FR = 18, 123, 4, 59
  for y = FT, FBm do
    for x = FL, FR do
      local mort = (y - FT) % 8 == 7 or (x - FL + ((((y - FT) // 8) % 2 == 1) and 4 or 0)) % 8 == 7
      FB.px(x, y, mort and 0 or (((x * 3 + y * 5) % 13 ~= 0) and 1 or 2))
    end
  end
  for _, c in ipairs({ { 12, 60 }, { 44, 104 }, { 50, 30 } }) do
    FB.line(c[1], c[2], c[1] + 3, c[2] + 2, 1); FB.px(c[1] + 4, c[2] + 2, 1)
  end
  bricks(0, TOP, 63, FT - 1, 4, 7)
  for y = FT, 127 do
    for _, x in ipairs({ 0, 1, 2, 3, 60, 61, 62, 63 }) do FB.px(x, y, (x == 3 or x == 60) and 6 or 4) end
  end
  for y = 124, 127 do FB.hline(0, 63, y, (y == 124) and 6 or 4) end
  for y = TOP + 2, FT - 1 do
    for x = 28, 35 do FB.px(x, y, (y == TOP + 2 and (x == 28 or x == 35)) and 4 or 0) end
  end
  for y = 124, 127 do FB.hline(28, 35, y, 0) end
  for y = FT, 123 do
    for x = 27, 36 do
      local v
      if x == 27 or x == 36 then v = 6 elseif x == 28 or x == 35 then v = 1
      else v = ((((y // 3) + x) % 4) ~= 0) and 3 or 4 end
      FB.px(x, y, v)
    end
  end
  local function pillar(cx, cy)
    local rr = 5
    for dy = -rr - 1, rr + 2 do
      for dx = -rr - 1, rr + 2 do
        if (dx - 2) ^ 2 + (dy - 2) ^ 2 <= rr * rr and dx * dx + dy * dy > rr * rr then FB.px(cx + dx, cy + dy, 0) end
      end
    end
    for dy = -rr, rr do
      for dx = -rr, rr do
        local d = dx * dx + dy * dy
        if d <= rr * rr then
          local v = 6
          if dx + dy < -3 then v = 9 end
          if dx + dy > 3 then v = 4 end
          if d > (rr - 1) ^ 2 then v = (dx + dy < 0) and 8 or 3 end
          FB.px(cx + dx, cy + dy, v)
        end
      end
    end
  end
  pillar(15, 42); pillar(48, 42); pillar(15, 96); pillar(48, 96)
  FB.outline(SKULL, 8, 112); FB.draw(SKULL, 8, 112)
  FB.line(52, 72, 55, 74, 8); FB.px(51, 72, 10); FB.px(56, 74, 10)
  R.bg = FB.save()
end

-- the shrine's CHAOS SIGIL (SPIKE's reference picture; mock-ups/dungeon_shrine_sigil_v3.py, C 17): eight fat
-- arrows with big heads out of a solid hub with a hole. carved stone, and glowing while this shrine is where
-- he'll rise again. worked out once (each pixel tested at 4x4 points), then painted into the room picture
local SIG_X, SIG_Y, SIG_R = 31, 33, 17
local sig_on
local function sigil_pixels()
  if sig_on then return sig_on end
  local R = SIG_R
  local sw, hw, hl, hole = 0.12 * R, 0.245 * R, 0.245 * R, 0.13 * R
  local cs, sn = {}, {}
  for k = 0, 7 do cs[k] = math.cos(k * math.pi / 4); sn[k] = math.sin(k * math.pi / 4) end
  local function inside(x, y)
    local dx, dy = x - SIG_X, y - SIG_Y
    if dx * dx + dy * dy < hole * hole then return false end
    for k = 0, 7 do
      local al = dx * cs[k] + dy * sn[k]
      local pp = math.abs(-dx * sn[k] + dy * cs[k])
      if al >= 0 and al <= R - hl and pp <= sw then return true end
      if al >= R - hl and al <= R and pp <= hw * (R - al) / hl then return true end
    end
    return false
  end
  sig_on = {}
  for y = SIG_Y - R - 2, SIG_Y + R + 2 do
    for x = SIG_X - R - 2, SIG_X + R + 2 do
      local n = 0
      for i = 0, 3 do for j = 0, 3 do if inside(x + (i + 0.5) / 4, y + (j + 0.5) / 4) then n = n + 1 end end end
      if n >= 7 then sig_on[y * 64 + x] = true end
    end
  end
  return sig_on
end
local function paint_sigil(lit)
  local on = sigil_pixels()
  local function is(x, y) return on[y * 64 + x] end
  local body, hi, edge = 5, 8, 3
  if lit then
    body, hi, edge = 12, 15, 10                        -- (SPIKE: no halo, it made it soft and fuzzy)
  else
    for k in pairs(on) do                              -- carved: a shadow down-right
      local x, y = k % 64, k // 64
      if not is(x + 1, y + 1) then FB.px(x + 1, y + 1, 2) end
    end
  end
  for k in pairs(on) do
    local x, y = k % 64, k // 64
    local v = body
    if not is(x - 1, y) or not is(x, y - 1) then v = hi
    elseif not is(x + 1, y) or not is(x, y + 1) then v = edge end
    FB.px(x, y, v)
  end
  if lit then FB.px(SIG_X, SIG_Y, 9) end                -- deep in the hole, a glow
end
-- skulls piled on the shrine's ledges, 3 + 2 + 1 (just scenery)
local function skull_pile(x0, fy)
  for row, n in ipairs({ 3, 2, 1 }) do
    for i = 0, n - 1 do
      local x, y = x0 + (row - 1) * 3 + i * 6, fy - 5 - (row - 1) * 4
      FB.outline(SP.oss_skull, x, y); FB.draw(SP.oss_skull, x, y)
    end
  end
end

local function paint(R)
  FB.clear()
  if R.throne then FB.load(LART.picture(LART.room)); R.bg = FB.save(); return end
  if R.topdown then return paint_hall(R) end
  local r = rng(R.seed + 77)
  -- the back wall: faint bricks, just enough to read as a room
  for y = TOP, 127 do
    local row = (y - TOP) // 4
    for x = WL + 1, WR - 1 do
      if (y - TOP) % 4 == 3 or (x + ((row % 2 == 1) and 4 or 0)) % 8 == 7 then
        if r.f() < 0.25 then FB.px(x, y, 1) end
      end
    end
  end
  bricks(0, TOP, WL, 127, 3)
  bricks(WR, TOP, 63, 127, 3)
  for _, s in ipairs(R.slabs) do bricks(s[1], s[3], s[2], s[3] + s[4] - 1, 4, 7) end
  if R.under then R.under() end
  if R.bridge then
    -- the cavern roof's stalactites, two craggy cliffs, the chasm between, the posts and the hand rope
    for x = WL + 1, WR - 1 do
      local h = 2 + math.floor(3 * math.abs(math.sin(x * 0.7))) + ((x % 9 == 4) and 4 or 0)
      FB.vline(x, TOP, TOP + h, (x % 2 == 1) and 4 or 3); FB.px(x, TOP + h + 1, (x % 9 == 4) and 6 or 2)
    end
    local function rock(x0, x1, seed, lit_side)
      local rr = rng(seed)
      local pick = { 3, 3, 4, 4, 2, 5 }
      for y = CL, 127 do
        for x = x0, x1 do
          local v = pick[rr.i(1, 6)]
          if (x + y * 2) % 7 == 0 then v = 1 end
          FB.px(x, y, v)
        end
      end
      FB.hline(x0, x1, CL, 8)
      local edge = (lit_side == "R") and x1 or x0
      for y = CL, 127 do if rr.f() < 0.8 then FB.px(edge, y, (y % 3 ~= 0) and 6 or 7) end end
    end
    rock(WL + 1, BR0, R.seed + 3, "R")
    rock(BR1, WR - 1, R.seed + 4, "L")
    for y = CL + 1, 127 do
      for x = BR0 + 1, BR1 - 1 do
        local v = 0
        if y >= 110 and (x * 3 + y * 7) % ((y > 120) and 5 or 9) == 0 then v = (y > 120) and 2 or 1 end
        FB.px(x, y, v)
      end
    end
    for _, x in ipairs({ BR0, BR1 }) do FB.vline(x, CL - 8, CL - 1, 9); FB.px(x, CL - 9, 12) end
    for x = BR0 + 1, BR1 - 1 do FB.px(x, CL - 8 + sag((x - BR0) / 30, 3), 8) end
  end
  for _, fl in ipairs(R.flights) do
    for _, st in ipairs(fl) do
      local x0 = math.max(st[1], WL + 1)
      if st[3] >= TOP and st[3] <= 127 and x0 <= st[2] then
        FB.hline(x0, st[2], st[3], 8)                      -- the lit tread
        for yy = st[3] + 1, math.min(st[3] + 6, 127) do
          for xx = x0, st[2] do FB.px(xx, yy, ((yy - st[3]) % 3 == 0 or xx % 4 == 0) and 1 or 4) end
        end
      end
    end
  end
  for _, l in ipairs(R.ladders) do
    FB.vline(l[1], l[2], l[3], 6); FB.vline(l[1] + 5, l[2], l[3], 6)
    for y = l[2] + 1, l[3], 3 do FB.hline(l[1] + 1, l[1] + 4, y, 8) end
  end
  for _, s in ipairs(R.spikes) do
    for x = s[1], s[2] do
      if x % 3 == 2 then FB.px(x, s[3] - 3, 13) end
      if x % 3 ~= 0 then FB.px(x, s[3] - 2, (x % 3 == 2) and 9 or 6) end
      FB.px(x, s[3] - 1, 6)
    end
  end
  local function doorway(side, d)
    for y = d.y0, d.y1 do
      for i = 0, 3 do
        if not (y == d.y0 and (i == 0 or i == 3)) then FB.px((side == "L") and i or (63 - i), y, 0) end
      end
    end
    if side == "R" then for y = d.y0 + 1, d.y1 do FB.px(63, y, 5) end end   -- the way on glows a little
  end
  if R.door_in then doorway("L", R.door_in) end
  if R.door_out then doorway(R.door_out.side or "R", R.door_out) end
  -- bones lying about
  for _ = 1, r.i(0, 2) do
    local s = R.surf[r.i(1, #R.surf)]
    if s.x1 - s.x0 > 10 and not s.deck then
      local bx = r.i(s.x0, s.x1 - 8)
      FB.draw(SP.bones, bx, s.y - 3)
    end
  end
  if R.bowl then
    local b = SP.firebowl
    FB.outline(b, R.bowl.x, R.bowl.y - b.h); FB.draw(b, R.bowl.x, R.bowl.y - b.h)
  end
  -- a vault's niche: a dark hollow in the wall, stone jambs, a heavy lintel with a keystone, a sill
  for _, g in ipairs(R.gates) do
    local x0, x1, y0, fy = g.x, g.x + 16, g.y - 15, g.y
    for y = y0, fy - 1 do
      for x = x0, x1 do
        FB.px(x, y, ((y - y0) % 4 == 3 or (x + ((((y - y0) // 4) % 2 == 1) and 2 or 0)) % 6 == 5) and 1 or 0)
      end
      FB.px(x0 - 2, y, 8); FB.px(x0 - 1, y, 5); FB.px(x1 + 1, y, 3); FB.px(x1 + 2, y, 4)
    end
    for y = y0 - 4, y0 - 1 do
      for x = x0 - 3, x1 + 3 do
        FB.px(x, y, (y == y0 - 2 or (x - x0 + ((y < y0 - 2) and 3 or 0)) % 6 == 5) and 1 or 6)
      end
    end
    FB.hline(x0 - 3, x1 + 3, y0 - 4, 9)
    for y = y0 - 5, y0 - 1 do FB.px(x0 + 8, y, (y < y0 - 1) and 10 or 7) end
    FB.px(x0 + 7, y0 - 5, 10); FB.px(x0 + 9, y0 - 5, 10)
    FB.hline(x0 - 2, x1 + 2, fy, 8)
  end
  if R.sigil then
    skull_pile(4, 64); skull_pile(43, 64)
    paint_sigil(false)
    R.bg = FB.save()
    paint_sigil(true)
    R.bg_lit = FB.save()                               -- the same room with the sigil glowing
    return
  end
  R.bg = FB.save()
end

-- build room i of the dungeon (the same every visit, but for what's been opened)
local function build(i)
  local e = D.rooms[i]
  local R = { kind = e.kind, seed = e.seed, k = e.k, n = e.n, idx = i, surf = {}, slabs = {}, ladders = {},
    flights = {}, spikes = {}, track = {}, cre = {}, chests = {}, torches = {}, gates = {}, easy = (e.deaths or 0) >= 3 }
  local r = rng(e.seed)
  BUILD[e.kind](R, r)
  -- the safety net: a turkey leg waiting for him
  if R.easy and #R.chests == 0 and R.track[1] then
    for _, t in ipairs(R.track) do
      if t.k == "walk" and math.abs(t.x1 - t.x0) > 20 then
        local cx = math.floor((t.x0 + t.x1) / 2)
        R.chests[#R.chests + 1] = { x = cx, y = t.y, item = "leg", id = 99, bite = loud(r) }
        break
      end
    end
  end
  for _, g in ipairs(R.gates) do g.open = e.opened["g" .. g.id] or false; g.lift = g.open and 1 or 0 end
  for _, c in ipairs(R.chests) do
    c.open = e.opened[c.id] or false
    -- the imp stops at it on his way: where along the track
    c.at = nil
  end
  paint(R)
  return R
end
D.build_room = build

-- ---------- the dungeon ----------
function D.build_dungeon(seed)
  -- norns' Lua doesn't seed its random numbers: the clock goes into the seed, or every launch builds the same
  D.seed = seed or ((math.random(1, 2 ^ 30) + math.floor(util.time() * 1000)) % (2 ^ 30) + 1)
  local r = rng(D.seed)
  D.rooms = {}
  local size = D.SIZES[p("dg_size")] or 20
  local function add(kind, k, n) D.rooms[#D.rooms + 1] = { kind = kind, seed = r.i(1, 2 ^ 30), k = k, n = n, opened = {}, deaths = 0 } end
  add("shrine")
  -- v1.3 notes (SPIKE: "all I see is stairwells"): mostly corridors. at least 2 corridors between stairwells
  -- (and before the first), stairwells mostly 1 or 2 screens: about 3 screens in 10 are stairs
  local since, cor = 0, 0
  while #D.rooms < size - 2 do
    local left = size - 2 - #D.rooms
    if since >= 6 and left > 1 and r.f() < 0.5 then     -- (never right before the bottom fire bowl)
      add("shrine"); since = 0
    elseif cor >= 2 and r.f() < 0.35 then
      local n = math.min(r.pick({ 1, 1, 1, 2, 2, 3 }), left)
      for k = 1, n do add("stairs", k, n) end
      since, cor = since + n, 0
    else
      -- v1.3 round 2: the SHAFT, the HALL, the ROPE BRIDGE and the OSSUARY in among the corridors
      -- (v1.3 round 2, SPIKE: the CISTERN didn't add anything: the ROPE BRIDGE and the OSSUARY instead)
      local kind = r.pick({ "corridor", "corridor", "corridor", "corridor", "corridor", "shaft", "shaft", "hall",
        "hall", "bridge", "bridge", "ossuary" })
      add(kind); since, cor = since + 1, cor + 1
    end
  end
  add("shrine")                     -- the last fire bowl, then the bottom: the LICH's throne room (round 3)
  add("throne")
  D.rooms[#D.rooms].bottom = true
  D.dungeons = D.dungeons + 1
end

-- ---------- the imp ----------
local function seg_len(t)
  if t.k == "walk" then return math.abs(t.x1 - t.x0)
  elseif t.k == "jump" then return math.abs(t.x1 - t.x0) * 1.2
  elseif t.k == "climb" then return math.abs(t.y1 - t.y0) * 1.5
  elseif t.k == "leap" then return math.abs(t.x1 - t.x0) * 1.1 + math.abs(t.y1 - t.y0) * 0.4
  elseif t.k == "march" then return math.abs(t.y1 - t.y0)
  elseif t.k == "gate" or t.k == "event" then return 0
  else return math.abs(t.y1 - t.y0) * 0.35 end
end

-- where the imp is on a segment, d px along it
local function seg_pos(t, d)
  local L = math.max(seg_len(t), 0.001)
  local f = util.clamp(d / L, 0, 1)
  if t.k == "walk" then
    local x = t.x0 + (t.x1 - t.x0) * f
    if t.sag then
      local cx = x + 3
      if cx > BR0 and cx < BR1 then return x, t.y + sag((cx - BR0) / (BR1 - BR0), 4) end
    end
    return x, t.y
  elseif t.k == "jump" then return t.x0 + (t.x1 - t.x0) * f, t.y - t.h * 4 * f * (1 - f)
  elseif t.k == "climb" or t.k == "march" then return t.x, t.y0 + (t.y1 - t.y0) * f
  elseif t.k == "leap" then return t.x0 + (t.x1 - t.x0) * f, t.y0 + (t.y1 - t.y0) * f - t.h * 4 * f * (1 - f)
  elseif t.k == "gate" or t.k == "event" then return t.x, t.y
  else return t.x, t.y0 + (t.y1 - t.y0) * f * f end
end
D.seg_pos = seg_pos

local function enter_room(i, how)
  D.ri = util.clamp(i, 1, #D.rooms)
  D.room = build(D.ri)
  local I = D.imp
  I.seg, I.d = 1, 0
  I.state = "go"
  I.target, I.chest = nil, nil
  I.ft = 0
  D.pops = {}
  if how == "rise" then
    -- back to life: at the fire bowl if this room has one, else at the door
    I.state, I.t = "rise", 0
    if D.room.bowl then
      for si, t in ipairs(D.room.track) do
        -- (2026-12-13, SPIKE: he was lost in the fire bowl as he rose) he rises just right of it, in the clear
        local at = D.room.bowl.x + 14
        if t.k == "walk" and t.y == D.room.bowl.y and math.min(t.x0, t.x1) <= at and math.max(t.x0, t.x1) >= at then
          I.seg, I.d = si, math.abs(at - t.x0)
        end
      end
    end
    S.bite(imp_bite(), fx({ rev = true, semi = -12, semi_end = 0, glide = 1.2, amp = 0.8, pan = 0 }))
  end
  local t = D.room.track[I.seg]
  I.x, I.y = seg_pos(t, I.d)
  I.dir = 1
end

D.enter_room = function(i, how) enter_room(i, how) end

local function speed() return 6 + 34 * p("dg_speed") ^ 1.2 end      -- px a second

local function hurt(by, n)
  local I = D.imp
  I.energy = I.energy - (n or 1)
  I.hurt_t = 0.4
  local b = by or imp_bite()
  S.bite(b, fx({ bits = 4, chop = 3, semi = -2, amp = 0.7, pan = pan_of(I.x + 3) }))
  flash(b, 6)
  if I.energy <= 0 then
    -- killed: he burns down (the PACHINKO lava sound, crushed lower and lower), then rises again
    I.state, I.t = "dead", 0
    I.killer = b
    D.deaths = D.deaths + 1
    local e = D.rooms[D.ri]
    e.deaths = (e.deaths or 0) + 1
    S.loop(b, { bits = 4, sink = 1, hold = 0.2, fade = 2.5, amp = 0.9, pan = pan_of(I.x + 3) })
    D.say("SLAIN")
  end
end

local function puff(x, y, n, lv, up)
  for _ = 1, n do
    D.puffs[#D.puffs + 1] = { x = x + (math.random() - 0.5) * 6, y = y, vx = (math.random() - 0.5) * 0.8,
      vy = -(math.random() * (up or 0.6) + 0.1), life = 8 + math.random(8), lv = lv or 5 }
  end
  while #D.puffs > 60 do table.remove(D.puffs, 1) end
end

local function kill(c)
  c.state, c.t = "dying", 0
  voice(c, true)
  if KIND[c.kind].big then
    puff(c.x + c.w / 2, c.y - c.h / 2, 20, 7, 1.2)
    -- (v1.3, SPIKE) a big one always leaves something: a heart most times, else a turkey leg
    local I, pan = D.imp, pan_of(c.x + c.w / 2)
    local item = (math.random() < 0.7 and D.max_energy() < D.ENERGY_MAX) and "heart" or "leg"
    D.pops[#D.pops + 1] = { item = item, x = math.floor(c.x + c.w / 2 - 3), y = c.y - c.h + 2, t = 0 }
    if item == "heart" then D.heart(c.bite, pan)
    else
      S.fac(c.bite, fx({ tone = -0.6, splinter = 3, pan = pan, amp = 0.9 }))
      I.energy = math.min(D.max_energy(), I.energy + 2)
    end
  else puff(c.x + c.w / 2, c.y - 3, 8, 6, 0.8) end
  D.kills = D.kills + 1
end

-- a heart (v1.3, SPIKE): one more energy to hold, up to 8, and filled right up. a warm swell rising
function D.heart(b, pan)
  local I = D.imp
  I.max = math.min(D.ENERGY_MAX, D.max_energy() + 1)
  I.energy = I.max
  S.bite(b, fx({ semi = -5, semi_end = 12, glide = 0.6, amp = 0.9, pan = pan }))
  S.stutter(b, fx({ semi = 12, chop = 2, amp = 0.5, pan = pan }), 3)
  flash(b, 10)
end

-- open a chest: the item pops up and does its thing
local function open(ch)
  ch.open = true
  D.rooms[D.ri].opened[ch.id] = true
  local b, pan = ch.bite, pan_of(ch.x + 4)
  local I = D.imp
  flash(b, 10)
  if ch.item == "mimic" then
    -- it was never a chest: it bites
    local c = spawn(D.room, "mimic", ch.x, ch.y, b, { x0 = ch.x, x1 = ch.x, floor = ch.y, hp = 2 + ((math.random() < p("dg_danger")) and 1 or 0) })
    ch.gone = true
    VOICE.mimic(b, pan, 1, false)
    I.state, I.target, I.ft = "fight", c, 0.5
    if math.random() < 0.5 + p("dg_danger") * 0.5 then hurt(b) end
    return
  end
  D.pops[#D.pops + 1] = { item = ch.item, x = ch.x + 2, y = ch.y - 10, t = 0 }
  if ch.item == "leg" then
    S.fac(b, fx({ tone = -0.6, splinter = 3, pan = pan, amp = 0.9 }))
    I.energy = math.min(D.max_energy(), I.energy + 2)
  elseif ch.item == "key" then
    S.bite(b, fx({ semi = 12, pan = pan, amp = 0.9 }))
    I.keys = (I.keys or 0) + 1
  elseif ch.item == "heart" then
    D.heart(b, pan)
  elseif ch.item == "potion" then
    S.bite(b, fx({ semi = -5, semi_end = 7, glide = 0.6, pan = pan, amp = 0.9 }))
    I.potion = 6
  else
    S.stutter(b, fx({ semi = 12, chop = 3, pan = pan, amp = 0.8 }), 5)
  end
end

-- who's in his way? (only while he walks)
local function meet(I, t)
  if t.k == "march" then                               -- the HALL, from above: whoever's in front of him
    local cx, dir = I.x + 3, (t.y1 >= t.y0) and 1 or -1
    for _, c in ipairs(D.room.cre) do
      if c.state == "alive" and not c.falling and (c.rise or 1) >= 1 then
        local K = KIND[c.kind]
        local mid = c.x + c.w / 2
        local fy = (K.air or K.hang) and c.floor or c.y
        local ahead = (fy - I.y) * dir
        if math.abs(mid - cx) < c.w / 2 + 3 and ahead >= 0 and ahead <= 8 then return c end
      end
    end
    return nil
  end
  if t.k ~= "walk" then return nil end
  local cx, dir = I.x + 3, (t.x1 >= t.x0) and 1 or -1
  for _, c in ipairs(D.room.cre) do
    if c.state == "alive" and not c.falling then
      local K = KIND[c.kind]
      local mid = c.x + c.w / 2
      if K.air then
        if math.abs(c.floor - I.y) < 3 and math.abs(mid - cx) < 4 then return c end
      elseif K.hang then
        if math.abs(c.floor - I.y) < 3 and math.abs(mid - cx) < 4 and c.y + c.h >= I.y - 12 then return c end
      elseif math.abs(c.y - I.y) <= 5 then
        local near = (dir > 0) and (c.x - (I.x + 6)) or (I.x - (c.x + c.w))
        if near <= 1 and near >= -c.w then return c end
      end
    end
  end
  return nil
end

-- where he stands to open a chest: just beside it, on the side he comes from
local function chest_stop(ch, t) return (t.x1 >= t.x0) and (ch.x - 7) or (ch.x + 10) end

local function chest_ahead(I, t)
  if t.k ~= "walk" then return nil end
  for _, ch in ipairs(D.room.chests) do
    if not ch.open and ch.y == t.y then
      local stop = chest_stop(ch, t)
      local lo, hi = math.min(t.x0, t.x1), math.max(t.x0, t.x1)
      if stop >= lo and stop <= hi and math.abs(I.x - stop) < 1.2 then return ch end
    end
  end
end

local function next_room()
  local e = D.rooms[D.ri]
  if e.bottom then
    -- the bottom of the dungeon: a new one is built (round 2: the LICH waits here)
    -- the Lich is beaten: a new dungeon, from its first fire bowl (the throne room sits between the last fire
    -- bowl and the next one, so never two fire bowl rooms in a row)
    D.build_dungeon()
    D.shrine = 1
    D.imp.max = D.ENERGY                 -- the hearts were for this dungeon's Lich: back to 5
    D.imp.energy = math.min(D.imp.energy, D.ENERGY)
    enter_room(1)
    return
  end
  enter_room(D.ri + 1)
end

local function rise_room()
  local mode = p("dg_respawn")
  if mode == 2 then return D.ri end
  if mode == 3 then return 1 end
  return D.shrine
end

-- a vault's detour: only with a key in his pocket (or the gate already open), and not once its chest is open
local function skip_vaults(I)
  local tr = D.room.track
  while tr[I.seg] and tr[I.seg].vault do
    local g = D.room.gates[tr[I.seg].vault]
    if (g.open or (I.keys or 0) > 0) and not (g.chest and g.chest.open) then return end
    I.seg, I.d = I.seg + 1, 0
  end
end

local room_tick
-- the throne room: whoever's close enough to fight (zombies coming for him, anything dropped in)
local function near_foe(I)
  for _, c in ipairs(D.room.cre) do
    if c.state == "alive" and not c.falling and (c.rise or 1) >= 1 then
      local K = KIND[c.kind]
      local fy = (K.air or K.hang) and c.floor or c.y
      if math.abs(c.x + c.w / 2 - (I.x + 3)) < c.w / 2 + 5 and math.abs(fy - I.y) < 6 then return c end
    end
  end
end
local throne_event, lich_flinch, smash_jar
local function imp_tick(dt)
  local I = D.imp
  if I.hurt_t and I.hurt_t > 0 then I.hurt_t = I.hurt_t - dt end
  if I.swing and I.swing > 0 then I.swing = I.swing - dt end
  if I.potion and I.potion > 0 then I.potion = I.potion - dt end
  if I.state == "dead" then
    I.t = I.t + dt
    if I.t >= 2.6 then
      I.energy = D.max_energy()
      enter_room(rise_room(), "rise")
      D.say("RISE AGAIN")
    end
    return
  end
  if I.state == "rise" then
    I.t = I.t + dt
    if I.t >= 1.2 then I.state = "go" end
    return
  end
  if I.state == "fight" then
    local c = I.target
    if not c or c.state ~= "alive" then I.state, I.target = "go", nil return end
    I.ft = I.ft - dt
    if I.ft <= 0 then
      I.ft = 0.25 + 0.9 * (1 - p("dg_speed"))
      I.swing = 0.18
      c.hp = c.hp - ((I.potion and I.potion > 0) and 2 or 1)
      if c.hp <= 0 then
        kill(c)
        I.state, I.target = "go", nil
      else
        voice(c, false)
        c.recoil = 0.2
        if KIND[c.kind].big then                     -- the big ones hit back harder, sometimes for 2
          if math.random() < 0.3 + p("dg_danger") * 0.6 then hurt(c.bite, (math.random() < p("dg_danger") * 0.5) and 2 or 1) end
        elseif math.random() < p("dg_danger") * 0.7 then hurt(c.bite) end
      end
    end
    return
  end
  if I.state == "open" then
    I.t = I.t + dt
    if I.t >= 0.5 and not I.chest.open then open(I.chest) end
    if I.state == "open" and I.t >= 1.0 then I.state, I.chest = "go", nil end
    return
  end
  if I.state == "strike" then                          -- the throne room: blows at the Lich
    I.t = I.t + dt
    if I.t >= 0.45 then
      I.t, I.n = 0, (I.n or 0) + 1
      I.swing = 0.18
      lich_flinch()
      -- (2026-12-13) now and then the Lich lashes back at point-blank range: a spell, at once
      local R = D.room
      if R.throne and not R.easy and math.random() < 0.2 + 0.3 * p("dg_danger") then R.cast_t = math.min(R.cast_t, 0.05) end
      if I.n >= (I.need or 3) then I.state, I.n = "go", 0; I.seg, I.d = I.seg + 1, 0 end
    end
    return
  end
  if I.state == "smash" then                           -- the soul jar: smashed, then the Lich burns away
    I.t = I.t + dt
    if I.t >= 0.35 and not D.room.jar.hit then I.swing = 0.18; smash_jar() end
    if I.t >= 5.5 then I.state = "go"; I.seg, I.d = I.seg + 1, 0 end
    return
  end
  if I.state == "unlock" then                          -- turning the key: the portcullis grinds up
    I.t = I.t + dt
    I.gate.lift = math.min(1, I.t / 0.9)
    if I.t >= 0.9 then
      I.gate.open = true
      D.rooms[D.ri].opened["g" .. I.gate.id] = true
      I.state, I.gate = "go", nil
      I.seg, I.d = I.seg + 1, 0
    end
    return
  end
  -- going: along the track
  local tr = D.room.track
  skip_vaults(I)
  local t = tr[I.seg]
  if not t then next_room() return end
  if t.k == "gate" then
    local g = D.room.gates[t.gate]
    if not g.open then
      -- the key turns (and is used up), the gate grinds open
      I.keys = math.max(0, (I.keys or 0) - 1)
      I.state, I.t, I.gate = "unlock", 0, g
      local b = imp_bite()
      S.bite(b, fx({ semi = 12, chop = 3, amp = 0.7, pan = pan_of(g.x + 6) }))                -- the key turns
      S.bite(b, fx({ semi = -3, semi_end = -10, glide = 0.7, bits = 8, amp = 0.6, pan = pan_of(g.x + 6) }))  -- the creak
      flash(b, 8)
      return
    end
    I.seg, I.d = I.seg + 1, 0
    skip_vaults(I)
    t = tr[I.seg]
    if not t then next_room() return end
  end
  while t.k == "event" do                              -- (events back to back: each one gets its turn)
    if throne_event(I, t, dt) then return end
    I.seg, I.d = I.seg + 1, 0
    t = tr[I.seg]
    if not t then next_room() return end
  end
  local v = speed() * ((I.potion and I.potion > 0) and 1.6 or 1)
  local c = meet(I, t)
  if c then I.state, I.target, I.ft = "fight", c, 0.15; I.dir = (c.x + c.w / 2 >= I.x + 3) and 1 or -1 return end
  local ch = chest_ahead(I, t)
  if ch then I.state, I.chest, I.t = "open", ch, 0; return end
  local L = seg_len(t)
  local was = I.d
  I.d = I.d + v * dt
  -- don't walk past a chest in one big step
  if t.k == "walk" then
    for _, chs in ipairs(D.room.chests) do
      if not chs.open and chs.y == t.y then
        local stop = chest_stop(chs, t)
        local dir = (t.x1 >= t.x0) and 1 or -1
        local s_at = (stop - t.x0) * dir
        if s_at > was and s_at <= I.d then I.d = s_at end
      end
    end
  end
  if I.d >= L then
    -- landing a jump over spikes: they rattle (and may catch him)
    if t.k == "jump" and t.spikes then
      local b = imp_bite()
      S.bite(b, fx({ chop = 4, dur = 0.04, semi = 7, amp = 0.6, pan = pan_of(I.x + 3) }))
      flash(b, 4)
      if math.random() < p("dg_danger") * 0.35 then hurt(b) end
    end
    I.d = I.d - L
    I.seg = I.seg + 1
    skip_vaults(I)
    if not tr[I.seg] then next_room() return end
    t = tr[I.seg]
    if t.k == "gate" then I.d = 0 end
  end
  I.x, I.y = seg_pos(t, I.d)
  if t.k == "walk" or t.k == "jump" or t.k == "leap" then I.dir = (t.x1 >= t.x0) and 1 or -1 end
  I.climbing = (t.k == "climb")
  -- passing the fire bowl lights it: the place he'll rise again
  local R = D.room
  if R.bowl and D.shrine ~= D.ri and I.y == R.bowl.y and math.abs(I.x + 3 - (R.bowl.x + 5)) < 2 then
    D.shrine = D.ri
    S.bite(imp_bite(), fx({ semi = -7, semi_end = 0, glide = 0.5, amp = 0.5, pan = pan_of(R.bowl.x + 5) }))
    -- (v1.3, SPIKE: not a full heal) lighting a fire bowl the first time warms him: +2 energy
    local e = D.rooms[D.ri]
    if not e.lit then e.lit = true; I.energy = math.min(D.max_energy(), I.energy + 2) end
    R.flare = 1
  end
end

-- ---------- the creatures ----------
local function creature_tick(c, dt)
  c.t = c.t + dt
  if c.recoil and c.recoil > 0 then c.recoil = c.recoil - dt end
  if c.state == "dying" then
    if c.t > (KIND[c.kind].big and 1.2 or 0.6) then c.state = "gone" end
    return
  end
  if c.falling then                                     -- dropped in from the grid: falls to whatever's below
    c.vy = (c.vy or 0) + 300 * dt
    c.y = c.y + c.vy * dt
    if c.y >= c.land then c.y, c.falling = c.land, nil; puff(c.x + c.w / 2, c.y, 3, 4, 0.3) end
    return
  end
  local K = KIND[c.kind]
  local I = D.imp
  if c.rise and c.rise < 1 then                         -- clawing up out of a crack
    c.rise = math.min(1, c.rise + dt / 0.9)
    if c.rise >= 1 then voice(c, false) end
    return
  end
  if I.target == c then return end                      -- held in the fight
  if c.chase then                                       -- the throne room: straight for him, across the floor
    if I.state == "dead" or I.state == "rise" or not I.y then return end
    local dx, dy = (I.x + 3) - (c.x + c.w / 2), I.y - c.y
    c.dir = (dx >= 0) and 1 or -1
    if math.abs(dx) < c.w / 2 + 3 and math.abs(dy) < 2 then return end
    local d = math.sqrt(dx * dx + dy * dy)
    local sp = (K.speed + 3) * dt
    c.x, c.y = c.x + dx / d * sp, c.y + dy / d * sp
    c.floor, c.home_y = c.y, c.y
    return
  end
  if K.air then
    c.y = c.fly + math.sin(c.t * 3 + c.id) * 3
    c.x = c.x + math.sin(c.t * 0.9 + c.id * 2) * K.speed * dt
    return
  end
  if K.hang then
    c.y = c.hang + math.sin(c.t * 0.8 + (c.ph or 0)) * (c.swing or 8)
    return
  end
  if c.kind == "grinder" then c.dir = ((I.x or 0) + 3 > c.x + c.w / 2) and 1 or -1 return end
  -- the Echo creature waits on its spot until he's on its row, then comes for him (so he can't miss it)
  if c.kind == "echo" and math.abs(c.y - (I.y or -99)) >= 5 then return end
  if c.still then return end                            -- on a stair: no room to pace
  if K.speed > 0 and c.x0 and c.x1 then
    local sp = K.speed
    if (c.kind == "zombie" or c.kind == "echo") and math.abs(c.y - I.y) < 5 then  -- shambling toward him
      c.dir = (I.x > c.x) and 1 or -1
    end
    c.x = c.x + c.dir * sp * dt
    if c.x < c.x0 then c.x, c.dir = c.x0, 1 end
    if c.x + c.w > c.x1 then c.x, c.dir = c.x1 - c.w, -1 end
  end
end

-- ---------- the rooms that play: the bridge's planks, the ossuary's skulls ----------
local throne_tick
room_tick = function(R, dt)
  local I = D.imp
  local cx = (I.x or 0) + 3
  if R.throne then throne_tick(R, dt) end
  if R.planks then
    for _, pl in ipairs(R.planks) do
      if pl.state == "on" and I.state ~= "dead" and I.y and I.y <= CL + 6 and cx > pl.x + 7 then
        pl.state, pl.wait = "snap", 0.1 + math.random() * 0.4
      elseif pl.state == "snap" then
        pl.wait = pl.wait - dt
        if pl.wait <= 0 then
          -- it goes: a bite that sinks as it falls
          pl.state, pl.fy, pl.vy, pl.ang = "fall", pl.y, 0, 0
          S.bite(pl.bite, fx({ semi = 0, semi_end = -19, glide = 0.9, amp = 0.8, pan = pan_of(pl.x + 1) }))
          flash(pl.bite, 6)
        end
      elseif pl.state == "fall" then
        pl.vy = pl.vy + 160 * dt
        pl.fy = pl.fy + pl.vy * dt
        pl.ang = pl.ang + 7 * dt
        if pl.fy > 132 then pl.state = "gone" end
      end
    end
  end
  if R.skulls then
    for _, sk in ipairs(R.skulls) do
      if sk.lit > 0 then sk.lit = sk.lit - dt end
      if sk.wait then
        sk.wait = sk.wait - dt
        if sk.wait <= 0 then
          sk.wait = nil
          sk.lit = 1.6
          -- chattering: a short chopped bite, pitched by its row (the column spells out a chord)
          local semi = ({ 0, 3, 7, 12, 15 })[sk.row] or 0
          S.stutter(sk.bite, fx({ semi = semi, chop = 2, amp = 0.55, pan = pan_of(sk.x + 3) }), 1)
          flash(sk.bite, 5)
        end
      end
    end
    -- passing a column on his floor: its skulls go, top to bottom
    if I.state == "go" and I.y then
      for _, sk in ipairs(R.skulls) do
        if sk.floor == math.floor(I.y + 0.5) and math.abs(cx - (sk.x + 3)) < 1.5 and sk.lit <= 0 and not sk.wait then
          sk.wait = (sk.row - 1) * 0.08
        end
      end
    end
  end
end

-- ---------- the LICH ----------
local SPELLS = { "fire", "ice", "dark" }
local function lich_pan() return pan_of(D.room.lich.x + 8) end
-- the spells' sounds: cast, and landing on him (SPIKE OK'd: fire = rising distortion, ice = frozen stuttered
-- grains, dark wave = reversed + pitched down)
local function spell_cast(sp_)
  local b, pan = sp_.b, lich_pan()
  if sp_.kind == "fire" then S.bite(b, fx({ semi = -12, semi_end = 5, glide = 0.5, bits = 7, amp = 0.7, pan = pan }))
  elseif sp_.kind == "ice" then S.stutter(b, fx({ semi = 14, chop = 3, amp = 0.6, pan = pan }), 5)
  else S.bite(b, fx({ rev = true, semi = -10, semi_end = -19, glide = 0.7, amp = 0.7, pan = pan })) end
  flash(b, 6)
end
local function spell_land(sp_, hit)
  local b, I = sp_.b, D.imp
  local pan = pan_of(sp_.x)
  if not hit then
    S.bite(b, fx({ chop = 4, dur = 0.04, semi = 7, amp = 0.35, pan = pan }))
    puff(sp_.x, sp_.y, 4, 4, 0.4)
    return
  end
  if sp_.kind == "fire" then S.fac(b, fx({ rasp = 0.9, bits = 5, semi = -3, amp = 0.8, pan = pan }))
  elseif sp_.kind == "ice" then S.grind(b, { time = 0.6, smear = 0.25, amp = 0.7, pan = pan })
  else S.bite(b, fx({ rev = true, semi = -19, bits = 6, amp = 0.8, pan = pan })) end
  puff(sp_.x, sp_.y, 8, sp_.kind == "dark" and 3 or 11, 0.7)
  hurt(b)
end

local function raise_zombies(R, wave)
  local r = rng(math.random(1, 1e6))
  -- (2026-12-13) a fresh roll each wave, each visit: which cracks, how many
  local danger = p("dg_danger")
  local n
  if R.easy then n = 1
  elseif wave == 1 then n = 2 + ((math.random() < 0.3 + 0.5 * danger) and 1 or 0) + ((math.random() < danger * 0.5) and 1 or 0)
  elseif wave == 2 then n = 1 + ((math.random() < 0.5 + 0.4 * danger) and 1 or 0) + ((math.random() < danger * 0.4) and 1 or 0)
  else n = 1 + ((math.random() < danger) and 1 or 0) end
  local cracks = {}
  for k, c in ipairs(R.pools[wave]) do cracks[k] = c end
  for i = #cracks, 2, -1 do local j = math.random(i); cracks[i], cracks[j] = cracks[j], cracks[i] end
  for i = #cracks, n + 1, -1 do cracks[i] = nil end
  R.waves[wave] = cracks
  S.loop(R.lbite, { semi = -14, hold = 0.5, fade = 1.5, sink = 0.6, chew = 0.5, amp = 0.7, pan = lich_pan() })
  flash(R.lbite, 10)
  R.lich.flash = 0.3
  for k, cr in ipairs(cracks) do
    local c = spawn(R, "zombie", cr[1], cr[2], loud(r), { hp = KIND.zombie.hp + ((r.f() < danger * 0.6) and 1 or 0),
      floor = cr[2], chase = true, rise = -0.3 * (k - 1) })
    c.dir = (cr[1] < 29) and 1 or -1
  end
end

throne_event = function(I, t, dt)
  local R = D.room
  if t.ev == "raise" or t.ev == "raise2" or t.ev == "raise3" then
    local w = (t.ev == "raise3") and 3 or ((t.ev == "raise2") and 2 or 1)
    if R.lich.state ~= "alive" then return false end
    if w == 3 then                                      -- the jar's guard: only sometimes
      if R.guard == nil then R.guard = (not R.easy) and math.random() < 0.3 + 0.4 * p("dg_danger") end
      if not R.guard then return false end
    end
    if not R.waves[w] then R.hold = 0; raise_zombies(R, w) end
    R.hold = R.hold + dt
    local c = near_foe(I)
    if c then I.state, I.target, I.ft = "fight", c, 0.15; I.dir = (c.x + c.w / 2 >= I.x + 3) and 1 or -1 return true end
    if R.hold > 25 then return false end                -- (never stuck)
    for _, c2 in ipairs(R.cre) do if c2.chase and c2.state == "alive" then return true end end
    return false
  elseif t.ev == "strike" then
    if R.lich.state ~= "alive" then return false end
    I.state, I.t, I.n = "strike", 0, 0
    -- (2026-12-13) 3 to 5 blows to drive it back (fewer when eased)
    I.need = R.easy and 3 or math.random(3, 4 + ((math.random() < p("dg_danger")) and 1 or 0))
    return true
  elseif t.ev == "smash" then
    if R.jar.state ~= "on" then return false end
    I.state, I.t = "smash", 0
    I.dir = 1
    return true
  end
  return false
end

lich_flinch = function()
  local L, b = D.room.lich, D.room.lbite
  L.back = math.min(6, L.back + 2)
  L.flinch, L.flash = 0.25, 0.15
  S.bite(b, fx({ bits = 4, semi = -7, chop = 1, amp = 0.8, pan = lich_pan() }))
  flash(b, 6)
  puff(L.x + 8, L.y + 30, 4, 9, 0.5)
end

smash_jar = function()
  local R = D.room
  local J, L, b = R.jar, R.lich, R.lbite
  -- (2026-12-13, SPIKE) knocked up off the pedestal, it tumbles forward onto the floor in front of it: in view
  J.hit, J.state, J.fx, J.fy, J.vx, J.vy = true, "fall", J.x, J.y, 3, -40
  S.bite(b, fx({ chop = 2, semi = 12, amp = 0.8, pan = pan_of(J.x + 3) }))
end

local function shatter(R)
  local J, L, b = R.jar, R.lich, R.lbite
  J.state = "gone"
  local x, y = J.fx + 3, J.fy + 8
  -- the glass bursts: a flash, then shards skid out a little way and lie there glinting before they fade.
  -- they stay between the walls (SPIKE: in view)
  R.burst = 4
  R.shards = {}
  for k = 1, 16 do
    local a = k * 0.39 + math.random() * 0.3
    local d = 3 + math.random() * 9
    R.shards[k] = { x = x, y = y, tx = util.clamp(x + math.cos(a) * d, WL + 2, WR - 2),
      ty = y + math.sin(a) * d * 0.6, t = 0, two = (k % 3 == 0) }
  end
  S.stutter(b, fx({ semi = 19, chop = 4, amp = 0.8, pan = pan_of(x) }), 8)
  -- the soul escapes, whistling up and away
  R.soul = { x = x - 1, y = y - 12, t = 0 }
  S.bite(b, fx({ semi = -5, semi_end = 24, glide = 1.6, amp = 0.7, pan = pan_of(x) }))
  -- and the Lich burns away: the longest burn-down in the dungeon, ringing on
  L.state, L.t = "dying", 0
  S.loop(b, { bits = 3, sink = 1, hold = 0.8, fade = 4.5, amp = 1, pan = 0 })
  S.echo(b, { delay = 0.33, fb = 0.8, semi = -12, amp = 0.6, pan = 0 })
  flash(b, 20)
  D.kills = D.kills + 1
  D.lich_kills = (D.lich_kills or 0) + 1
end

throne_tick = function(R, dt)
  local L, I = R.lich, D.imp
  L.t = L.t + dt
  if L.flinch > 0 then L.flinch = L.flinch - dt end
  if L.flash > 0 then L.flash = L.flash - dt end
  if L.back > 0 and L.flinch <= 0 then L.back = math.max(0, L.back - 2 * dt) end
  -- casting: while he's in the room and on his feet
  local inside = I.y and I.y < 122 and I.state ~= "dead" and I.state ~= "rise"
  if L.state == "alive" and inside and R.jar.state == "on" then
    R.cast_t = R.cast_t - dt
    if R.cast_t <= 0 then
      local danger = p("dg_danger")
      -- (2026-12-13) the gaps between spells wander more, and sometimes it's a volley of two
      R.cast_t = (1.6 + 2.0 * (1 - danger) + math.random() * 2.2) * (R.easy and 1.6 or 1)
      local volley = (not R.easy and math.random() < 0.15 + 0.3 * danger) and 2 or 1
      for v = 1, volley do
        local sp_ = { kind = SPELLS[math.random(#SPELLS)], x = L.x - 4 + (v - 1) * 6, y = L.y + 4 - L.back - (v - 1) * 4,
          b = loud(), tx = I.x + 3 + (v - 1) * math.random(-3, 3), ty = I.y - 4 }
        R.spells[#R.spells + 1] = sp_
        spell_cast(sp_)
      end
    end
  end
  for i = #R.spells, 1, -1 do
    local sp_ = R.spells[i]
    local dx, dy = sp_.tx - sp_.x, sp_.ty - sp_.y
    local d = math.sqrt(dx * dx + dy * dy)
    local step = 45 * dt
    -- (2026-12-13) once the jar is hit, spells in the air fizzle: he can't be slain after winning
    if d <= step or L.state ~= "alive" or R.jar.state ~= "on" then
      table.remove(R.spells, i)
      if L.state == "alive" and R.jar.state == "on" then
        local still = I.state ~= "dead" and I.state ~= "rise" and math.abs(I.x + 3 - sp_.tx) < 6 and math.abs(I.y - 4 - sp_.ty) < 8
        local odds = (0.3 + 0.5 * p("dg_danger")) * (R.easy and 0.5 or 1)
        spell_land(sp_, still and math.random() < odds)
      end
    else
      sp_.x, sp_.y = sp_.x + dx / d * step, sp_.y + dy / d * step
    end
  end
  -- the jar flying off the pedestal, then the soul
  local J = R.jar
  if J.state == "fall" then
    J.vy = J.vy + 160 * dt
    J.fx, J.fy = J.fx + J.vx * dt, J.fy + J.vy * dt
    if J.fy >= 85 then shatter(R) end
  end
  if R.shards then
    for _, q in ipairs(R.shards) do
      q.t = q.t + dt
      local f = math.min(1, q.t / 0.25)                    -- out to where it lands, fast, then still
      q.x, q.y = q.x + (q.tx - q.x) * f, q.y + (q.ty - q.y) * f
    end
    if R.shards[1].t > 4 then R.shards = nil end
  end
  if R.soul then
    local so = R.soul
    so.t = so.t + dt
    so.y = so.y - 22 * dt
    so.x = so.x + math.sin(so.t * 7) * 0.6
    if so.t > 2.4 then R.soul = nil end
  end
end

-- ---------- adding / taking creatures (grid, K3, the bite keys) ----------
-- the surface right below (x, y), for something dropped in
local function landing(x, y)
  local best
  for _, s in ipairs(D.room.surf) do
    if x >= s.x0 - 2 and x <= s.x1 + 2 and s.y >= y and (not best or s.y < best.y) then best = s end
  end
  return best
end

function D.drop(kind, x, y, bite)
  if not (D.room and S.ready) then return false end
  local alive = 0
  for _, c in ipairs(D.room.cre) do if c.state == "alive" then alive = alive + 1 end end
  if alive >= 16 then return false end
  local K = KIND[kind]
  bite = bite or loud()
  local s = landing(x, y)
  if not s then return false end
  local cx = util.clamp(math.floor(x - K.w / 2), s.x0, math.max(s.x0, s.x1 - K.w))
  local c
  if K.air then
    c = spawn(D.room, kind, cx, y, bite, { fly = math.min(y, s.y - 10), floor = s.y })
  elseif K.hang then
    c = spawn(D.room, kind, cx, y, bite, { ceil = TOP, hang = math.min(y, s.y - 16), floor = s.y, ph = 0 })
  else
    c = spawn(D.room, kind, cx, math.min(y, s.y), bite, { x0 = s.x0, x1 = s.x1, floor = s.y, falling = true, land = s.y })
    c.dir = (math.random() < 0.5) and -1 or 1
  end
  c.dropped = true
  flash(bite, 6)
  return true
end

-- the bite keys / K3: drop a random small creature carrying that bite somewhere in the room
function D.add(b)
  if not D.room then return false end
  local s = D.room.surf[math.random(#D.room.surf)]
  local kind = D.KINDS[math.random(#D.KINDS)]
  return D.drop(kind, math.random(s.x0, math.max(s.x0, s.x1)), s.y - 20, b)
end

function D.add_random() return D.add(loud()) end

function D.has_bite(b)
  if not D.room then return false end
  for _, c in ipairs(D.room.cre) do if c.bite == b and c.state == "alive" then return true end end
  return false
end

function D.remove_bite(b)
  local any = false
  for _, c in ipairs(D.room.cre) do
    if c.bite == b and c.state == "alive" then c.state = "gone"; any = true end
  end
  return any
end

function D.remove_one()
  local pick
  for _, c in ipairs(D.room.cre) do
    if c.state == "alive" and (not pick or (c.dropped and not pick.dropped) or
      (c.dropped == pick.dropped and c.id > pick.id)) then pick = c end
  end
  if not pick then return false end
  pick.state = "gone"
  return true
end

-- SHIFT + a room key: clear the creatures around there
function D.clear_at(x, y)
  local any = false
  for _, c in ipairs(D.room.cre) do
    if c.state == "alive" and math.abs(c.x + c.w / 2 - x) <= 6 and math.abs(c.y - c.h / 2 - y) <= 8 then
      c.state = "gone"; any = true
    end
  end
  return any
end

function D.count()
  local n = 0
  if D.room then for _, c in ipairs(D.room.cre) do if c.state == "alive" then n = n + 1 end end end
  return n
end

function D.trim() end

-- ---------- per frame ----------
function D.tick(dt)
  D.frame = D.frame + 1
  if D.msg_t > 0 then D.msg_t = D.msg_t - 1 end
  for b, v in pairs(D.bite_flash) do if v > 0 then D.bite_flash[b] = v - 1 end end
  for i = #D.drops, 1, -1 do
    D.drops[i].t = D.drops[i].t - 1
    if D.drops[i].t <= 0 then table.remove(D.drops, i) end
  end
  for i = #D.puffs, 1, -1 do
    local q = D.puffs[i]
    q.x, q.y, q.vy, q.life = q.x + q.vx, q.y + q.vy, q.vy + 0.03, q.life - 1
    if q.life <= 0 then table.remove(D.puffs, i) end
  end
  for i = #D.pops, 1, -1 do
    local q = D.pops[i]
    q.t = q.t + dt
    if q.t > 1.4 then table.remove(D.pops, i) end
  end
  if not (D.running and D.room) then return end
  if D.room.flare and D.room.flare > 0 then D.room.flare = D.room.flare - dt end
  D.clock = (D.clock or 0) + dt
  room_tick(D.room, dt)
  for _, c in ipairs(D.room.cre) do creature_tick(c, dt) end
  for i = #D.room.cre, 1, -1 do if D.room.cre[i].state == "gone" then table.remove(D.room.cre, i) end end
  imp_tick(dt)
end

-- ---------- start / reset ----------
function D.reset()
  D.puffs, D.pops, D.drops = {}, {}, {}
  D.bite_flash = {}
  D.last_bite = nil
end

function D.start()
  D.reset()
  D.build_dungeon()
  D.shrine = 1
  D.imp = { energy = D.ENERGY, max = D.ENERGY, keys = 0 }
  enter_room(1)
end

-- K1+K3: a brand new dungeon
function D.new_dungeon()
  D.build_dungeon()
  D.shrine = 1
  D.imp.max, D.imp.energy = D.ENERGY, D.ENERGY
  enter_room(1)
end

-- ---------- drawing ----------
local function draw_creature(c)
  local K = KIND[c.kind]
  local s = SP[K.sp]
  if K.sp2 and (math.floor(c.t * ((c.kind == "bat") and 8 or 4)) % 2 == 1) then s = SP[K.sp2] end
  if c.kind == "echo" and ((c.recoil and c.recoil > 0) or c.state == "dying") then s = SP.echo_shut end
  local x, y = math.floor(c.x + 0.5), math.floor(c.y + 0.5) - c.h
  if c.recoil and c.recoil > 0 then x = x + (((D.frame // 2) % 2 == 0) and 1 or -1) end
  local flip = c.dir > 0
  if K.hang then
    FB.vline(math.floor(c.x) + 4, c.ceil, y - 1, 3)            -- its thread
    flip = false
  end
  if c.state == "dying" then
    local f = util.clamp(c.t / (K.big and 1.2 or 0.6), 0, 1)
    FB.draw(s, x, y + math.floor(f * 3), flip, function(v) return (math.random() < f) and nil or math.max(1, v - math.floor(f * 8)) end)
    return
  end
  if c.rise and c.rise < 1 then                           -- coming up out of the crack: only the top shows
    local vis = math.floor(c.h * math.max(0, c.rise))
    local yy = math.floor(c.y + 0.5) - vis
    FB.draw(s, x, yy, flip, function(v, i, j) if j >= vis then return nil end return v end)
    return
  end
  FB.outline(s, x, y, flip)
  FB.draw(s, x, y, flip)
  if c.kind == "grinder" and D.imp.target == c then        -- in a fight: the rollers turn, grit flies
    local rot = (D.frame // 2) % 2
    for i = 0, 4 do
      local xx = flip and (x + 15 - i) or (x + i)
      local a, b = ((i + rot) % 2 == 0) and 11 or 3, ((i + rot) % 2 == 0) and 3 or 11
      FB.px(xx, y + 6, a); FB.px(xx, y + 7, b); FB.px(xx, y + 9, b); FB.px(xx, y + 10, a)
    end
    for k = 0, 3 do
      local gx = flip and (x + 17 + (D.frame + k * 5) % 5) or (x - 2 - (D.frame + k * 5) % 5)
      FB.px(gx, y + 4 + ((D.frame // 2 + k * 3) % 8), 7)
    end
  end
end

local function draw_imp()
  local I = D.imp
  local x, y = math.floor(I.x + 0.5), math.floor(I.y + 0.5) - 9
  if I.state == "dead" then
    -- burning down: he flickers, sinks and goes to ash
    local f = util.clamp(I.t / 2.2, 0, 1)
    if f < 1 then
      FB.draw(SP.imp, x, y + math.floor(f * 6), I.dir > 0, function(v, i, j)
        if j < f * 9 then return nil end
        return ((D.frame + i + j) % 3 == 0) and 15 or math.max(1, v - 4)
      end)
    end
    for k = 0, 4 do FB.px(x + k + 1, math.floor(I.y) - 1, (k % 2 == 0) and 6 or 3) end       -- ash
    if (D.frame // 3) % 2 == 0 then FB.px(x + 2 + math.random(0, 2), y + 6 - math.floor(f * 6), 11) end
    return
  end
  if I.state == "rise" then
    local f = util.clamp(I.t / 1.2, 0, 1)
    local ry, cut = y + math.floor((1 - f) * 9), math.floor(I.y) - 1
    -- (2026-12-13, SPIKE: he got lost in the fire bowl as he rose) a black ring around what's up so far,
    -- like his outline the rest of the time, so he stands out against the flames
    local s = SP.imp
    for _, q in ipairs(s.pts) do
      local px_ = x + ((I.dir > 0) and (s.w - 1 - q[1]) or q[1])
      local py_ = ry + q[2]
      if py_ <= cut then
        FB.px(px_ - 1, py_, 0); FB.px(px_ + 1, py_, 0); FB.px(px_, py_ - 1, 0)
        if py_ + 1 <= cut then FB.px(px_, py_ + 1, 0) end
      end
    end
    FB.draw(s, x, ry, I.dir > 0, function(v, i, j)
      if ry + j > cut then return nil end
      return (f < 0.6) and 13 or v
    end)
    return
  end
  if I.hurt_t and I.hurt_t > 0 and (D.frame // 2) % 2 == 0 then return end   -- blinking when hit
  local moving = I.state == "go"
  local s = (moving and (D.frame // 6) % 2 == 1) and SP.imp2 or SP.imp
  local right = I.dir > 0
  FB.outline(s, x, y, right)
  FB.draw(s, x, y, right)
  if I.climbing then return end
  -- the pack on his back, the shield, and the sword (out in front, swung in a fight)
  local function P(dx, dy, v) FB.px(right and (x + dx) or (x + 5 - dx), y + dy, v) end
  P(-1, 4, 6); P(0, 4, 7); P(-1, 5, 5); P(0, 5, 6); P(-1, 6, 5)
  P(6, 6, 9); P(7, 6, 9)
  if I.swing and I.swing > 0 then
    for k = 0, 4 do P(7 + k, 5, 13) end
    P(12, 5, 15)
  else
    for k = 0, 3 do P(7 + k, 5 - k, 13) end
    P(11, 1, 15)
  end
  if I.potion and I.potion > 0 and (D.frame // 4) % 2 == 0 then P(2, -2, 12); P(4, -3, 9) end
end

local function draw_hud()
  local left
  if D.msg_t > 0 and D.msg then left = D.msg
  elseif S.loading then left = "LOADING"
  elseif not D.running then left = "II DUNGEON"
  else left = "DUNGEON" end
  FB.text(left, 1, 0, 15)
  if #left <= 7 then
    -- (2026-12-13, SPIKE option B) a heart, then all 8 slots over on the right: the ones he hasn't earned
    -- with a heart yet show as the faintest dots
    -- (2026-12-13, SPIKE: it sat right up against DUNGEON) centred in the gap between the title and a 2-digit
    -- room number: 3 px clear each side
    local I = D.imp
    local hx = 31
    FB.draw(SP.hud_heart, hx, 1)
    for i = 1, D.ENERGY_MAX do
      local v = (i > D.max_energy()) and 1 or ((i <= (I.energy or 0)) and 11 or 3)
      FB.px(hx + 5 + i * 2, 2, v); FB.px(hx + 5 + i * 2, 3, v)
    end
    local n = tostring(D.ri)
    FB.text(n, 64 - #n * 4, 0, 8)
  end
  FB.hline(0, 63, 6, 3)
end

function D.draw()
  if not D.room then FB.clear() draw_hud() return end
  local R = D.room
  -- the shrine's sigil glows while this is where he'll rise again (and as he rises)
  FB.load((R.bg_lit and (D.shrine == D.ri or D.imp.state == "rise")) and R.bg_lit or R.bg)
  -- torches flicker
  for _, t in ipairs(R.torches) do
    local x, y = t[1], t[2]
    FB.vline(x, y, y + 3, 5); FB.px(x - 1, y, 6); FB.px(x + 1, y, 6)
    local fl = (D.frame // 4 + x) % 3
    FB.px(x, y - 1, 15); FB.px(x, y - 2, (fl == 0) and 13 or 11)
    FB.px(x - 1, y - 1, (fl == 1) and 11 or 9); FB.px(x + 1, y - 2, (fl == 2) and 9 or 7)
  end
  -- the fire bowl flares when he passes it, or rises from it
  if R.bowl then
    local bx, by = R.bowl.x, R.bowl.y - 12
    local hot = (R.flare and R.flare > 0) or D.imp.state == "rise"
    for k = 0, hot and 5 or 2 do
      local fx_ = bx + 3 + ((D.frame // 3 + k * 2) % 5)
      FB.px(fx_, by - 1 - k, (k < 2) and 15 or 11)
    end
  end
  -- the SHAFT: grit trickling down the middle
  if R.grit then
    local off = (D.frame // 3) % 7
    for y = 30 + off, 120, 7 do FB.px(31 + (y // 7) % 2, y, 3) end
  end
  -- the bridge: planks hang from the rope by cords; a snapped one leaves a frayed cord and tumbles away
  if R.planks then
    for _, pl in ipairs(R.planks) do
      if pl.state == "on" or pl.state == "snap" then
        local jig = (pl.state == "snap" and (D.frame // 2) % 2 == 0) and 1 or 0
        FB.hline(pl.x, pl.x + 1, pl.y + jig, 12); FB.hline(pl.x, pl.x + 1, pl.y + 1 + jig, 6)
        FB.vline(pl.x + 1, pl.ry + 1, pl.y - 1, 4)
      else
        FB.vline(pl.x + 1, pl.ry + 1, pl.ry + 3, 4)
        if pl.state == "fall" then
          local x, y = pl.x + 1, math.floor(pl.fy)
          local dx, dy = math.floor(math.cos(pl.ang) * 2 + 0.5), math.floor(math.sin(pl.ang) * 2 + 0.5)
          FB.line(x - dx, y - dy, x + dx, y + dy, 11)
          FB.px(x, y - 4, 3); FB.px(x, y - 8, 2)
        end
      end
    end
  end
  -- the ossuary: skulls lit up as they chatter, a glint while they're at it
  if R.skulls then
    for _, sk in ipairs(R.skulls) do
      if sk.lit > 0 then
        FB.outline(SP.oss_lit, sk.x + 1, sk.y + 1); FB.draw(SP.oss_lit, sk.x + 1, sk.y + 1)
        if sk.lit > 1.2 and (D.frame // 2) % 2 == 0 then FB.px(sk.x + 6, sk.y, 15); FB.px(sk.x + 7, sk.y - 1, 11) end
      end
    end
  end
  local function draw_chest(ch)
    if not ch.gone then
      local s = ch.open and SP.chest_open or SP.chest
      local y = ch.y - s.h
      FB.outline(s, ch.x, y)
      local g = ch.gate                                  -- seen dimly through a shut grate
      if g and (g.lift or 0) < 0.6 then FB.draw(s, ch.x, y, false, function(v) return math.max(1, v - 6) end)
      else FB.draw(s, ch.x, y) end
    end
  end
  -- vault grates (SPIKE's pick, dungeon_vault_options.py v1, A): four thick bars, two riveted straps, a
  -- padlock. as the key turns the padlock drops, then the grate slides up into the lintel
  local function draw_gate(g)
    local x0, y0, fy = g.x, g.y - 15, g.y
    local lift = g.lift or 0
    local up = math.floor(util.clamp((lift - 0.3) / 0.7, 0, 1) * 14 + 0.5)
    local function gp(x, y, v) if y >= y0 then FB.px(x, y, v) end end
    for _, bx in ipairs({ 1, 5, 10, 14 }) do
      for y = y0 - up, fy - 1 - up do gp(x0 + bx, y, 11); gp(x0 + bx + 1, y, 7) end
      gp(x0 + bx, fy - up, 13)                           -- the points
    end
    for _, sy in ipairs({ y0 + 3, fy - 4 }) do
      for x = x0, x0 + 16 do gp(x, sy - up, 9); gp(x, sy + 1 - up, 5) end
      for _, rx in ipairs({ 2, 6, 11, 15 }) do gp(x0 + rx, sy - up, 13) end
    end
    if lift < 0.3 then
      local px_, ly = x0 + 7, y0 + 5 + math.floor(lift / 0.3 * 9)
      FB.px(px_ + 1, ly, 9); FB.px(px_ + 2, ly, 9); FB.px(px_, ly + 1, 9); FB.px(px_ + 3, ly + 1, 9)
      for y = ly + 2, ly + 5 do for x = px_, px_ + 3 do FB.px(x, y, 13) end end
      FB.px(px_ + 1, ly + 3, 0); FB.px(px_ + 1, ly + 4, 0); FB.px(px_ + 2, ly + 3, 15)
    end
  end
  if R.throne then                                       -- the cracks the zombies came up through
    for _, cracks in pairs(R.waves) do
      for _, cr in ipairs(cracks) do
        local x, y = cr[1], cr[2]
        FB.line(x - 2, y + 1, x + 9, y + 1, 0); FB.line(x - 1, y + 2, x + 8, y + 2, 0)
        for kk = -2, 9, 3 do FB.px(x + kk, y + 1, 6) end
      end
    end
  end
  if R.topdown then
    -- seen from above: whatever's lower on the floor is in front
    local all = {}
    if R.throne then
      local L, J = R.lich, R.jar
      all[#all + 1] = { y = 56, f = function()
        local s = SP.lich
        local bob = (L.state == "alive") and math.floor(math.sin(D.clock * 2.2) + 0.5) or 0
        local x = L.x + LART.lich.dx + ((L.flinch > 0) and (((D.frame // 2) % 2 == 0) and 1 or -1) or 0)
        local y = L.y + LART.lich.dy - math.floor(L.back + 0.5) + bob
        if L.state == "dying" then
          local f = util.clamp(L.t / 4, 0, 1)
          if f < 1 then
            FB.draw(s, x, y + math.floor(f * 8), false, function(v, i, j)
              if math.random() < f * 1.3 - (s.h - j) / s.h * 0.4 then return nil end
              if v == 0 then return 0 end
              return ((D.frame + i + j) % 3 == 0) and 15 or math.max(1, v - math.floor(f * 8))
            end)
          end
        elseif L.flash > 0 then
          FB.draw(s, x, y, false, function(v) return (v == 0) and 0 or math.min(15, v + 6) end)
        else
          FB.draw(s, x, y)
        end
      end }
      all[#all + 1] = { y = 76, f = function()
        if J.state == "on" then
          FB.outline(SP.jar, J.x, J.y); FB.draw(SP.jar, J.x, J.y)
          local gl = (D.frame // 6) % 2
          for k, g in ipairs({ { 45, 66 }, { 57, 68 }, { 46, 71 }, { 58, 73 }, { 51, 62 } }) do
            if (k + gl) % 2 == 0 then FB.px(g[1], g[2], 5) end
          end
        elseif J.state == "fall" then
          local x, y = math.floor(J.fx), math.floor(J.fy)
          if J.vy < 0 then FB.outline(SP.jar, x, y); FB.draw(SP.jar, x, y)
          else FB.outline(SP.jar_side, x - 1, y + 2); FB.draw(SP.jar_side, x - 1, y + 2) end   -- tumbling
        end
      end }
    end
    for _, ch in ipairs(R.chests) do all[#all + 1] = { y = ch.y, f = function() draw_chest(ch) end } end
    for _, c in ipairs(R.cre) do all[#all + 1] = { y = c.floor or c.y, f = function() draw_creature(c) end } end
    all[#all + 1] = { y = D.imp.y + 0.5, f = draw_imp }
    table.sort(all, function(a, b) return a.y < b.y end)
    for _, it in ipairs(all) do it.f() end
  else
    for _, ch in ipairs(R.chests) do draw_chest(ch) end
    for _, g in ipairs(R.gates) do draw_gate(g) end
    for _, c in ipairs(R.cre) do draw_creature(c) end
    draw_imp()
  end
  for _, q in ipairs(D.pops) do
    local s = SP[q.item]
    if s then
      local y = math.floor(q.y - math.min(q.t, 0.5) * 16)
      if q.t < 1.0 or (D.frame // 2) % 2 == 0 then FB.outline(s, q.x, y); FB.draw(s, q.x, y) end
    end
  end
  if R.spells then                                         -- the Lich's spells on their way
    -- (2026-12-13, SPIKE picked option A, mock-ups/dungeon_spells_mockup.py: they were too tiny to see)
    -- a fireball with a flame tail, a spinning ice star, a dark ring round a black heart; a black halo round each
    for _, sp_ in ipairs(R.spells) do
      local x, y = sp_.x, sp_.y
      local dx, dy = sp_.tx - sp_.x, sp_.ty - sp_.y
      local d = math.max(1, math.sqrt(dx * dx + dy * dy))
      local ux, uy = dx / d, dy / d
      local vx, vy = -uy, ux
      local pts = {}
      local function put(px_, py_, v)
        local k = math.floor(px_ + 0.5) * 256 + math.floor(py_ + 0.5)
        if not pts[k] or v > pts[k] then pts[k] = v end
      end
      if sp_.kind == "fire" then
        local f = D.frame // 2
        for k = 1, 7 do                                      -- the tail, licking side to side
          local w = math.sin(f * 1.7 + k) * (k / 4)
          put(x - ux * k + vx * w, y - uy * k + vy * w, math.max(3, 13 - k * 2))
          if k < 4 then put(x - ux * k - vx * (1 - w), y - uy * k - vy * (1 - w), math.max(3, 9 - k * 2)) end
        end
        for a = -1, 1 do for b = -1, 1 do put(x + a, y + b, 12) end end
        put(x, y, 15); put(x + ux * 2, y + uy * 2, 9)
      elseif sp_.kind == "ice" then
        local rot = ((D.frame // 4) % 2) * math.pi / 4
        for k = 0, 3 do
          local a = rot + k * math.pi / 2
          put(x + math.cos(a), y + math.sin(a), 13)
          put(x + math.cos(a) * 2, y + math.sin(a) * 2, 11)
          put(x + math.cos(a) * 3, y + math.sin(a) * 3, 8)
          put(x + math.cos(a + math.pi / 4) * 1.5, y + math.sin(a + math.pi / 4) * 1.5, 9)
        end
        put(x, y, 15)
      else
        local f = D.frame // 3
        for k = 0, 7 do
          local a = k * math.pi / 4 + f * 0.5
          put(x + math.cos(a) * 3.2, y + math.sin(a) * 3.2, (k % 2 == 0) and 8 or 5)
        end
        for a = -1, 1 do for b = -1, 1 do put(x + a, y + b, 1) end end
        pts[math.floor(x + 0.5) * 256 + math.floor(y + 0.5)] = 3
      end
      for k in pairs(pts) do                                 -- the halo
        local qx, qy = k // 256, k % 256
        for a = -1, 1 do
          for b = -1, 1 do
            if not pts[(qx + a) * 256 + qy + b] and qy + b >= TOP then FB.px(qx + a, qy + b, 0) end
          end
        end
      end
      for k, v in pairs(pts) do if k % 256 >= TOP then FB.px(k // 256, k % 256, v) end end
    end
  end
  if R.soul then                                           -- the soul, escaping
    local so = R.soul
    local x, y = math.floor(so.x + 0.5), math.floor(so.y + 0.5)
    local dim = math.floor(so.t * 4)
    FB.outline(SP.soul, x, y)
    FB.draw(SP.soul, x, y, false, function(v) return math.max(1, v - dim) end)
  end
  if R.shards then                                         -- the jar's glass on the floor
    local s1 = R.shards[1]
    local t = s1.t
    local fade = math.max(0, math.floor((t - 2.5) * 6))
    for k, q in ipairs(R.shards) do
      local glint = ((D.frame // 5) + k) % 7 == 0
      local v = (glint and 15 or ((t < 0.6) and 9 or 6)) - fade
      if v > 0 then
        local qx, qy = math.floor(q.x + 0.5), math.floor(q.y + 0.5)
        FB.px(qx, qy, v)
        if q.two then FB.px(qx + 1, qy, math.max(1, v - 3)) end
      end
    end
  end
  if R.burst and R.burst > 0 and R.jar then                -- the moment it hits: a bright burst
    R.burst = R.burst - 1
    local cx, cy = math.floor(R.jar.fx + 3), math.floor(R.jar.fy + 8)
    for _, o in ipairs({ { 0, 0, 15 }, { -1, 0, 15 }, { 1, 0, 15 }, { 0, -1, 15 }, { 0, 1, 12 }, { -3, -2, 12 },
      { 3, -2, 12 }, { -4, 1, 11 }, { 4, 1, 11 }, { -2, 3, 9 }, { 2, 3, 9 }, { -6, -3, 9 }, { 6, -4, 9 },
      { -6, 3, 7 }, { 6, 3, 7 }, { 0, -5, 9 }, { 0, 5, 7 }, { -2, -1, 13 }, { 2, -1, 13 } }) do
      FB.px(cx + o[1], cy + o[2], o[3])
    end
  end
  for _, q in ipairs(D.puffs) do if q.y >= TOP then FB.px(math.floor(q.x), math.floor(q.y), q.lv) end end
  draw_hud()
end

return D
