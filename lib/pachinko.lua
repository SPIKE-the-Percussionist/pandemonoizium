-- pandemoNOIZium :: HELL PACHINKO
-- four caves in the rock drop skulls. two imps on ledges catch them in bone
-- chutes and fire them onto the playfield; E2 / E3 aim the left / right chute.
-- every skull is a bite of the sample, and everything it hits changes it:
--   bone pins ........ a tiny click, a nudge in pitch
--   Belial, Asmodeus . (sigil bumpers) a hard kick, the bite turns round
--   Buer ............. (the wheel of goat legs) it rides the wheel, stuttering
--   the fire ......... crushes the bit depth
--   the maw .......... shut: skulls bounce off it. hit it enough and it yawns open.
--                      open: a skull that drops in gets chewed (its bite loops),
--                      then it's gone and comes back from the caves as a new bite.
--   five lava pits ... a skull sinks, its bite looping and fading to nothing,
--                      and comes back from the caves as a new bite.
-- two meddling imps start parked above the pits. send them out (grid / K1+K3)
-- and they wander the playfield, swatting skulls about.
-- the 16 little skulls along the top of the rock are the 16 bites.
-- upright screen, 64 x 128 (the norns is turned 90 deg clockwise).

local FB = include("lib/fb")
local S

local P = {}

function P.init(fb, snd)
  FB, S = fb, snd
end

local function p(id) return params:get(id) end

