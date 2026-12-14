-- pandemoNOIZium :: BONEYARD (v1.1, map area 2: THE DEAD LANDS)
--
-- A stubby ball cannon (bottom left) fires skulls up off the top of the screen; they rain
-- down on the aim marker (spread scatters them round it). What a skull hits decides its sound:
--   ground     the bite, plain, and a puff of dirt; the skull hops on
--   headstone  the stone rings (pitched by its size) and the skull bounces off
--   undead     the bite an octave down, growling, smeared into a long groan; the undead crumbles to
--              bones that fade away, and a new one wanders in from off screen later
--   the hand   a hand up out of a grave catches it. The skull sits in it and shakes harder and harder
--              (crush time), then blows to pieces, and the hand goes back down. Meanwhile the
--              GRAVEYARD QUAKE: the yard shakes and the sound stutters in time (1/8 -> 1/16 -> 1/32,
--              in the engine's master). PARAMS > quake off = none of that, just the skull.
-- PARAMS > sound: "ringing", or "sample + effects" = no strings: what a skull hits changes the sample itself.
-- Imps drag graves to new spots (grid: press a grave, then where it goes; norns: K1+K3 moves
-- a grave to the aim marker).
-- The scenery that never moves comes from lib/art.lua (made from the approved mock-ups).

local FB = include("lib/fb")
local ART = include("lib/art")
local S
local loader_tick

local B = {}

function B.init(fb, snd) FB = fb; S = snd end

local function p(id) return params:get(id) end

-- ---------- the yard ----------
local FLOOR = 123                       -- the ground strip along the bottom (a bouncing skull's last stop)
local FX0, FX1 = 5, 58                  -- aim range, left / right
local FY0, FY1 = 12, 114                -- aim range, far / near (right up to the top: SPIKE)
local HORIZON = 42                      -- aimed above this there's no ground to land on: the skull just tumbles on down
B.FX0, B.FX1, B.FY0, B.FY1 = FX0, FX1, FY0, FY1
local G = 0.13                          -- gravity, px per frame per frame
local PIT_X, PIT_Y = 52, 112            -- the skull pit (where the grave-moving imp comes from)
local LOADER_X, LOADER_Y = 30, 115      -- the loader imp

-- ---------- sprites ----------
local SKULL = FB.sprite({ ".cfc.", "cfffc", "cffca", "f0c0a", "cfffa", ".a5a.", ".a.a." })
local IMP = FB.sprite({ "9...9.", ".aaa..", "af2aa.", ".a0a..", "..aaa.", ".aaaa.", ".a.a8.", ".a..a.", "a8..a8" })
local IMP2 = FB.sprite({ "9...9.", ".aaa..", "af2aa.", ".a0a..", "..aaa.", ".aaaa.", ".a.a8.", ".a.a..", ".a8a8." })
local MINI = FB.sprite({ ".c.", "ccc", "c0c", ".c." })
local ZOMBIE = {
  FB.sprite({ "..666...", ".69996..", ".9c999..", ".99999..", "..9a9...", "99977...", "..7777..", "9997577.",
    "..7757..", "..7777..", "..7..7..", ".77..7..", ".7...77." }),
  FB.sprite({ "..666...", ".69996..", ".9c999..", ".99999..", "..9a9...", "99977...", "..7777..", "9997577.",
    "..7757..", "..7777..", "...77...", "..7.7...", "..77.7.." }),
}
local HAND = FB.sprite({ "9.a.a..", "9.a.a.a", "9aaaa.a", ".99aaaa", "..999a.", "...99..", "...98..", "...98.." })
local STUTTER = { 0.5, 0.25, 0.125 }     -- beats per repeat in each third of the crush (1/8, 1/16, 1/32)

-- the ten headstones: all of them can be moved. One is the obelisk (bell): it tolls like a bell. The
-- three little ones at the back (far) ring high
B.STONES = {}
local function make_stones()
  B.STONES = {}
  for i, a in ipairs(ART.stones) do
    local sp = FB.sprite(a.rows)
    local solid = {}
    for _, pt in ipairs(sp.pts) do
      if pt[2] + a.dy <= -2 then solid[pt[2] * sp.w + pt[1]] = true end   -- the headstone, not its mound
    end
    B.STONES[i] = { id = i, x = a.x, yb = a.yb, home_x = a.x, home_yb = a.yb, dx = a.dx, dy = a.dy,
      sp = sp, w = sp.w, h = sp.h, bell = a.bell, far = a.far, flash = 0, ring = 0, solid = solid }
  end
end
make_stones()

-- v1.1 (SPIKE): the picked headstone gets a solid white outline that follows its shape, black outside it
local function edge(cells)
  local out = {}
  for k in pairs(cells) do
    local cx, cy = (k + 8) % 64 - 8, (k + 8) // 64
    for i = -1, 1 do for j = -1, 1 do
      local n = (cy + j) * 64 + cx + i
      if not cells[n] then out[n] = true end
    end end
  end
  return out
end
local function outline_of(st)
  if st.line then return st.line end
  local cells = {}
  for k in pairs(st.solid) do cells[(k // st.w) * 64 + k % st.w] = true end
  local white = edge(cells)
  for k in pairs(white) do cells[k] = true end
  st.line = {}
  for v, set in pairs({ [0] = edge(cells), [15] = white }) do
    for k in pairs(set) do st.line[#st.line + 1] = { (k + 8) % 64 - 8, (k + 8) // 64, v } end
  end
  return st.line
end

-- the stone's box on screen (the headstone, not its mound)
local function stone_box(st)
  local x0, y0 = st.x + st.dx, st.yb + st.dy
  return x0, y0, x0 + st.w - 1, st.yb
end
local function stone_at(x, y, pad)
  pad = pad or 0
  for i = #B.STONES, 1, -1 do
    local st = B.STONES[i]
    local x0, y0, x1, y1 = stone_box(st)
    if x >= x0 - pad and x <= x1 + pad and y >= y0 - pad and y <= y1 + pad then return st end
  end
end
B.stone_at = stone_at

-- ---------- v1.1: SPIKE's barrel, turned to the aim ----------
-- the barrel is drawn as SPIKE drew it at 45 degrees and turned round the ball: aim left = steep,
-- aim right = leaning over. The skulls leave in a straight line along it, off the top and down on the
-- marker, so it only leans as far as that needs (about 68-80 degrees: the steep poses).
-- SPIKE: this is THE cannon. Don't redraw it.
local PIVOT_X, PIVOT_Y = 7, 114.5
local BASE_ANG, ANG_MIN, ANG_MAX = 45, 30, 80
local BARREL_SRC = {}
for _, b in ipairs(ART.barrel) do BARREL_SRC[b[2] * 64 + b[1]] = b[3] end
local function turn(dx, dy, d)         -- turn a screen offset counterclockwise by d degrees
  local r = math.rad(d)
  local c, sn = math.cos(r), math.sin(r)
  return dx * c + dy * sn, -dx * sn + dy * c
end
local BARRELS = {}
for a = ANG_MIN, ANG_MAX, 5 do
  local d = a - BASE_ANG
  local pts = {}
  for y = 94, 122 do
    for x = 0, 24 do
      local sx, sy = turn(x + 0.5 - PIVOT_X, y + 0.5 - PIVOT_Y, -d)
      local v = BARREL_SRC[math.floor(sy + PIVOT_Y) * 64 + math.floor(sx + PIVOT_X)]
      if v then pts[#pts + 1] = { x, y, v } end
    end
  end
  local mx, my = turn(11.5 - PIVOT_X, 109.5 - PIVOT_Y, d)
  BARRELS[#BARRELS + 1] = { pts = pts, mx = mx + PIVOT_X, my = my + PIVOT_Y, ang = a }
end
B.ang = 55
function B.aim_ang()
  local ax = FX0 + p("by_aim_x") * (FX1 - FX0)
  return util.clamp(math.deg(math.atan(PIVOT_Y + 9, math.max(0, ax - PIVOT_X))), ANG_MIN, ANG_MAX)
end
local function barrel()
  local i = math.floor((B.ang - ANG_MIN) / 5 + 0.5) + 1
  return BARRELS[util.clamp(i, 1, #BARRELS)]
end

-- ---------- v1.1: what skulls bounce off ----------
-- built-in scenery (from the mock-up): 2 tree, 4 cannon; plus the
-- headstones (wherever the imps have put them)
local SOLID = {}
do
  local i = 0
  for ch in ART.solid:gmatch("%x") do
    i = i + 1
    local t = tonumber(ch, 16)
    SOLID[i] = t
  end
end
local function solid_at(x, y)
  x, y = math.floor(x), math.floor(y)
  if x < 0 or x > 63 or y < 0 or y > 127 then return nil end
  for i = #B.STONES, 1, -1 do
    local st = B.STONES[i]
    local lx, ly = x - math.floor(st.x + st.dx + 0.5), y - math.floor(st.yb + st.dy + 0.5)
    if lx >= 0 and lx < st.w and ly >= 0 and ly < st.h and st.solid[ly * st.w + lx] then return "stone", st end
  end
  local t = SOLID[y * 64 + x + 1]
  if t and t > 0 then return t end
  return nil
end
B.solid_at = solid_at

-- ---------- state ----------
B.skulls = {}
B.running = true
B.frame = 0
B.id = 0
B.fire_t = 0
B.bite_flash = {}
B.last_bite = nil
B.msg, B.msg_t = nil, 0
B.gest = {}
B.recoil = 0
B.bits = {}                -- pieces of a skull that blew up: { x, y, vx, vy, life, pts }
B.puffs = {}               -- dirt / smoke / dust specks: { x, y, vx, vy, life, lv }
-- the loader imp: throws a skull into the cannon after every shot, then turns round, fetches the
-- next one out of the pit and turns back holding it (v1.1, SPIKE: no more skull snapping back)
B.loader = { phase = "ready", t = 0, dur = 1 }
B.UNDEAD = { {}, {} }
B.hand = { state = "down", t = 0, wait = 10 }
B.quake = { on = false, stage = 0, beat = -1 }
B.worker = { state = "home", x = PIT_X, y = PIT_Y - 8 }
B.pick = nil               -- a grave picked on the grid, waiting for where it should go

function B.say(s, frames) B.msg, B.msg_t = s, frames or 36 end

function B.count()
  local n = 0
  for _, sk in ipairs(B.skulls) do if not sk.doomed then n = n + 1 end end
  return n
end

local function remove(sk)
  for i, s in ipairs(B.skulls) do if s == sk then table.remove(B.skulls, i) return end end
end

local function fresh_bite(except)
  local used, free = {}, {}
  for _, sk in ipairs(B.skulls) do used[sk.bite] = true end
  for b = 1, S.N do if not used[b] and b ~= except then free[#free + 1] = b end end
  if #free == 0 then for b = 1, S.N do if b ~= except then free[#free + 1] = b end end end
  return free[math.random(#free)]
end

-- ---------- sound ----------
local function pan_of(x) return util.clamp((x - 32) / 28, -1, 1) end

local function no_strings() return p("by_sound") == 2 end   -- sample + effects

local function flash(sk, n)
  B.bite_flash[sk.bite] = n or 6
  B.last_bite = sk.bite
end

-- ---------- adding / taking away ----------
function B.add(bite)
  if not S.ready then B.say("LOADING") return false end
  if B.count() >= p("by_skulls") then B.say("FULL") return false end
  B.id = B.id + 1
  B.skulls[#B.skulls + 1] = { id = B.id, bite = bite, state = "pit" }
  return true
end

function B.add_random() return B.add(fresh_bite()) end

local function doom(sk)
  if sk.doomed then return end
  sk.doomed = true
  if sk.state == "pit" then remove(sk) end
end

function B.remove_one()
  local pick
  for _, sk in ipairs(B.skulls) do
    if not sk.doomed and (not pick or sk.id > pick.id) then pick = sk end
  end
  if not pick then B.say("NO SKULLS") return false end
  doom(pick)
  B.say("BEGONE")
  return true
end

function B.remove_bite(b)
  local any = false
  for _, sk in ipairs(B.skulls) do
    if sk.bite == b and not sk.doomed then doom(sk); any = true end
  end
  if any then B.say("BEGONE") end
  return any
end

function B.has_bite(b)
  for _, sk in ipairs(B.skulls) do if sk.bite == b and not sk.doomed then return true end end
  return false
end

function B.trim()
  local over = B.count() - p("by_skulls")
  for _ = 1, over do B.remove_one() end
end

-- a skull is done (landed and faded, or crushed): back to the pit, or gone for good if doomed
local function recycle(sk, crushed)
  if sk.doomed then remove(sk) return end
  if crushed or p("reborn") == 1 then sk.bite = fresh_bite(sk.bite) end
  sk.state = "pit"
end

-- ---------- aim ----------
function B.aim_xy()
  return FX0 + p("by_aim_x") * (FX1 - FX0), FY0 + p("by_aim_y") * (FY1 - FY0)
end

-- a screen point -> the aim params
function B.aim_at(x, y)
  params:set("by_aim_x", util.clamp((x - FX0) / (FX1 - FX0), 0, 1))
  params:set("by_aim_y", util.clamp((y - FY0) / (FY1 - FY0), 0, 1))
end

-- ---------- specks ----------
local function puff(x, y, n, lv, up)
  for _ = 1, n do
    B.puffs[#B.puffs + 1] = { x = x + (math.random() - 0.5) * 4, y = y, vx = (math.random() - 0.5) * 0.8,
      vy = -(math.random() * (up or 0.8) + 0.2), life = 8 + math.random(10), lv = lv or 6 }
  end
  while #B.puffs > 60 do table.remove(B.puffs, 1) end
end

-- is an undead or the hand standing at this spot?
function B.on_target(x, y)
  local h = B.hand
  if (h.state == "rise" or h.state == "reach") and math.abs(x - h.x - 3) <= 7 and y >= h.base - 12 and y <= h.base + 4 then return true end
  for _, u in ipairs(B.UNDEAD) do
    if u.state == "walk" and math.abs(x - u.x - 4) <= 7 and y >= u.y and y <= u.y + 17 then return true end
  end
  return false
end

-- ---------- the cannon ----------
function B.fire()
  local sk
  for _, s in ipairs(B.skulls) do
    if s.state == "pit" and not s.doomed and (not sk or s.id < sk.id) then sk = s end
  end
  if not sk then return false end
  local ax, ay = B.aim_xy()
  local sp = p("by_spread")
  sk.tx = util.clamp(ax + (math.random() * 2 - 1) * sp * 16, 2, 61)
  sk.ty = util.clamp(ay + (math.random() * 2 - 1) * sp * 12, FY0 - 2, 118)
  local br = barrel()
  sk.state = "up"
  sk.x, sk.y = br.mx - 2.5, br.my - 3.5
  -- a fast straight line out of the barrel and off the top above the aim marker, then down from there
  -- (the spread only drifts it on the way down). aim left = straight up and straight back down
  sk.vy = -9
  sk.vx = (ax - br.mx) / ((sk.y + 9) / 9)
  sk.bounces, sk.age, sk.cool, sk.ghost, sk.low, sk.stall = 0, 0, 0, false, nil, 0
  sk.hops, sk.last, sk.same = 0, nil, 0
  sk.clear = B.on_target(sk.tx, sk.ty)
  sk.mild = math.random() < 0.75               -- once it's tumbling, it passes the undead by (or they'd never last)
  B.recoil = 5
  B.loader.phase, B.loader.t = "throw", 0
  B.loader.dur = util.clamp(B.cycle_secs() * 0.85, 0.45, 1.6)
  puff(br.mx, br.my, 4, 7, 0.6)
  S.click(sk.bite, 0.6, -0.7)                  -- the cannon's thump: a tick off the skull's own bite
  return true
end

-- free: fire every by_rate (turn up = faster). timed: the main script's clock calls B.on_step().
function B.fire_secs() return 4 * (0.05 ^ p("by_rate")) end
B.DIVS = { "1", "1/2", "1/4", "1/8", "1/16" }
local DIV_BEATS = { 4, 2, 1, 0.5, 0.25 }
function B.step_beats() return DIV_BEATS[p("by_div")] or 1 end
function B.cycle_secs()
  if p("by_mode") == 2 then return B.step_beats() * clock.get_beat_sec() end
  return B.fire_secs()
end
local function may_fire() return B.running and (B.hand.state ~= "crush" or p("by_keep") == 2) end
function B.on_step()
  if p("by_mode") == 2 and may_fire() then B.fire() end
end

-- ---------- the undead ----------
local function undead_enter(u)
  u.state = "enter"
  u.dir = (math.random() < 0.5) and 1 or -1
  u.x = (u.dir > 0) and -9 or 64
  u.y = 56 + math.random(0, 44)
  u.t, u.dodge = 0, nil
end

local function undead_start(u, i)
  u.state = "walk"
  u.dir = (i == 1) and 1 or -1
  u.x = (i == 1) and 16 or 44
  u.y = (i == 1) and 86 or 62
  u.t, u.dodge = 0, nil
end

-- a headstone right in front of his feet (same depth). further back or nearer, he walks past it
local function in_the_way(u, x)
  local feet = u.y + 12
  for _, st in ipairs(B.STONES) do
    local x0, _, x1 = stone_box(st)
    if x + 7 >= x0 and x <= x1 and math.abs(feet - st.yb) < 4 then return st end
  end
end

local UY0, UY1 = 50, 104
local function undead_tick(u, dt)
  u.t = u.t + dt
  if u.state == "walk" or u.state == "enter" then
    local nx = u.x + u.dir * 0.12
    -- a headstone: shuffle round it (behind or in front, whichever is nearer), never turn back
    -- and forth against it (SPIKE: they got stuck)
    local st = in_the_way(u, nx)
    if st then
      if not u.dodge then u.dodge = (u.y + 12 >= st.yb) and 1 or -1 end
      u.y = u.y + u.dodge * 0.12
      if u.y <= UY0 then u.y, u.dodge = UY0, 1 elseif u.y >= UY1 then u.y, u.dodge = UY1, -1 end
    else
      u.dodge = nil
      u.x = nx
    end
    if u.state == "enter" and u.x >= 1 and u.x <= 55 then u.state = "walk" end
    if u.state == "walk" then
      if u.x < 1 then u.dir = 1 elseif u.x > 55 then u.dir = -1 end
      if not st then
        if math.random() < 0.002 then u.dir = -u.dir end
        if math.random() < 0.004 then u.y = util.clamp(u.y + ((math.random() < 0.5) and -1 or 1), UY0, UY1) end
      end
    end
  elseif u.state == "crumble" then
    if u.t >= 2.6 then u.state, u.t = "gone", 0 end
  elseif u.state == "gone" then
    if u.t >= p("by_respawn") then undead_enter(u) end
  end
end

local function undead_hit(u, sk)
  u.state, u.t = "crumble", 0
  u.px, u.py = math.floor(u.x), math.floor(u.y + 12)
  -- v1.1 (SPIKE: more of an effect): the sample an octave down, growling and distorted (chew lowers it
  -- too: -5 semitones here is about -12 in all), smeared into a groan while the undead crumbles (3 s)
  local pan = pan_of(u.x + 4)
  S.loop(sk.bite, { semi = -5, hold = 0.5, fade = 2.5, sink = 0.7, chew = 0.7, pan = pan, amp = 1 })
  S.grind(sk.bite, { semi = -12, time = 3, smear = 0.9, pan = pan, amp = 0.7 })
  flash(sk, 10)
  puff(u.x + 4, u.y + 8, 7, 5, 1.2)
end

-- ---------- the hand ----------
local HAND_MEAN = { nil, 45, 20, 8 }     -- by_hand: never, rare, sometimes, often (seconds, roughly)
local function hand_wait()
  local m = HAND_MEAN[p("by_hand")]
  if not m then return math.huge end
  return m * (0.5 + math.random())
end

-- where the hand comes up for a grave: beside it (right, then left), else in front of it.
-- never in front of the tree, never on another headstone
local SCENERY = { { 0, 18, 5, 64 }, { 0, 102, 20, 124 }, { 40, 106, 63, 124 } }
local function clear(x, base, me)
  local x0, y0, x1, y1 = x - 1, base - 17, x + 8, base + 1
  if x0 < 0 or x1 > 63 then return false end
  for _, r in ipairs(SCENERY) do
    if x1 >= r[1] and x0 <= r[3] and y1 >= r[2] and y0 <= r[4] then return false end
  end
  for _, st in ipairs(B.STONES) do
    if st ~= me then
      local a0, b0, a1, b1 = stone_box(st)
      if x1 >= a0 and x0 <= a1 and y1 >= b0 and y0 <= b1 then return false end
    end
  end
  return true
end
local function hand_spot(st)
  local x0, _, x1 = stone_box(st)
  local tries = { { x1 + 2, st.yb + 3 }, { x0 - 9, st.yb + 3 }, { math.floor((x0 + x1) / 2) - 3, st.yb + 11 } }
  for _, t in ipairs(tries) do if clear(t[1], t[2], st) then return t[1], t[2] end end
  return util.clamp(tries[3][1], 1, 56), tries[3][2]
end

function B.call_hand()
  local h = B.hand
  if h.state ~= "down" then return false end      -- (no popups for the hand: SPIKE, v1.2 cleanup)
  local can = {}                                -- not a grave an imp is moving, nor one at the very back
  for _, g in ipairs(B.STONES) do if g ~= B.worker.stone and g.yb >= 50 then can[#can + 1] = g end end
  if #can == 0 then return false end
  local st = can[math.random(#can)]
  h.stone = st
  h.x, h.base = hand_spot(st)
  h.state, h.t = "rise", 0
  puff(h.x + 3, h.base, 5, 4, 0.6)
  return true
end

local function quake_set(stage)
  local q = B.quake
  if stage == q.stage then return end
  q.stage = stage
  q.beat = -1
end

local function quake_stop()
  local q = B.quake
  if q.on then S.quake(0) end
  q.on, q.stage, q.beat = false, 0, -1
end
B.quake_stop = quake_stop                      -- (the quake param switched off mid-quake)

B.CRUSH = { "1 beat", "2 beats", "1 bar", "2 bars", "4 bars" }
local CRUSH_BEATS = { 1, 2, 4, 8, 16 }
function B.crush_secs() return CRUSH_BEATS[p("by_crush")] * clock.get_beat_sec() end

local function hand_catch(sk)
  local h = B.hand
  h.state, h.t, h.sk = "crush", 0, sk
  h.dur = B.crush_secs()
  sk.state = "held"
  S.loop(sk.bite, { hold = h.dur * 0.85, fade = h.dur * 0.15 + 0.05, chew = 0.7, pan = pan_of(h.x), amp = 0.9 })
  flash(sk, 12)
  if p("by_stutter") == 2 then
    B.quake.on = true
    quake_set(1)
  end
end

-- the skull blows up: its own picture, in 2 x 2 pieces
local function explode(sk)
  local h = B.hand
  local x, y = h.x + 1, h.base - 13
  local by = {}
  for _, pt in ipairs(SKULL.pts) do
    local ci, cj = pt[1] // 2, pt[2] // 2
    local b = by[cj * 4 + ci]
    if not b then
      b = { x = x + ci * 2, y = y + cj * 2, vx = (ci - 1) * 0.9 + (math.random() - 0.5) * 1.4,
        vy = (cj - 1.5) * 0.5 - 1.1 - math.random() * 0.9, life = 20 + math.random(12), pts = {} }
      by[cj * 4 + ci] = b
      B.bits[#B.bits + 1] = b
    end
    if pt[3] > 0 then b.pts[#b.pts + 1] = { pt[1] - ci * 2, pt[2] - cj * 2, pt[3] } end
  end
  puff(x + 2, y + 3, 8, 9, 1.4)
  S.bite(sk.bite, { pan = pan_of(h.x), bits = 7 })
  flash(sk, 12)
end

local function hand_tick(dt)
  local h = B.hand
  h.t = h.t + dt
  if h.state == "down" then
    if h.t >= h.wait then h.t = 0; h.wait = hand_wait(); if B.running and HAND_MEAN[p("by_hand")] then B.call_hand() end end
  elseif h.state == "rise" then
    if h.t >= 0.6 then h.state, h.t = "reach", 0 end
  elseif h.state == "reach" then
    if h.t >= 7 then h.state, h.t = "sink", 0 end
  elseif h.state == "crush" then
    local f = h.t / math.max(0.1, h.dur)
    if B.quake.on then quake_set((f < 0.34) and 1 or ((f < 0.67) and 2 or 3)) end
    if f >= 1 then
      quake_stop()
      explode(h.sk)
      recycle(h.sk, true)
      h.sk = nil
      h.state, h.t = "sink", 0
    end
  elseif h.state == "sink" then
    if h.t >= 0.8 then h.state, h.t, h.stone = "down", 0, nil; h.wait = hand_wait() end
  end
end

-- ---------- the grave-moving imp ----------
-- v1.4 (SPIKE): a headstone standing behind the tree (its base above the tree's foot) can go anywhere
-- round the branches but never on them: they'd be drawn over it and skulls would hardly reach it
local TREE_FOOT = 65
local function on_tree(st, x, yb)
  if yb > TREE_FOOT then return false end                      -- in front of the tree: drawn over it, fine
  local x0, y0 = x + st.dx, yb + st.dy
  for _, pt in ipairs(st.sp.pts) do
    local px, py = x0 + pt[1], y0 + pt[2]
    if px >= 0 and px <= 63 and py >= 0 and py <= 127 and SOLID[py * 64 + px + 1] == 2 then return true end
  end
  return false
end
B.on_tree = on_tree
local function spot_ok(st, x, yb)
  if x < 1 - st.dx or x > 62 - st.w - st.dx or yb < 33 or yb > 108 then return false end
  if x + st.dx < 20 and yb > 98 then return false end           -- keep clear of the cannon
  return not on_tree(st, x, yb)
end
-- the nearest spot to (tx, tyb) that's clear of the branches
local function off_tree(st, tx, tyb)
  if spot_ok(st, tx, tyb) then return tx, tyb end
  local best, bx, by
  for dy = -16, 16 do
    for dx = -8, 40 do
      local d = dx * dx + dy * dy - (dx > 0 and 0.5 or 0)        -- a tie goes to the right, away from the trunk
      if (not best or d < best) and spot_ok(st, tx + dx, tyb + dy) then best, bx, by = d, tx + dx, tyb + dy end
    end
  end
  if best then return bx, by end
  return tx, tyb
end

function B.move(st, tx, tyb)
  local w = B.worker
  if w.state ~= "home" then B.say("IMP BUSY") return false end
  if B.hand.state ~= "down" and B.hand.stone == st then return false end
  tx = util.clamp(math.floor(tx - st.w / 2 - st.dx), 1 - st.dx, 62 - st.w - st.dx)
  tyb = util.clamp(math.floor(tyb), 33, 108)
  if tx + st.dx < 20 and tyb > 98 then tyb = 98 end            -- keep clear of the cannon
  tx, tyb = off_tree(st, tx, tyb)
  w.stone, w.tx, w.tyb = st, tx, tyb
  w.state = "go"
  B.say("MOVE IT")
  return true
end

-- K1+K3: a grave (the one nearest the marker that isn't already there) goes to the aim marker
function B.move_to_aim()
  local ax, ay = B.aim_xy()
  local best, bd
  for _, st in ipairs(B.STONES) do
    local d = (st.x - ax) ^ 2 + (st.yb - ay) ^ 2
    if d > 36 and (not bd or d < bd) then best, bd = st, d end
  end
  if best then return B.move(best, ax, ay) end
  return false
end

local function toward(w, x, y, sp)
  local dx, dy = x - w.x, y - w.y
  local d = math.sqrt(dx * dx + dy * dy)
  if d <= sp then w.x, w.y = x, y return true end
  w.x, w.y = w.x + dx / d * sp, w.y + dy / d * sp
  if math.abs(dx) > 0.3 then w.flip = dx < 0 end
  return false
end

local function worker_tick()
  local w = B.worker
  if w.state == "home" then return end
  local st = w.stone
  if w.state == "go" then
    -- to the stone's side (the side away from where it's going: he pushes)
    local side = (w.tx >= st.x) and (st.x + st.dx - 6) or (st.x + st.dx + st.w)
    if toward(w, side, st.yb - 9, 0.7) then w.state = "drag"; w.off = w.x - st.x end
  elseif w.state == "drag" then
    local sx, sy = st.x, st.yb
    local dx, dy = w.tx - sx, w.tyb - sy
    local d = math.sqrt(dx * dx + dy * dy)
    if d <= 0.35 then
      st.x, st.yb = w.tx, w.tyb
      w.state = "back"
      st.flash = 6
      puff(st.x + st.dx + st.w / 2, st.yb, 4, 4, 0.4)
    else
      st.x, st.yb = sx + dx / d * 0.35, sy + dy / d * 0.35
      w.x, w.y = st.x + w.off, st.yb - 9
      if B.frame % 6 == 0 then puff(st.x + st.dx + st.w / 2, st.yb + 1, 1, 3, 0.2) end
    end
  elseif w.state == "back" then
    if toward(w, PIT_X, PIT_Y - 8, 0.8) then w.state, w.stone = "home", nil end
  end
end

-- ---------- skulls in flight ----------
-- v1.1 (SPIKE, after Electroplankton): skulls come down on the aim marker, and bounce off every
-- headstone on the way. The ground bounces them too: the bite plays, the skull hops
-- up and tumbles on down the screen, off whatever else it meets, to the ground strip along the
-- bottom, where it hops once or twice more before it's gone. Every bounce sounds.
-- PARAMS > bounce: how springy all of it is (0 = the ground stops a skull dead).
local PROBES = { { 0, -3 }, { 0, 3.5 }, { -2, 0 }, { 2, 0 }, { -1.5, -2.5 }, { 1.5, -2.5 }, { -1.5, 2.5 }, { 1.5, 2.5 } }

-- falling onto the marker, a skull meets the tree and every headstone it passes, unless it's going to
-- land behind it (the screen is a slanted view: things higher up are further back). Headstones standing
-- at the very back only count if it's landing back there. Once it has bounced it meets everything.
-- A shot aimed right at an undead or the hand (sk.clear) drops past all of it, so you can still pick
-- them off.
local function in_path(k, o, ty, clear)
  if not ty then return true end
  if clear then return false end
  if k == "stone" then return ty >= o.yb - 5 and (o.yb >= 45 or ty <= 45) end
  return k == 2 or ty >= 98                                  -- the tree always; the cannon if it's landing there
end

local function collide(sk, ty)
  local cx, cy = sk.x + 2.5, sk.y + 3.5
  local nx, ny, kind, obj = 0, 0, nil, nil
  for _, pr in ipairs(PROBES) do
    local k, o = solid_at(cx + pr[1], cy + pr[2])
    -- no rattling: after two hits in a row on one thing it drops past it
    if k and (not in_path(k, o, ty, sk.clear) or (sk.same >= 2 and (o or k) == sk.last)) then k = nil end
    if k then
      nx, ny = nx - pr[1], ny - pr[2]
      if not kind or k == "stone" then kind, obj = k, o end
    end
  end
  if not kind then return nil end
  return nx, ny, kind, obj
end

-- the ground: the bite and a puff of dirt. then it hops on (toward the nearest headstone more often
-- than not), or it's done
local function ground(sk, lx, ly)
  local b = p("by_bounce")
  S.bite(sk.bite, { pan = pan_of(lx), amp = 0.75 ^ sk.hops })
  flash(sk, 6)
  puff(lx, ly, 6, 5, 0.9)
  sk.x, sk.y = lx - 2.5, ly - 6.5
  if sk.ghost or sk.hops >= math.floor(b * 4 + 0.5) then
    sk.state, sk.rest = "rest", 0
    return
  end
  sk.vy = -(1.5 + 2 * b) * 0.85 ^ sk.hops
  local best, bd
  for _, st in ipairs(B.STONES) do
    local d = st.x + st.dx + st.w / 2 - lx
    if st.yb > ly - 14 and math.abs(d) > 3 and (not bd or math.abs(d) < math.abs(bd)) then best, bd = st, d end
  end
  local dir = (math.random() < 0.5) and 1 or -1
  if best and math.random() < 0.6 then dir = (bd > 0) and 1 or -1 end
  sk.vx = dir * (0.4 + math.random() * 0.9)
  sk.state = "bounce"
  sk.hops, sk.last, sk.same, sk.low, sk.stall = sk.hops + 1, nil, 0, nil, 0
end

local function hit_sound(sk, kind, obj, imp)
  local amp = util.clamp(0.45 + imp * 0.15, 0.45, 1)
  local pan = pan_of(sk.x + 2)
  if kind == "stone" then obj.flash, obj.ring = 8, 8 end
  if no_strings() and kind ~= 2 then                         -- the sample itself, changed (dur: let a slowed one play out)
    local o = { pan = pan, amp = amp, dur = 8 }
    if kind == "stone" then                              -- by size; the obelisk low and slow, the little far ones an octave up
      o.semi = obj.bell and -12 or (obj.far and 12 or util.clamp((13.5 - obj.h) * 4, -9, 9))
    else o.bits = 5 end                                      -- the cannon: crunchy
    S.bite(sk.bite, o)
  elseif kind == "stone" then                               -- big stones ring low; the obelisk is a deep bell
    if obj.bell then S.string(sk.bite, { freq = 82, blend = 0.75, ring = 3, pan = pan, amp = amp })
    elseif obj.far then S.string(sk.bite, { freq = 1400, blend = 0.7, ring = 1, pan = pan, amp = amp * 0.8 })
    else S.string(sk.bite, { freq = 900 * (12 / obj.h) ^ 1.4, blend = 0.7, ring = 1.8, pan = pan, amp = amp }) end
  elseif kind == 2 then                                      -- the dead tree: a dry knock
    S.bite(sk.bite, { dur = 0.07, semi = 5, bits = 9, pan = pan, amp = amp })
  else                                                       -- the cannon: a clang
    S.string(sk.bite, { freq = 520, blend = 0.85, ring = 0.7, pan = pan, amp = amp })
  end
  flash(sk, 6)
  for _ = 1, 3 do
    B.puffs[#B.puffs + 1] = { x = sk.x + 2.5 + (math.random() - 0.5) * 5, y = sk.y + 3.5 + (math.random() - 0.5) * 5,
      vx = 0, vy = 0, life = 3, lv = 13 }
  end
end

local function ricochet(sk, nx, ny, kind, obj)
  local l = math.sqrt(nx * nx + ny * ny)
  if l < 0.01 then nx, ny = -sk.vx, -sk.vy; l = math.sqrt(nx * nx + ny * ny) end
  if l < 0.01 then nx, ny, l = 0, -1, 1 end
  nx, ny = nx / l, ny / l
  local b = p("by_bounce")
  local ty = (sk.state == "down") and sk.ty or nil
  for _ = 1, 6 do                                            -- out of the thing it hit
    sk.x, sk.y = sk.x + nx, sk.y + ny
    if not collide(sk, ty) then break end
  end
  local vn = sk.vx * nx + sk.vy * ny
  if vn < 0 then
    local k = 1.45 + 0.45 * b
    sk.vx, sk.vy = sk.vx - k * vn * nx, sk.vy - k * vn * ny
  end
  sk.vx = sk.vx + (math.random() - 0.5) * 0.6
  -- a proper hop off the top of things, but never too high; always rolling off one way or the other
  if ny < -0.5 then sk.vy = math.min(sk.vy, -(0.6 + 1.6 * b)) end
  sk.vy = math.max(sk.vy, -(1.8 + 1.7 * b))
  if math.abs(sk.vx) < 0.7 then sk.vx = (nx ~= 0 and nx > 0 or (nx == 0 and math.random() < 0.5)) and 0.9 or -0.9 end
  sk.state = "bounce"
  sk.bounces = (sk.bounces or 0) + 1
  local what = obj or kind
  if what == sk.last then sk.same = sk.same + 1 else sk.last, sk.same = what, 1 end
  if -vn > 0.6 and (sk.cool or 0) <= 0 then hit_sound(sk, kind, obj, -vn); sk.cool = 4 end
end

-- the hand and the undead: things a skull can hit on its way down
local function live_hit(sk)
  local cx, cy = sk.x + 2.5, sk.y + 3.5
  local h = B.hand
  if h.state == "reach" and cx >= h.x - 2 and cx <= h.x + 8 and cy >= h.base - 10 and cy <= h.base then
    hand_catch(sk)
    return true
  end
  if sk.mild and sk.state == "bounce" then return false end
  for _, u in ipairs(B.UNDEAD) do
    if u.state == "walk" and cx >= u.x - 1 and cx <= u.x + 8 and cy >= u.y and cy <= u.y + 13 then
      undead_hit(u, sk)
      sk.state = "bounce"
      sk.vx, sk.vy = (cx < u.x + 4) and -1 or 1, -2
      return true
    end
  end
  return false
end

local function fly(sk, dt)
  if sk.state == "up" then
    sk.x, sk.y = sk.x + sk.vx, sk.y + sk.vy
    if sk.y < -9 then
      sk.state = "down"
      sk.y, sk.vy = -9, 1.2
      local drop = math.max(4, sk.ty - 6 + 9)                -- frames to the marker, and how far across
      local t = (-sk.vy + math.sqrt(sk.vy * sk.vy + 2 * G * drop)) / G
      sk.vx = (sk.tx - 2.5 - sk.x) / t
    end
    return
  end
  if sk.cool > 0 then sk.cool = sk.cool - 1 end
  sk.age = sk.age + dt
  if sk.age > 12 then                                       -- lost somehow: crumbles away
    puff(sk.x + 2.5, sk.y + 4, 4, 4, 0.5)
    recycle(sk)
    return
  end
  -- bounced enough (the bounce param), or getting nowhere: it slips through everything and drops
  if sk.state == "bounce" then
    if not sk.low or sk.y > sk.low + 0.5 then sk.low, sk.stall = sk.y, 0 else sk.stall = (sk.stall or 0) + dt end
    if sk.stall > 3 or sk.bounces >= math.floor(1.5 + p("by_bounce") * 10) then sk.ghost = true end
  end
  sk.vy = sk.vy + G
  local n = math.max(1, math.ceil(math.sqrt(sk.vx * sk.vx + sk.vy * sk.vy) / 1.2))
  for _ = 1, n do
    sk.x, sk.y = sk.x + sk.vx / n, sk.y + sk.vy / n
    if sk.state == "bounce" then
      if sk.x < 0 then sk.x, sk.vx = 0, math.abs(sk.vx) * 0.7
      elseif sk.x > 59 then sk.x, sk.vx = 59, -math.abs(sk.vx) * 0.7 end
      if sk.y + 6 >= FLOOR and sk.vy > 0 then ground(sk, sk.x + 2.5, FLOOR) return end
    elseif sk.y + 6 >= sk.ty then
      if sk.ty >= HORIZON then ground(sk, sk.tx, sk.ty) return end
      sk.state = "bounce"                                    -- aimed up in the sky: it tumbles on down
    end
    if live_hit(sk) then return end
    if not sk.ghost then
      local nx, ny, kind, obj = collide(sk, (sk.state == "down") and sk.ty or nil)
      if kind then ricochet(sk, nx, ny, kind, obj) break end
    end
  end
end

-- ---------- the loader imp ----------
local LOAD = { throw = 0.3, turn = 0.1, dig = 0.4, back = 0.2 }
local function pit_has()
  for _, sk in ipairs(B.skulls) do if sk.state == "pit" and not sk.doomed then return true end end
  return false
end
loader_tick = function(dt)
  local L = B.loader
  L.t = L.t + dt
  local f = LOAD[L.phase]
  if f and L.t >= f * L.dur then
    L.t = 0
    if L.phase == "throw" then L.phase = "turn"
    elseif L.phase == "turn" then L.phase = pit_has() and "dig" or "wait"
    elseif L.phase == "dig" then L.phase = "back"
    elseif L.phase == "back" then L.phase = "ready" end
  elseif L.phase == "wait" and pit_has() then
    L.phase, L.t = "dig", 0
  end
end

-- ---------- per frame ----------
function B.tick(dt)
  B.frame = B.frame + 1
  if B.msg_t > 0 then B.msg_t = B.msg_t - 1 end
  for b, v in pairs(B.bite_flash) do if v > 0 then B.bite_flash[b] = v - 1 end end
  if B.recoil > 0 then B.recoil = B.recoil - 1 end
  B.ang = B.ang + (B.aim_ang() - B.ang) * 0.2               -- the barrel swings to the aim
  for _, st in ipairs(B.STONES) do
    if st.flash > 0 then st.flash = st.flash - 1 end
    if st.ring > 0 then st.ring = st.ring - 1 end
  end
  for i = #B.puffs, 1, -1 do
    local q = B.puffs[i]
    q.x, q.y, q.vy, q.life = q.x + q.vx, q.y + q.vy, q.vy + 0.05, q.life - 1
    if q.life <= 0 then table.remove(B.puffs, i) end
  end

  for i = #B.bits, 1, -1 do
    local q = B.bits[i]
    q.x, q.y, q.vy, q.life = q.x + q.vx, q.y + q.vy, q.vy + 0.14, q.life - 1
    if q.life <= 0 then table.remove(B.bits, i) end
  end

  -- the crush finishes (and the quake stops) even while stopped
  hand_tick(dt)
  local q = B.quake
  if q.on then
    -- a fresh slice every beat and at every new stage, so new sounds get through
    local beat = math.floor(clock.get_beats())
    if beat ~= q.beat then
      q.beat = beat
      S.quake(STUTTER[q.stage] * clock.get_beat_sec())
    end
  end

  local list = {}
  for i, sk in ipairs(B.skulls) do list[i] = sk end
  for _, sk in ipairs(list) do
    if sk.state == "rest" then
      sk.rest = sk.rest + dt
      if sk.rest >= 0.7 then recycle(sk) end
    end
  end
  if not B.running then return end

  for i, u in ipairs(B.UNDEAD) do undead_tick(u, dt) end
  worker_tick()
  loader_tick(dt)

  if p("by_mode") == 1 and may_fire() then
    B.fire_t = B.fire_t + dt
    if B.fire_t >= B.fire_secs() then
      if B.fire() then B.fire_t = 0 else B.fire_t = B.fire_secs() end
    end
  end
  for _, sk in ipairs(list) do
    if sk.state == "up" or sk.state == "down" or sk.state == "bounce" then fly(sk, dt) end
  end
end

-- ---------- start / stop / reset ----------
function B.reset()
  quake_stop()
  B.skulls = {}
  B.bite_flash = {}
  B.last_bite = nil
  B.fire_t = 0
  B.puffs, B.bits = {}, {}
  B.recoil = 0
  B.loader = { phase = "ready", t = 0, dur = 1 }
  B.ang = B.aim_ang()
  B.pick = nil
  make_stones()
  B.hand = { state = "down", t = 0, wait = 10 }
  B.worker = { state = "home", x = PIT_X, y = PIT_Y - 8 }
  for i, u in ipairs(B.UNDEAD) do undead_start(u, i) end
end

function B.start()
  B.reset()
  B.hand.wait = hand_wait() * 0.6
  local n = math.min(p("by_start"), p("by_skulls"))
  for _ = 1, n do
    B.id = B.id + 1
    B.skulls[#B.skulls + 1] = { id = B.id, bite = fresh_bite(), state = "pit" }
  end
  B.fire_t = B.fire_secs() * 0.6
end

-- ---------- drawing ----------
local bg = nil
local bones_rows = { { 0, -3, 4, -4 }, { 3, -2, 7, -1 }, { -1, -1, 2, -1 }, { 5, -5, 7, -7 } }

local function draw_stone(st, jig)
  local x0, y0 = math.floor(st.x + st.dx + 0.5) + (jig or 0), math.floor(st.yb + st.dy + 0.5)
  local lv = nil
  if st.flash > 0 then lv = function(v) return (v == 0) and 0 or math.min(15, v + 4) end end
  FB.draw(st.sp, x0, y0, false, lv)
  if st.ring > 0 then             -- ringing: little sound marks either side
    local my = y0 + 3
    local k = (st.ring // 3) % 2
    FB.px(x0 - 2 - k, my, 6); FB.px(x0 - 2 - k, my + 2, 6)
    FB.px(x0 + st.w + 1 + k, my, 6); FB.px(x0 + st.w + 1 + k, my + 2, 6)
  end
end

-- picked on the grid, or being moved: outlined until the imp has put it down
local function draw_picked()
  local w = B.worker
  for _, st in ipairs({ B.pick or false, (w.state == "go" or w.state == "drag") and w.stone or false }) do
    if st then
      local x0, y0 = math.floor(st.x + st.dx + 0.5), math.floor(st.yb + st.dy + 0.5)
      for _, c in ipairs(outline_of(st)) do if y0 + c[2] > 6 then FB.px(x0 + c[1], y0 + c[2], c[3]) end end
    end
  end
end

local function draw_undead(u)
  if u.state == "walk" or u.state == "enter" then
    local sp = ZOMBIE[((B.frame // 14) % 2) + 1]
    local x = math.floor(u.x + 0.5)
    local y = math.floor(u.y + 0.5)
    FB.outline(sp, x, y, u.dir > 0)
    FB.draw(sp, x, y, u.dir > 0)
  elseif u.state == "crumble" then
    local f = util.clamp((u.t - 1.2) / 1.4, 0, 1)          -- holds, then fades away
    local function lv(v) return math.max(1, math.floor(v * (1 - f * 0.85))) end
    if f >= 1 then return end
    for _, b in ipairs(bones_rows) do
      FB.line(u.px + b[1], u.py + b[2], u.px + b[3], u.py + b[4], lv(9))
      FB.px(u.px + b[1] - 1, u.py + b[2], lv(11)); FB.px(u.px + b[3] + 1, u.py + b[4], lv(11))
    end
    FB.hline(u.px + 1, u.px + 6, u.py, lv(6)); FB.hline(u.px, u.px + 7, u.py + 1, lv(4))
    FB.draw(SKULL, u.px + 1, u.py - 10, false, function(v) return lv(math.max(1, v - 5)) end)
  end
end

local function draw_hand()
  local h = B.hand
  if h.state == "down" then return end
  local x, base = math.floor(h.x), h.base
  local function clip(y0) return function(v, i, j) if y0 + j > base then return nil end return v end end
  if h.state == "rise" or h.state == "reach" then
    local f = (h.state == "rise") and util.clamp(h.t / 0.6, 0, 1) or 1
    local y0 = math.floor(base - 8 * f + 0.5)
    local wig = (h.state == "reach" and (B.frame // 10) % 4 == 0) and 1 or 0     -- fingers twitching
    FB.outline(HAND, x + wig, y0)
    FB.draw(HAND, x + wig, y0, false, clip(y0))
  elseif h.state == "crush" then                            -- the same hand, held still; the skull shakes in it
    local y0 = base - 8
    FB.outline(HAND, x, y0)
    FB.draw(HAND, x, y0, false, clip(y0))
    local f = util.clamp(h.t / math.max(0.1, h.dur), 0, 1)
    local amp = (f < 0.6) and 1 or 2
    local jx = (B.frame % 2 == 0) and amp or -amp
    local jy = (f > 0.3 and (B.frame // 2) % 2 == 0) and -1 or 0
    if f < 0.3 and B.frame % 4 < 2 then jx = 0 end
    FB.outline(SKULL, x + 1 + jx, y0 - 5 + jy)
    FB.draw(SKULL, x + 1 + jx, y0 - 5 + jy)
  elseif h.state == "sink" then
    local y0 = math.floor(base - 8 + 9 * util.clamp(h.t / 0.8, 0, 1))
    FB.outline(HAND, x, y0)
    FB.draw(HAND, x, y0, false, clip(y0))
  end
  -- dirt broken open round the wrist
  for _, d in ipairs({ { 1, 0 }, { 2, 0 }, { 6, 0 }, { 7, 0 }, { 3, 1 }, { 4, 1 }, { 5, 1 }, { 0, 1 }, { 8, 1 } }) do
    FB.px(x + d[1], base + d[2], 4)
  end
end

local function draw_marker()
  local ax, ay = B.aim_xy()
  ax, ay = math.floor(ax + 0.5), math.floor(ay + 0.5)
  local h = B.hand                              -- not over the hand while it has a skull
  if h.state == "crush" and math.abs(ax - h.x - 3) <= 13 and ay >= h.base - 16 and ay <= h.base + 5 then return end
  local v = 12
  -- v1.2 cleanup (SPIKE: too wide, make it more square): 9 x 7 (was 11 x 5), same centre, same corners
  for _, d in ipairs({ { -4, -2 }, { -3, -2 }, { -4, -1 }, { 4, -2 }, { 3, -2 }, { 4, -1 }, { -4, 3 }, { -4, 4 }, { -3, 4 },
    { 4, 3 }, { 4, 4 }, { 3, 4 } }) do
    FB.px(ax + d[1], ay + d[2], v)
  end
end

local function draw_shadows()
  for _, sk in ipairs(B.skulls) do
    if sk.state == "down" and sk.ty >= HORIZON then
      local f = util.clamp((sk.y + 9) / math.max(1, sk.ty + 3), 0, 1)
      local x, y = math.floor(sk.tx + 0.5), math.floor(sk.ty + 0.5)
      local r = (f > 0.6) and 2 or 1
      FB.hline(x - r, x + r, y + 1, 2)
      if f > 0.3 then FB.hline(x - r + 1, x + r - 1, y + 2, 2) end
    end
  end
end

local function lerp(a, b, f) return a + (b - a) * f end

local function draw_cannon_life()
  -- the barrel, turned to the aim (kicks back a pixel when it fires)
  local br = barrel()
  local r = math.rad(br.ang)
  local kx, ky = 0, 0
  if B.recoil > 2 then kx, ky = -math.floor(math.cos(r) + 0.5), math.floor(math.sin(r) + 0.5) end
  for _, pt in ipairs(br.pts) do FB.px(pt[1] + kx, pt[2] + ky, pt[3]) end
  -- smoke out of the muzzle after a shot, drifting up along the barrel
  if B.recoil > 0 then
    local k = 5 - B.recoil
    local ux, uy = math.cos(r), -math.sin(r)
    for _, c in ipairs({ { 4, 0 }, { 6, -2 }, { 6, 2 } }) do
      local cx = math.floor(br.mx + ux * (c[1] + k) - uy * c[2] + 0.5)
      local cy = math.floor(br.my + uy * (c[1] + k) + ux * c[2] + 0.5)
      FB.px(cx, cy, 6); FB.px(cx - 1, cy, 6); FB.px(cx + 1, cy, 6); FB.px(cx, cy - 1, 10); FB.px(cx, cy + 1, 6)
    end
    FB.px(br.mx, br.my, 15)
  end
  -- fizzing fuse
  if (B.frame // 3) % 2 == 0 then FB.px(2, 107, 15) else FB.px(1, 106, 11) end
  -- the loader imp: throw into the muzzle, turn to the pit, dig one out, turn back with it
  local L = B.loader
  local f = util.clamp(L.t / math.max(0.05, (({ throw = 0.3, turn = 0.1, dig = 0.4, back = 0.2 })[L.phase] or 1) * L.dur), 0, 1)
  local facing_pit = (L.phase == "turn" or L.phase == "dig" or L.phase == "wait")
  local crouch = (L.phase == "dig" and f < 0.5) and 1 or 0
  local bob = ((B.frame // 12) % 2 == 0) and 0 or 1
  local iy = LOADER_Y - bob + crouch
  FB.outline(IMP, LOADER_X, iy, not facing_pit)
  FB.draw(IMP, LOADER_X, iy, not facing_pit)
  local HX, HY = LOADER_X - 6, LOADER_Y - 6            -- his hands, facing the cannon
  local PX, PY = LOADER_X + 6, LOADER_Y - 6            -- his hands, facing the pit
  if L.phase == "throw" then
    -- up and over, into the muzzle
    local tx, ty = br.mx - 2.5, br.my - 4
    local sx = lerp(HX, tx, f)
    local sy = lerp(HY, ty, f) - math.sin(f * math.pi) * 9
    if f < 0.92 then FB.outline(SKULL, sx, sy); FB.draw(SKULL, sx, sy) end
  elseif L.phase == "dig" and f >= 0.4 then
    -- a skull comes up out of the pit into his hands
    local g = (f - 0.4) / 0.6
    local sx = lerp(44, PX, g)
    local sy = lerp(112, PY, g) - math.sin(g * math.pi) * 4
    FB.outline(SKULL, sx, sy); FB.draw(SKULL, sx, sy)
  elseif L.phase == "back" then
    FB.outline(SKULL, (f < 0.5) and PX or HX, HY - bob); FB.draw(SKULL, (f < 0.5) and PX or HX, HY - bob)
  elseif L.phase == "ready" and pit_has() then
    FB.outline(SKULL, HX, HY - bob); FB.draw(SKULL, HX, HY - bob)
  end
end

local function draw_hud()
  local left
  if B.msg_t > 0 and B.msg then left = B.msg
  elseif S.loading then left = "LOADING"
  elseif not B.running then left = "II BONEYARD"
  else left = "BONEYARD" end
  FB.text(left, 1, 0, 15)
  FB.text(string.format("%02d", B.count()), 56, 0, 12)
  FB.draw(MINI, 51, 1)
  FB.hline(0, 63, 6, 3)
end

-- the field, everything that moves
local function draw_field()
  local q = B.quake
  local rock = q.on and q.stage > 0
  -- headstones and undead, back to front (the undead walk behind and in front of the stones)
  local order = {}
  for i, st in ipairs(B.STONES) do order[i] = { y = st.yb, st = st, k = i } end
  for i, u in ipairs(B.UNDEAD) do order[#order + 1] = { y = (u.y or 0) + 12, u = u, k = 10 + i } end
  table.sort(order, function(a, b) if a.y ~= b.y then return a.y < b.y end return a.k < b.k end)
  draw_shadows()
  for _, o in ipairs(order) do
    if o.u then draw_undead(o.u)
    else
      local jig = 0
      if rock then jig = (((B.frame // 2) + o.k) % 2 == 0) and 1 or -1 end
      draw_stone(o.st, jig)
    end
  end
  if q.on and q.stage >= 2 then                       -- dust shaken off the headstones
    for _ = 1, q.stage * 2 do
      local st = B.STONES[math.random(#B.STONES)]
      local x0, y0, x1 = stone_box(st)
      FB.px(math.floor(x0) + math.random(-1, math.floor(x1 - x0) + 1), math.floor(y0) + math.random(-2, 6), math.random(3, 5))
    end
  end
  draw_picked()
  draw_marker()
  local w = B.worker
  if w.state ~= "home" then
    local sp = ((B.frame // 6) % 2 == 0) and IMP or IMP2
    FB.outline(sp, w.x, w.y, w.flip)
    FB.draw(sp, w.x, w.y, w.flip)
  end
  draw_hand()
  for _, sk in ipairs(B.skulls) do
    local st = sk.state
    if (st == "up" or st == "down" or st == "bounce") and sk.y > 1 then     -- (hidden under the HUD)
      FB.outline(SKULL, sk.x, sk.y)
      FB.draw(SKULL, sk.x, sk.y, false, sk.doomed and function(v) return math.max(1, v // 3) end or nil)
      if st == "down" and sk.vy > 2.5 then FB.px(sk.x + 1, sk.y - 3, 4); FB.px(sk.x + 3, sk.y - 5, 3) end
    elseif st == "rest" then
      local f = util.clamp(sk.rest / 0.7, 0, 1)
      FB.draw(SKULL, sk.x, sk.y, false, function(v) return math.max(1, math.floor(v * (1 - f * 0.8))) end)
    end
  end
  for _, b in ipairs(B.bits) do
    local dim = (b.life < 10) and 5 or 0
    for _, pt in ipairs(b.pts) do FB.px(math.floor(b.x) + pt[1], math.floor(b.y) + pt[2], math.max(2, pt[3] - dim)) end
  end
  for _, pf in ipairs(B.puffs) do FB.px(math.floor(pf.x), math.floor(pf.y), pf.lv) end
  draw_cannon_life()
end

function B.draw()
  if not bg then bg = ART.picture(ART.boneyard) end
  local q = B.quake
  FB.load(bg)
  draw_field()
  if q.on then
    -- the jolt: the whole yard (not the HUD) shifts
    local dx = ((B.frame // 2) % 2 == 0) and 1 or -1
    if q.stage == 3 then dx = dx * 2 end
    local dy = (q.stage >= 2 and (B.frame // 3) % 2 == 0) and 1 or 0
    FB.shift(dx, dy, 7)
  end
  draw_hud()
end

return B