-- ---------- layout ----------
local G = 0.10                  -- gravity, px per frame per frame (30 fps)
local WL, WR = 5, 58            -- playfield walls (skull's left edge limits)
local CAVES = { 9, 23, 40, 54 }
local PIT_TOP = 112             -- top of the pit dividers
local LAVA = 118                -- the lava's surface
local DIV = { 0, 12, 25, 38, 51, 63 }

-- the aiming imps' chutes: where skulls land (hopper), how long the chute is
local CHUTE = {
  { hx = 16, hy = 27, side = 1 },     -- left imp, fires right
  { hx = 47, hy = 27, side = -1 },    -- right imp, fires left
}
local CHUTE_LEN = 11

-- bone pins, staggered rows, with room left for the big pieces
local PINS = {}
do
  local keep_out = {
    { 22, 48, 42, 74 },    -- the maw
    { 4, 72, 20, 88 },     -- Belial
    { 42, 42, 60, 60 },    -- Asmodeus
    { 36, 74, 60, 102 },   -- Buer
    { 10, 86, 32, 100 },   -- the fire
    { 2, 98, 62, 111 },    -- parking ledges
  }
  for row = 0, 7 do
    local y = 44 + row * 7
    local off = (row % 2 == 0) and 0 or 4
    for x = 8 + off, 57, 8 do
      local ok = true
      for _, k in ipairs(keep_out) do
        if x >= k[1] and x <= k[3] and y >= k[2] and y <= k[4] then ok = false end
      end
      if ok then PINS[#PINS + 1] = { x = x, y = y, flash = 0 } end
    end
  end
end
P.PINS = PINS

-- sigils (base strokes from SPIKE's NOIZ DEMONS firmware, goetia.c)
local BELIAL = { { 0, -14, 0, 8 }, { 0, -4, -13, -11 }, { -13, -11, -10, 3 }, { -10, 3, 0, 2 }, { 0, -4, 13, -11 },
  { 13, -11, 10, 3 }, { 10, 3, 0, 2 }, { 0, 8, 5, 12 }, { 5, 12, 0, 16 }, { 0, 16, -5, 12 }, { -5, 12, 0, 8 } }
local BELIAL_N = { { 0, 12 } }
local ASMODEUS = { { 0, -14, 0, 6 }, { -10, -12, -10, -2 }, { 10, -12, 10, -2 }, { -10, -2, 10, -2 }, { -10, -12, -13, -8 },
  { 10, -12, 13, -8 }, { 0, 6, -6, 10 }, { -6, 10, 0, 14 }, { 0, 14, 6, 16 } }
local ASMODEUS_N = { { -10, -12 }, { 10, -12 } }
local BUER = { { 1, -2, 2, 1 }, { 2, 1, 0, 2 }, { 0, 2, -2, 1 }, { -2, 1, -1, -2 }, { -1, -2, 1, -2 }, { 1, -2, 6, -3 },
  { 6, -3, 5, -9 }, { 5, -9, 8, -11 }, { 8, -11, 5, -10 }, { 8, -11, 8, -8 }, { 2, 1, 5, 4 }, { 5, 4, 10, 2 },
  { 10, 2, 12, 4 }, { 12, 4, 10, 2 }, { 12, 4, 9, 5 }, { 0, 2, -2, 6 }, { -2, 6, 2, 10 }, { 2, 10, 0, 13 },
  { 0, 13, 2, 11 }, { 0, 13, -2, 11 }, { -2, 1, -6, -1 }, { -6, -1, -9, 5 }, { -9, 5, -12, 4 }, { -12, 4, -9, 5 },
  { -12, 4, -10, 2 }, { -1, -2, -2, -6 }, { -2, -6, -7, -7 }, { -7, -7, -8, -11 }, { -8, -11, -8, -8 }, { -8, -11, -5, -10 } }

local BUMPERS = {
  { name = "BELIAL", x = 11, y = 80, r = 7, segs = BELIAL, nodes = BELIAL_N, flash = 0 },
  { name = "ASMODEUS", x = 52, y = 51, r = 7, segs = ASMODEUS, nodes = ASMODEUS_N, flash = 0 },
}
P.BUMPERS = BUMPERS
local WHEEL = { x = 48, y = 88, r = 8, ang = 0, flash = 0 }
P.WHEEL = WHEEL
local FIRE = { x0 = 13, x1 = 29, y = 95 }      -- top of the flames
local MAW = { x = 32, y = 62, base = 70 }
P.MAW = MAW

-- ---------- sprites ----------
local SKULL = FB.sprite({ ".cfc.", "cfffc", "cffca", "f0c0a", "cfffa", ".a5a.", ".a.a." })
local IMP = FB.sprite({ "9...9.", ".aaa..", "af2aa.", ".a0a..", "..aaa.", ".aaaa.", ".a.a8.", ".a..a.", "a8..a8" })
local MINI = FB.sprite({ ".c.", "ccc", "c0c", ".c." })
local MAW_OPEN = FB.sprite({
  "..d.........d..",
  ".b8.........8b.",
  "b7e.........e7b",
  "b7...........7b",
  "b7ff.......ff7b",
  "b7...........7b",
  ".b7e.......e7b.",
  ".b7.........7b.",
  "..b7ff...ff7b..",
  "..b7.......7b..",
  "...b7.e.e.7bf..",
  "...9b77777b9...",
  "....5666665....",
})
-- shut: a dark bud; the big zigzag of interlocked teeth is drawn on top
local MAW_SHUT
do
  local HW = { 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 5, 5, 5, 4, 4 }
  local rows = {}
  for _, hw in ipairs(HW) do
    local t = {}
    for x = 0, 14 do t[x + 1] = "." end
    for x = 7 - hw, 7 + hw do t[x + 1] = "3" end
    if hw >= 1 then t[7 - hw + 1] = "b"; t[7 + hw + 1] = "b" end
    if hw >= 3 then t[7 - hw + 2] = "7"; t[7 + hw] = "5" end
    rows[#rows + 1] = table.concat(t)
  end
  rows[1] = ".......d......."
  rows[#rows + 1] = "...9b77777b9..."
  rows[#rows + 1] = "....5666665...."
  MAW_SHUT = FB.sprite(rows)
end
local ZIG = { { 7, 1 }, { 7, 3 }, { 5, 5 }, { 9, 8 }, { 5, 11 }, { 8, 14 } }

-- ---------- state ----------
P.skulls = {}
P.running = true
P.frame = 0
P.id = 0
P.drop_t = 0
P.bite_flash = {}
P.last_bite = nil
P.msg, P.msg_t = nil, 0
P.gest = { quake = false, hellfire = false, still = false }
P.cave_flash = { 0, 0, 0, 0 }
P.blink = { 0, 0, 0, 0 }
P.pit_glow = { 0, 0, 0, 0, 0 }
P.fire_flash = 0

-- the maw: "shut", "yawn" (opening), "open", "snap" (closing on a skull), "chew"
local maw = { state = "shut", hits = 0, t = 0, twitch = 0, sk = nil }
P.maw = maw

-- the two meddling imps
local IMPS = {
  { home_x = 5, home_y = 100, flip = false, x = 5, y = 100, state = "park", tx = 5, ty = 100, ax = 0, ay = 0,
    swat = 0, cool = 0, wt = 0, out_t = 0 },
  { home_x = 54, home_y = 100, flip = true, x = 54, y = 100, state = "park", tx = 54, ty = 100, ax = 0, ay = 0,
    swat = 0, cool = 0, wt = 0, out_t = 0 },
}
P.IMPS = IMPS

function P.say(s, frames) P.msg, P.msg_t = s, frames or 36 end

function P.count()
  local n = 0
  for _, sk in ipairs(P.skulls) do if not sk.doomed then n = n + 1 end end
  return n
end

local function remove(sk)
  for i, s in ipairs(P.skulls) do if s == sk then table.remove(P.skulls, i) return end end
end

local function fresh_bite(except)
  local used, free = {}, {}
  for _, sk in ipairs(P.skulls) do used[sk.bite] = true end
  for b = 1, S.N do if not used[b] and b ~= except then free[#free + 1] = b end end
  if #free == 0 then for b = 1, S.N do if b ~= except then free[#free + 1] = b end end end
  return free[math.random(#free)]
end

local function clean(sk)
  sk.semi, sk.rev, sk.bits, sk.scorch = 0, false, 16, 0
end

-- ---------- sound ----------
local function pan_of(x) return util.clamp((x - 30) / 26, -1, 1) end

local function play(sk, o)
  o = o or {}
  o.semi = (o.semi or 0) + sk.semi
  if o.rev == nil then o.rev = sk.rev end
  o.bits = math.min(o.bits or 16, sk.bits)
  o.pan = o.pan or pan_of(sk.x + 2)
  S.bite(sk.bite, o)
  P.bite_flash[sk.bite] = 6
  P.last_bite = sk.bite
end

-- ---------- adding / taking away ----------
-- a skull drops out of a cave (cave c, or a random one)
local function release(sk, c)
  c = c or math.random(1, 4)
  local ch = (c <= 2) and CHUTE[1] or CHUTE[2]
  sk.state = "fall"
  sk.x = CAVES[c] - 2
  sk.y = 16
  sk.vx = (ch.hx - 2 - sk.x) / 9
  sk.vy = 0.4
  sk.chute = ch
  sk.cool = {}
  sk.ride = nil
  sk.launched = false
  P.cave_flash[c] = 6
end

function P.add(bite)
  if not S.ready then P.say("LOADING") return false end
  if P.count() >= p("pk_skulls") then P.say("FULL") return false end
  P.id = P.id + 1
  local sk = { id = P.id, bite = bite, state = "hold" }
  clean(sk)
  P.skulls[#P.skulls + 1] = sk
  release(sk)
  return true
end

function P.add_random() return P.add(fresh_bite()) end

local function doom(sk)
  if sk.doomed then return end
  sk.doomed = true
  if sk.state == "hold" then remove(sk) end
end

function P.remove_one()
  local pick
  for _, sk in ipairs(P.skulls) do
    if not sk.doomed and (not pick or sk.id > pick.id) then pick = sk end
  end
  if not pick then P.say("NO SKULLS") return false end
  doom(pick)
  P.say("BEGONE")
  return true
end

function P.remove_bite(b)
  local any = false
  for _, sk in ipairs(P.skulls) do
    if sk.bite == b and not sk.doomed then doom(sk); any = true end
  end
  if any then P.say("BEGONE") end
  return any
end

function P.has_bite(b)
  for _, sk in ipairs(P.skulls) do if sk.bite == b and not sk.doomed then return true end end
  return false
end

function P.trim()
  local over = P.count() - p("pk_skulls")
  for _ = 1, over do P.remove_one() end
end

-- a skull is used up (chewed or sunk): gone for good if doomed, else back to the caves
local function recycle(sk)
  if sk.doomed then remove(sk) return end
  if p("reborn") == 1 then sk.bite = fresh_bite(sk.bite) end
  clean(sk)
  sk.state = "hold"
end

-- ---------- the meddling imps ----------
local function imp_dist(imp, x, y) return math.sqrt((imp.x + 3 - x) ^ 2 + (imp.y + 4 - y) ^ 2) end

-- send an imp out to (x, y) on the playfield. which = 1 / 2, or nil = the next parked one
function P.send_imp(x, y, which)
  local imp = which and IMPS[which]
  if not imp then
    for _, im in ipairs(IMPS) do if im.state == "park" or im.state == "home" then imp = im break end end
  end
  if not imp then
    -- both out: the one that's been out longest goes to the new spot
    imp = (IMPS[1].out_t >= IMPS[2].out_t) and IMPS[1] or IMPS[2]
  end
  x = x or (14 + math.random() * 36)
  y = y or (44 + math.random() * 50)
  imp.ax = util.clamp(x - 3, 6, 52)
  imp.ay = util.clamp(y - 4, 30, 98)
  imp.tx, imp.ty = imp.ax, imp.ay
  if imp.state == "park" or imp.state == "home" then imp.out_t = 0 end
  imp.state = "walk"
  P.say("MEDDLE")
  return imp
end

function P.home_imp(imp)
  if imp.state == "park" then return end
  imp.state = "home"
  imp.tx, imp.ty = imp.home_x, imp.home_y
end

function P.park_all()
  local any = false
  for _, imp in ipairs(IMPS) do if imp.state ~= "park" then P.home_imp(imp); any = true end end
  P.say(any and "HOME!" or "PARKED")
end

-- grid: the imp at (x, y), if one is out there
function P.imp_at(x, y, rad)
  for _, imp in ipairs(IMPS) do
    if imp.state ~= "park" and imp.state ~= "home" and imp_dist(imp, x, y) <= (rad or 7) then return imp end
  end
end

local function imp_tick(imp)
  if imp.swat > 0 then imp.swat = imp.swat - 1 end
  if imp.cool > 0 then imp.cool = imp.cool - 1 end
  if imp.state == "park" then return end
  imp.out_t = imp.out_t + 1
  local sp = (imp.state == "wander") and 0.35 or 0.9
  local dx, dy = imp.tx - imp.x, imp.ty - imp.y
  local d = math.sqrt(dx * dx + dy * dy)
  if d <= sp then
    imp.x, imp.y = imp.tx, imp.ty
    if imp.state == "home" then imp.state = "park"; imp.x, imp.y = imp.home_x, imp.home_y
    elseif imp.state == "walk" then imp.state = "wander"; imp.wt = 0 end
  else
    imp.x, imp.y = imp.x + dx / d * sp, imp.y + dy / d * sp
  end
  if imp.state == "wander" and not P.gest.still then
    imp.wt = imp.wt - 1
    if imp.wt <= 0 or d <= sp then
      imp.wt = 30 + math.random(60)
      imp.tx = util.clamp(imp.ax + (math.random() - 0.5) * 18, 6, 52)
      imp.ty = util.clamp(imp.ay + (math.random() - 0.5) * 14, 30, 98)
    end
  end
  if imp.state == "walk" or imp.state == "home" then imp.flip = dx < 0 end
end

-- ---------- physics ----------
local function speed(sk) return math.sqrt(sk.vx * sk.vx + sk.vy * sk.vy) end

-- bounce sk off a round thing at (cx, cy); returns true when it hit
local function bounce_round(sk, cx, cy, r, rest)
  local sx, sy = sk.x + 2, sk.y + 3
  local dx, dy = sx - cx, sy - cy
  local d = math.sqrt(dx * dx + dy * dy)
  if d >= r + 3 or d < 0.001 then return false end
  local nx, ny = dx / d, dy / d
  local vn = sk.vx * nx + sk.vy * ny
  if vn > 0 then return false end            -- already moving away
  sk.vx = sk.vx - (1 + rest) * vn * nx
  sk.vy = sk.vy - (1 + rest) * vn * ny
  sk.x, sk.y = cx + nx * (r + 3) - 2, cy + ny * (r + 3) - 3
  return true, -vn, nx, ny
end

local function rest_of() return P.gest.still and 0.3 or (0.25 + 0.5 * p("pk_bounce")) end
local function jitter(sk, a)
  if P.gest.still then return end
  sk.vx = sk.vx + (math.random() - 0.5) * a
end

local function cap(sk, m)
  local s = speed(sk)
  if s > m then sk.vx, sk.vy = sk.vx / s * m, sk.vy / s * m end
end

local function crush(sk, n)
  sk.bits = math.max(2, sk.bits - n)
  sk.scorch = math.min(3, sk.scorch + 1)
end

-- the chute: slide down it, fire off the end along the imp's aim
function P.aim_dir(ch)
  local a = (ch.side > 0) and p("pk_aim_l") or p("pk_aim_r")
  local ang = math.rad(80 - a * 75)              -- 80 deg (straight down-ish) .. 5 deg (flat out)
  return ch.side * math.cos(ang), math.sin(ang)
end

local function in_chute(sk)
  local ch = sk.chute
  local dx, dy = P.aim_dir(ch)
  sk.t = sk.t + 1
  local along = math.min(CHUTE_LEN, sk.t * 1.2)
  sk.x = ch.hx + dx * along - 2
  sk.y = ch.hy + dy * along - 5
  if along >= CHUTE_LEN then
    local v = 1.7 + p("pk_bounce") * 0.4
    sk.vx, sk.vy = dx * v, dy * v
    sk.state = "fall"
    sk.launched = true
    play(sk, { dur = 0.02, amp = 0.4 })      -- a little clack leaving the chute
  end
end

local function hit_pins(sk)
  for i, pin in ipairs(PINS) do
    if (sk.cool[i] or 0) <= 0 then
      local hit, vn = bounce_round(sk, pin.x, pin.y, 1, rest_of())
      if hit then
        sk.cool[i] = 6
        pin.flash = 4
        jitter(sk, 0.5)
        if not P.gest.still and math.random() < 0.7 then
          sk.semi = util.clamp(sk.semi + ((math.random() < 0.5) and -1 or 1), -12, 12)
        end
        if P.gest.hellfire then crush(sk, 1) end
        play(sk, { dur = 0.03, amp = util.clamp(0.25 + vn * 0.3, 0.2, 0.8) })
        return
      end
    end
  end
end

local function hit_bumpers(sk)
  for i, b in ipairs(BUMPERS) do
    local key = "b" .. i
    if (sk.cool[key] or 0) <= 0 then
      local hit, _, nx, ny = bounce_round(sk, b.x, b.y, b.r, 0)
      if hit then
        sk.cool[key] = 10
        local kick = 2.4 + p("pk_bounce") * 0.8
        sk.vx, sk.vy = nx * kick, ny * kick - 0.4
        jitter(sk, 0.6)
        b.flash = 8
        sk.rev = not sk.rev
        if P.gest.hellfire then crush(sk, 2) end
        play(sk, { amp = 1 })
        return
      end
    end
  end
end

local function hit_wheel(sk)
  if (sk.cool.w or 0) > 0 then return end
  local sx, sy = sk.x + 2, sk.y + 3
  local dx, dy = sx - WHEEL.x, sy - WHEEL.y
  if dx * dx + dy * dy < (WHEEL.r + 3) ^ 2 then
    -- caught on the goat legs: it rides round, stuttering. v0.3.1: now and then
    -- (PARAMS > buer long rides) it gets stuck on and goes round and round for seconds (no message)
    sk.state = "ride"
    local long = math.random() < p("pk_buer_long")
    sk.ride = { a = math.atan(dy, dx), t = 0, len = long and (60 + math.random(90)) or (14 + math.random(10)),
      every = math.random(2, 4), long = long }
    WHEEL.flash = 6
    if P.gest.hellfire then crush(sk, 2) end
  end
end

local function ride(sk)
  local r = sk.ride
  r.t = r.t + 1
  -- the stutter: the bite's start, over and over, as it goes round
  if (r.t - 1) % r.every == 0 then
    local fade = r.long and (1 - 0.5 * r.t / r.len) or (1 - 0.1 * (r.t // r.every))
    play(sk, { dur = r.every / 30 * 0.9, amp = math.max(0.25, 0.85 * fade) })
    P.bite_flash[sk.bite] = 4
    WHEEL.flash = math.max(WHEEL.flash, 2)
    -- long rides drift in pitch as he spins faster
    if r.long and r.t % (r.every * 6) == 0 then r.every = math.max(1, r.every - 1) end
  end
  r.a = r.a + 0.18
  local rad = WHEEL.r + 2
  sk.x = WHEEL.x + math.cos(r.a) * rad - 2
  sk.y = WHEEL.y + math.sin(r.a) * rad - 3
  if r.t >= r.len then
    -- flung off, along the way it was going round
    local v = 1.8 + math.random() * 0.8
    sk.vx, sk.vy = -math.sin(r.a) * v, math.cos(r.a) * v
    sk.state = "fall"
    sk.cool.w = 20
    sk.ride = nil
  end
end

local function hit_fire(sk)
  local cx, bot = sk.x + 2, sk.y + 7
  if sk.vy > 0 and cx >= FIRE.x0 and cx <= FIRE.x1 and bot >= FIRE.y and bot <= FIRE.y + 4 then
    sk.y = FIRE.y - 7
    sk.vy = -(math.max(1.0, sk.vy * 0.55))
    jitter(sk, 1.2)
    crush(sk, P.gest.hellfire and 6 or 4)
    P.fire_flash = 8
    play(sk, { amp = 0.9 })
  end
end

-- the maw
-- v0.4.6 (SPIKE): no on-screen messages for the maw (opens / chomp / closes)
local function maw_open()
  if maw.state ~= "shut" then return end
  maw.state, maw.t = "yawn", 0
end
P.open_maw = function() maw_open() end

local function hit_maw(sk)
  local sx, sy = sk.x + 2, sk.y + 3
  if maw.state == "open" then
    -- dropped in between the jaws: caught
    if sk.vy > 0 and math.abs(sx - MAW.x) <= 4 and sy >= MAW.base - 16 and sy <= MAW.base - 8 then
      maw.state, maw.t, maw.sk = "snap", 0, sk
      sk.state = "chew"
      sk.x, sk.y = MAW.x - 2, MAW.base - 14
      local sl = S.slices[sk.bite]
      local chew = p("pk_chew")
      -- v0.3.1: chewed savagely: an octave or so down, ground to grit, distorted,
      -- chopped by the jaws chomping (PARAMS > hell pachinko > maw savagery)
      S.loop(sk.bite, { semi = sk.semi, rev = sk.rev, bits = sk.bits, pan = pan_of(MAW.x),
        hold = chew, fade = 0.4, amp = 0.9, chew = p("pk_maw_fx") })
      P.bite_flash[sk.bite] = 12
      P.last_bite = sk.bite
      return true
    end
    if (sk.cool.m or 0) <= 0 then
      if bounce_round(sk, MAW.x, MAW.y + 2, 6, 0.5) then sk.cool.m = 8; jitter(sk, 1); return true end
    end
    return false
  end
  if (sk.cool.m or 0) > 0 then return false end
  if maw.state == "shut" or maw.state == "chew" or maw.state == "snap" then
    local hit, vn = bounce_round(sk, MAW.x, MAW.y + 1, 6, rest_of())
    if hit then
      sk.cool.m = 8
      jitter(sk, 0.8)
      maw.twitch = 6
      play(sk, { dur = 0.05, amp = util.clamp(0.5 + vn * 0.3, 0.5, 1), bits = 6 })   -- a sharp crack off the teeth
      if maw.state == "shut" then
        maw.hits = maw.hits + 1
        if maw.hits >= p("pk_maw_hits") then maw_open() end
      end
      return true
    end
  end
  return false
end

local function sink(sk)
  local cx = sk.x + 2
  local pit = 1
  for i = 1, 5 do if cx >= DIV[i] and cx < DIV[i + 1] then pit = i end end
  pit = util.clamp(pit, 1, 5)
  sk.state = "sink"
  sk.pit = pit
  sk.sink_t = 0
  sk.x = util.clamp(sk.x, DIV[pit] + 2, DIV[pit + 1] - 6)
  sk.y = LAVA - 5
  local t = p("pk_sink")
  S.loop(sk.bite, { semi = sk.semi, rev = sk.rev, bits = sk.bits, pan = pan_of(cx),
    hold = 0, fade = t, amp = 0.8, sink = 1 })
  P.pit_glow[pit] = 10
  P.bite_flash[sk.bite] = 8
end

local function fall(sk)
  sk.vy = sk.vy + G
  sk.x = sk.x + sk.vx
  sk.y = sk.y + sk.vy
  sk.vx = sk.vx * 0.995
  for k, c in pairs(sk.cool) do if c > 0 then sk.cool[k] = c - 1 end end

  -- out of a cave into its chute
  if not sk.launched then
    if sk.y + 5 >= sk.chute.hy then sk.state = "chute"; sk.t = 0 end
    return
  end
  -- walls and the rock ceiling
  if sk.x < WL then sk.x = WL; sk.vx = math.abs(sk.vx) * 0.6 end
  if sk.x > WR then sk.x = WR; sk.vx = -math.abs(sk.vx) * 0.6 end
  if sk.y < 24 and sk.vy < 0 then sk.y = 24; sk.vy = math.abs(sk.vy) * 0.3 end

  if sk.y > 30 and sk.y < 104 then
    hit_pins(sk)
    hit_bumpers(sk)
    if sk.state == "fall" then hit_wheel(sk) end
    if sk.state == "fall" then hit_fire(sk) end
    if sk.state == "fall" then hit_maw(sk) end
  end
  if sk.state ~= "fall" then return end
  -- the parking ledges
  local cx, bot = sk.x + 2, sk.y + 7
  if sk.vy > 0 and bot >= 109 and bot <= 112 and (cx <= 12 or cx >= 51) then
    sk.y = 102; sk.vy = -sk.vy * 0.35; sk.vx = sk.vx + ((cx <= 12) and 0.6 or -0.6)
  end
  -- the bone spikes on top of the pit dividers
  if sk.vy > 0 and bot >= PIT_TOP - 1 and bot <= PIT_TOP + 3 then
    for i = 2, 5 do
      if math.abs(cx - DIV[i]) <= 1.5 then
        sk.vx = (cx < DIV[i]) and -0.8 or 0.8
        sk.vy = -sk.vy * 0.3
        sk.y = PIT_TOP - 8
      end
    end
  end
  cap(sk, 4.5)
  if sk.y + 5 >= LAVA then sink(sk) end
end

-- the imps swat skulls that come near
local function meddle(sk)
  if P.gest.still then return end
  for _, imp in ipairs(IMPS) do
    if (imp.state == "wander" or imp.state == "walk") and imp.cool <= 0 and imp_dist(imp, sk.x + 2, sk.y + 3) < 7 then
      if math.random() < p("pk_meddle") then
        sk.vx = (math.random() - 0.5) * 3.2
        sk.vy = -(0.8 + math.random() * 1.6)
        imp.swat = 8
        imp.flip = (sk.x + 2) < imp.x + 3
        S.click(sk.bite, 0.7, pan_of(sk.x + 2))
      end
      imp.cool = 25
    end
  end
end

-- ---------- per frame ----------
function P.tick(dt)
  P.frame = P.frame + 1
  if P.msg_t > 0 then P.msg_t = P.msg_t - 1 end
  for b, v in pairs(P.bite_flash) do if v > 0 then P.bite_flash[b] = v - 1 end end
  for i = 1, 4 do
    if P.cave_flash[i] > 0 then P.cave_flash[i] = P.cave_flash[i] - 1 end
    if P.blink[i] > 0 then P.blink[i] = P.blink[i] - 1 elseif math.random() < 0.005 then P.blink[i] = 5 end
  end
  for i = 1, 5 do if P.pit_glow[i] > 0 then P.pit_glow[i] = P.pit_glow[i] - 1 end end
  for _, pin in ipairs(PINS) do if pin.flash > 0 then pin.flash = pin.flash - 1 end end
  for _, b in ipairs(BUMPERS) do if b.flash > 0 then b.flash = b.flash - 1 end end
  if WHEEL.flash > 0 then WHEEL.flash = WHEEL.flash - 1 end
  if P.fire_flash > 0 then P.fire_flash = P.fire_flash - 1 end
  if maw.twitch > 0 then maw.twitch = maw.twitch - 1 end

  -- chewing and sinking finish even when stopped
  local list = {}
  for i, sk in ipairs(P.skulls) do list[i] = sk end
  for _, sk in ipairs(list) do
    if sk.state == "sink" then
      sk.sink_t = sk.sink_t + dt
      if sk.sink_t >= p("pk_sink") then recycle(sk) end
    end
  end
  -- the maw
  maw.t = maw.t + dt
  if maw.state == "yawn" and maw.t >= 0.3 then maw.state, maw.t = "open", 0
  elseif maw.state == "open" and maw.t >= p("pk_maw_wait") and not P.gest_fever then
    maw.state, maw.t, maw.hits = "shut", 0, 0
  elseif maw.state == "snap" and maw.t >= 0.15 then maw.state, maw.t = "chew", 0
  elseif maw.state == "chew" and maw.t >= p("pk_chew") then
    maw.state, maw.t, maw.hits = "shut", 0, 0
    if maw.sk then recycle(maw.sk); maw.sk = nil end
  end
  if not P.running then return end

  WHEEL.ang = WHEEL.ang + 0.09
  for _, imp in ipairs(IMPS) do imp_tick(imp) end

  -- QUAKE: the whole machine shakes, every skull in play gets jostled
  if P.gest.quake and P.frame % 6 == 0 then
    for _, sk in ipairs(P.skulls) do
      if sk.state == "fall" and sk.launched then
        sk.vx = sk.vx + (math.random() - 0.5) * 1.6
        sk.vy = sk.vy - math.random() * 0.8
      end
    end
  end

  -- the caves let the next skull go
  P.drop_t = P.drop_t + dt
  if P.drop_t >= P.drop_secs() then
    local held
    for _, sk in ipairs(P.skulls) do
      if sk.state == "hold" and (not held or sk.id < held.id) then held = sk end
    end
    if held then release(held); P.drop_t = 0 else P.drop_t = P.drop_secs() end
  end

  for _, sk in ipairs(list) do
    if sk.state == "fall" then fall(sk); if sk.state == "fall" and sk.launched then meddle(sk) end
    elseif sk.state == "chute" then in_chute(sk)
    elseif sk.state == "ride" then ride(sk) end
  end
end

-- drop TIME, 0-1 -> 0.25 s ... 10 s (same feel as the harp)
function P.drop_secs() return 0.25 * (40 ^ p("pk_drop")) end

-- ---------- start / stop / reset ----------
function P.reset()
  P.skulls = {}
  P.bite_flash = {}
  P.last_bite = nil
  P.drop_t = 0
  maw.state, maw.hits, maw.t, maw.twitch, maw.sk = "shut", 0, 0, 0, nil
  for _, imp in ipairs(IMPS) do
    imp.state, imp.x, imp.y, imp.swat, imp.cool, imp.out_t = "park", imp.home_x, imp.home_y, 0, 0, 0
    imp.flip = imp.home_x > 32
  end
end

function P.start()
  P.reset()
  local n = math.min(p("pk_start"), p("pk_skulls"))
  for _ = 1, n do
    P.id = P.id + 1
    local sk = { id = P.id, bite = fresh_bite(), state = "hold" }
    clean(sk)
    P.skulls[#P.skulls + 1] = sk
  end
  P.drop_t = P.drop_secs() * 0.7
end

-- ---------- drawing ----------
local bg = nil

local function draw_bg()
  FB.clear()
  local px = FB.px
  -- side walls: jagged rock
  for y = 7, 111 do
    local wl = 2 + math.floor(2 * math.abs(((y * 0.13) % 2) - 1)) + ((y % 11 == 3) and 1 or 0)
    local wr = 2 + math.floor(2 * math.abs(((y * 0.11 + 0.5) % 2) - 1)) + ((y % 9 == 5) and 1 or 0)
    for x = 0, wl - 1 do px(x, y, (x == wl - 1) and 3 or 2) end
    for x = 64 - wr, 63 do px(x, y, (x == 64 - wr) and 3 or 2) end
  end
  -- the rock ceiling
  for x = 0, 63 do
    local bot = 19 + math.floor(1.5 * math.sin(x * 0.7)) + ((x % 7 == 2) and 1 or 0)
    for y = 7, bot do
      local n = (x * 7 + y * 13) % 11
      px(x, y, (n == 0) and 3 or ((n < 5) and 1 or 2))
    end
    px(x, bot, 5)
  end
  for _, x in ipairs({ 3, 16, 31, 33, 47, 61 }) do
    local h = 2 + (x % 3)
    for k = 0, h - 1 do px(x, 21 + k, (k < h - 1) and 4 or 6) end
  end
  -- cave mouths: dark arches with a rocky rim
  for _, cx in ipairs(CAVES) do
    for y = 11, 21 do
      local half = (y > 13) and 3 or ((y > 11) and 2 or 1)
      for x = cx - half, cx + half do px(x, y, 0) end
    end
    FB.hline(cx - 4, cx + 4, 22, 0)
    px(cx, 10, 9); px(cx - 1, 10, 8); px(cx + 1, 10, 8); px(cx - 2, 11, 8); px(cx + 2, 11, 8)
    for y = 12, 13 do px(cx - 3, y, 8); px(cx + 3, y, 8) end
    for y = 14, 21 do px(cx - 4, y, 7); px(cx + 4, y, 7) end
  end
  -- the aiming imps' ledges
  FB.hline(3, 12, 37, 10); FB.hline(3, 12, 38, 5)
  FB.hline(51, 60, 37, 10); FB.hline(51, 60, 38, 5)
  -- the fire's ledge
  FB.hline(FIRE.x0, FIRE.x1, FIRE.y + 3, 9); FB.hline(FIRE.x0, FIRE.x1, FIRE.y + 4, 4)
  -- the parking ledges
  FB.hline(3, 11, 109, 10); FB.hline(3, 11, 110, 4)
  FB.hline(52, 60, 109, 10); FB.hline(52, 60, 110, 4)
  -- the rock mound the maw sits in
  for x = MAW.x - 8, MAW.x + 8 do
    local h = math.floor(3 * (1 - ((x - MAW.x) / 8.5) ^ 2))
    for y = MAW.base - h, MAW.base do px(x, y, ((x + y) % 3 ~= 0) and 3 or 5) end
    px(x, MAW.base - h, 6)
  end
  -- the pits: floor line, bone dividers with spikes on top
  for x = 0, 63 do px(x, PIT_TOP, 6) end
  for _, d in ipairs(DIV) do
    for y = PIT_TOP, 127 do
      for x = d - 1, d + 1 do px(x, y, (x == d) and 9 or 3) end
    end
    px(d, PIT_TOP - 1, 14); px(d - 1, PIT_TOP, 9); px(d + 1, PIT_TOP, 9)
  end
  FB.hline(0, 63, 6, 3)
  bg = FB.save()
end

local function sigil(b)
  local k = 0.42
  local v = (b.flash > 0) and 15 or 11
  if b.flash > 0 then
    for _, s in ipairs(b.segs) do
      for _, o in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
        FB.line(b.x + math.floor(s[1] * k + 0.5) + o[1], b.y + math.floor(s[2] * k + 0.5) + o[2],
          b.x + math.floor(s[3] * k + 0.5) + o[1], b.y + math.floor(s[4] * k + 0.5) + o[2], 3)
      end
    end
  end
  for _, s in ipairs(b.segs) do
    FB.line(b.x + math.floor(s[1] * k + 0.5), b.y + math.floor(s[2] * k + 0.5),
      b.x + math.floor(s[3] * k + 0.5), b.y + math.floor(s[4] * k + 0.5), v)
  end
  for _, n in ipairs(b.nodes) do FB.px(b.x + math.floor(n[1] * k + 0.5), b.y + math.floor(n[2] * k + 0.5), 15) end
end

local function draw_wheel()
  local k, c, s = 0.72, math.cos(WHEEL.ang), math.sin(WHEEL.ang)
  local v = (WHEEL.flash > 0) and 15 or 12
  for _, sg in ipairs(BUER) do
    local ax, ay = sg[1] * c - sg[2] * s, sg[1] * s + sg[2] * c
    local bx, by = sg[3] * c - sg[4] * s, sg[3] * s + sg[4] * c
    FB.line(WHEEL.x + math.floor(ax * k + 0.5), WHEEL.y + math.floor(ay * k + 0.5),
      WHEEL.x + math.floor(bx * k + 0.5), WHEEL.y + math.floor(by * k + 0.5), v)
  end
  FB.px(WHEEL.x, WHEEL.y, 15)
end

local function draw_fire()
  for x = FIRE.x0 + 1, FIRE.x1 - 1 do
    local h = 2 + ((x * 5 + P.frame // 3) % 4)
    if P.fire_flash > 0 then h = h + 2 end
    if P.gest.hellfire then h = h + 1 end
    for k = 0, h - 1 do
      FB.px(x, FIRE.y + 2 - k, (k == h - 1) and 6 or ((k == 0) and 14 or 10))
    end
  end
end

local function draw_maw()
  local ox, oy = MAW.x - 7, MAW.base - 16
  local tw = (maw.twitch > 0) and (((maw.twitch // 2) % 2 == 0) and 1 or -1) or 0
  if maw.state == "open" or maw.state == "yawn" then
    local y0 = MAW.base - 14
    if maw.state == "yawn" and maw.t < 0.15 then
      FB.outline(MAW_SHUT, ox, oy + 2); FB.draw(MAW_SHUT, ox, oy + 2)    -- jaws parting
    else
      FB.outline(MAW_OPEN, ox, y0); FB.draw(MAW_OPEN, ox, y0)
      -- a faint glow deep in the throat, pulsing: come on in
      local g = 4 + ((P.frame // 5) % 3)
      FB.px(MAW.x, MAW.base - 5, g); FB.px(MAW.x, MAW.base - 6, g - 2)
    end
  else
    FB.outline(MAW_SHUT, ox + tw, oy); FB.draw(MAW_SHUT, ox + tw, oy)
    local zv = (maw.state == "chew" and (P.frame // 3) % 2 == 0) and 12 or 15
    for i = 1, #ZIG - 1 do
      local a, b = ZIG[i], ZIG[i + 1]
      FB.line(ox + tw + a[1] + 1, oy + a[2], ox + tw + b[1] + 1, oy + b[2], 6)
      FB.line(ox + tw + a[1], oy + a[2], ox + tw + b[1], oy + b[2], zv)
    end
    -- how close it is to opening: little eyes light up along the mound
    if maw.state == "shut" then
      local need = math.min(p("pk_maw_hits"), 6)
      local x0 = MAW.x - (need - 1)
      for i = 1, need do
        FB.px(x0 + (i - 1) * 2, MAW.base + 2, (i <= maw.hits) and 14 or 3)
      end
    end
  end
end

local function draw_aimers()
  for i, ch in ipairs(CHUTE) do
    local ix = (i == 1) and 4 or 54
    FB.outline(IMP, ix, 28, i == 2); FB.draw(IMP, ix, 28, i == 2)
    local dx, dy = P.aim_dir(ch)
    local hx, hy = ch.hx, ch.hy
    -- his arm on the chute
    local ax = (i == 1) and (ix + 5) or ix
    FB.line(ax, 32, math.floor(hx + dx * 4 + 0.5), math.floor(hy + dy * 4 + 0.5), 9)
    -- the bone chute along the aim
    local ex, ey = hx + dx * CHUTE_LEN, hy + dy * CHUTE_LEN
    FB.line(hx, hy, math.floor(ex + 0.5), math.floor(ey + 0.5), 12)
    FB.px(math.floor(ex + 0.5), math.floor(ey + 0.5), 14)
    FB.px(hx, hy - 1, 8)
    -- dotted aim line
    for k = 1, 5 do
      FB.max(math.floor(ex + dx * k * 2.5 + 0.5), math.floor(ey + dy * k * 2.5 + 0.5), (k < 4) and 6 or 3)
    end
  end
end

local function draw_meddlers()
  for _, imp in ipairs(IMPS) do
    local bob = (imp.state ~= "park" and (P.frame // 5) % 2 == 0) and 1 or 0
    local x, y = math.floor(imp.x + 0.5), math.floor(imp.y + 0.5) - bob
    FB.outline(IMP, x, y, imp.flip); FB.draw(IMP, x, y, imp.flip)
    if imp.swat > 0 then
      local hx = imp.flip and (x - 1) or (x + 6)
      local d = imp.flip and -1 or 1
      FB.line(hx, y + 3, hx + d * 3, y - 1, 12); FB.px(hx + d * 4, y - 2, 15)
    end
  end
end

local function draw_bites()
  -- the 16 bites: little skulls set into the top of the rock
  for b = 1, S.N do
    local x = (b - 1) * 4
    local v = 2 + math.floor((S.heights[b] or 0) * 4)
    if P.has_bite(b) then v = 10 end
    if (P.bite_flash[b] or 0) > 0 then v = 15 end
    FB.px(x + 1, 7, v); FB.px(x, 8, v); FB.px(x + 1, 8, v); FB.px(x + 2, 8, v)
    FB.px(x, 9, v); FB.px(x + 2, 9, v); FB.px(x + 1, 9, math.max(1, v - 6))
  end
end

local function draw_lava()
  for i = 1, 5 do
    local x0, x1 = DIV[i] + 2, DIV[i + 1] - 2
    local glow = P.pit_glow[i]
    for x = x0, x1 do
      local top = LAVA + ((((x + i + P.frame // 6) % 3) == 0) and 1 or 0)
      for y = top, 126 do
        local v = (y == top) and 13 or ((y < top + 2) and 8 or 5)
        if (x * 5 + y * 3 + P.frame // 4) % 17 == 0 and y > top + 1 then v = 10 end
        if glow > 0 and y <= top + 1 then v = 15 end
        FB.px(x, y, v)
      end
    end
    -- bubbles rising now and then
    local bx = x0 + ((P.frame // 7 + i * 3) % math.max(1, x1 - x0))
    if (P.frame // 7 + i) % 4 == 0 then FB.px(bx, LAVA - 2, 10) end
  end
end

local function draw_hud()
  local left
  if P.msg_t > 0 and P.msg then left = P.msg
  elseif S.loading then left = "LOADING"
  elseif not P.running then left = "II PACHINKO"
  else left = "PACHINKO" end
  -- the HUD sits over the top row of bites: keep it short and on a black band
  FB.text(left, 1, 0, 15)
  FB.text(string.format("%02d", P.count()), 56, 0, 12)
  FB.draw(MINI, 51, 1)
end

local function scorch_lv(sk)
  if sk.doomed then return function(v) return math.max(1, v // 3) end end
  if sk.scorch > 0 then return function(v) return math.max(2, v - sk.scorch * 3) end end
end

function P.draw()
  if not bg then draw_bg() end
  FB.load(bg)
  -- caves: something's eyes in the dark, a flash when one lets a skull go
  for i, cx in ipairs(CAVES) do
    if P.blink[i] == 0 then FB.px(cx - 1, 15, 11); FB.px(cx + 1, 15, 11) end
    if P.cave_flash[i] > 0 then FB.px(cx, 18, 9); FB.px(cx - 1, 19, 6); FB.px(cx + 1, 19, 6) end
  end
  draw_bites()
  for _, pin in ipairs(PINS) do
    FB.px(pin.x, pin.y, (pin.flash > 0) and 15 or 14); FB.px(pin.x, pin.y + 1, 8)
  end
  for _, b in ipairs(BUMPERS) do sigil(b) end
  draw_wheel()
  draw_fire()
  draw_maw()
  draw_lava()
  draw_aimers()
  draw_meddlers()
  for _, sk in ipairs(P.skulls) do
    local st = sk.state
    if st == "fall" or st == "chute" or st == "ride" then
      FB.outline(SKULL, sk.x, sk.y)
      FB.draw(SKULL, sk.x, sk.y, false, scorch_lv(sk))
    elseif st == "sink" then
      -- going under: deeper and dimmer as its loop fades away
      local f = util.clamp(sk.sink_t / math.max(0.1, p("pk_sink")), 0, 1)
      local y0 = math.floor(LAVA - 5 + f * 7)
      local x0 = math.floor(sk.x)
      FB.draw(SKULL, x0, y0, false, function(v, i, j)
        if y0 + j >= LAVA + 1 then return nil end
        return math.max(1, math.floor(v * (1 - f * 0.8)))
      end)
      if (P.frame // 6) % 3 == 0 then FB.px(x0 + 2, LAVA - 3 - (P.frame // 3) % 3, 9) end
    elseif st == "chew" and maw.state == "snap" then
      FB.draw(SKULL, sk.x, sk.y + 2, false, function(v, i, j) if j > 3 then return nil end return v // 2 + 1 end)
    end
  end
  draw_hud()
end

return P
