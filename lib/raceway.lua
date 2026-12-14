-- pandemoNOIZium :: RACEWAY (v1.2, map area 2: THE DEAD LANDS)
--
-- Seen from above. The road scrolls down the screen, so the three imp cars drive up it. The road is
-- a loop: one lap = PARAMS > lap length (1-16 bars). Skulls lie on the road (8 lanes, like the grid's
-- 8 columns) and come round every lap; a car that runs one over crunches it = the sound:
--   CRUSHER   (heavy, bone plow)            crushes it (bitcrushed, a little lower)
--   COFFIN    (a toe-pincher, foot first)   chops it into a stutter
--   CAULDRON  (a pot on wheels)             bends its pitch up or down
-- Skulls WEAR DOWN: every crunch cracks one more and the next crunch is quieter
-- (skull life 4 = 100 / 75 / 50 / 25 %), then it crumbles to dust.
-- Stereo: the road is the stereo field. A crunch plays where it happens, left to right.
-- The imps steer themselves (PARAMS > imp steering = how restless); you can pick a car and nudge it.
-- v1.2 round 2 (SPIKE): the cars overtake each other now and then, and sometimes one drives
-- AGGRESSIVELY (PARAMS > aggression): it surges forward and rams another car, which gets shoved aside.
-- Random obstacles: a TAR POOL slows a car and smears its crunches for a while; a CRACK bumps it and
-- its crunches skip backwards for a moment.
-- free: the road runs at PARAMS > road speed. on the clock: the road is locked to the tempo,
-- one bar = 64 px, and every crunch lands on a 1/16. Then there's a start line (once a lap) and a
-- bar marker every bar.

local FB = include("lib/fb")
local S

local R = {}

function R.init(fb, snd) FB = fb; S = snd end

local function p(id) return params:get(id) end

-- ---------- the road ----------
local TOP = 7                           -- below the HUD
local ROAD0, ROAD1 = 8, 55              -- the curbs
local LANE_X = {}                       -- lane centres (8 lanes of 6 px)
for i = 1, 8 do LANE_X[i] = 11.5 + (i - 1) * 6 end
R.LANE_X = LANE_X
local YREF = 110                        -- the screen row where the road's own position is
local BAR_PX = 64                       -- on the clock: one bar of road (16 px a beat, 4 a 1/16)
R.YREF, R.BAR_PX, R.TOP = YREF, BAR_PX, TOP

-- ---------- sprites (from the approved mock-up, racetrack_mockup.py v2) ----------
local SKULL = {                         -- seen from above, wearing down (racetrack_wear_strip.py v1)
  FB.sprite({ ".cfc.", "cfffc", "f0f0c", "cfffa", ".a5a." }),
  FB.sprite({ ".cf3.", "cff3c", "f0f0c", "cfffa", ".a5a." }),
  FB.sprite({ ".cf3.", "c3f3c", "f0f0c", "cf3fa", ".a5a." }),
  FB.sprite({ "..f3.", "c3f3c", "f030c", "c3f3a", ".a.a." }),
}
local WEAR_DIM = { 1, 0.85, 0.7, 0.5 }

R.CARS = {
  { name = "CRUSHER", sp = FB.sprite({ "e.e.e.e.e.e", "ddddddddddd", "...99999...", "..9666669..", "44966666944",
      "44966666944", ".96f...f69.", ".96.ccc.69.", ".96.ccc.69.", ".966...669.", "44966666944", "44966666944",
      "..9666669..", "...99999...", "...d...d...", "...9...9..." }), cx = 5, hw = 5, base = 16, lane = 2 },
  { name = "COFFIN", sp = FB.sprite({ "....bbbbb....", "....b666b....", ".44.b686b.44.", ".44.b686b.44.",
      ".44bb686bb44.", "...b66866b...", "...b66866b...", "...b66666b...", "..bb6f6f6bb..", "..b66ccc66b..",
      "..b66c0c66b..", ".bb6666666bb.", ".bb6666666bb.", "44b6666666b44", "44bb66666bb44", "44.b66666b.44",
      "...bbbbbbb...", "....d...d....", "....9...9...." }), cx = 6, hw = 6, base = 44, lane = 6 },
  { name = "CAULDRON", sp = FB.sprite({ "....00000.....", "..00bbbbb00...", ".00bb444bb00..", "55bb44444bb55.",
      "5bb44f4f44bb5.", "5b444ccc494b5.", "08444ccc44480.", "0844444444480.", "5889444444885.",
      "5588444498855.", "5508844488055.", "..008888800...", "....00000.....", "......d.......",
      "......9......." }), cx = 6, hw = 6, base = 0, lane = 4 },
}

-- the picked car's outline (like the picked graves in BONEYARD): white round its shape, black outside that
local function outline_of(sp)
  if sp.line then return sp.line end
  local cells = {}
  for _, pt in ipairs(sp.pts) do cells[pt[2] * 64 + pt[1]] = true end
  local function edge(set)
    local out = {}
    for k in pairs(set) do
      local cx, cy = (k + 8) % 64 - 8, (k + 8) // 64
      for i = -1, 1 do for j = -1, 1 do
        local n = (cy + j) * 64 + cx + i
        if not set[n] then out[n] = true end
      end end
    end
    return out
  end
  local white = edge(cells)
  for k in pairs(white) do cells[k] = true end
  sp.line = {}
  for v, set in pairs({ [0] = edge(cells), [15] = white }) do
    for k in pairs(set) do sp.line[#sp.line + 1] = { (k + 8) % 64 - 8, (k + 8) // 64, v } end
  end
  return sp.line
end

-- ---------- state ----------
R.running = true
R.skulls = {}             -- { id, bite, lane, w (where on the lap, px), hits, dust }
R.obst = {}               -- { kind = "tar" | "pothole" | "branch", w, x0, x1, h, until_d, fade, shape }
R.dist = 0                -- how far the road has run (px, never wraps)
R.frame = 0
R.id = 0
R.sel = 1                 -- the picked car
R.sel_t = 0               -- seconds the picked car stays outlined
R.bite_flash = {}
R.last_bite = nil
R.msg, R.msg_t = nil, 0
R.gest = {}
R.bits = {}               -- skull bits flying off a crunch
R.puffs = {}              -- dust
R.feed_t = {}             -- imps tossing in new skulls (PARAMS > new skulls), seconds to go
R.obst_t = 0
R.aggro_t = 0
R.rams = 0                -- how many times a car has rammed another (tests)
local SLOT_MAX = 56       -- how far up the road a car can get (its front, px above YREF)

function R.say(s, frames) R.msg, R.msg_t = s, frames or 36 end

function R.lap_px() return p("rw_lap") * BAR_PX end
-- v1.2 round 4 (SPIKE: long laps meant waiting ages for a skull to come round): SKULL REPEAT. A skull
-- comes round every 1 / 2 / 4 / 8 / 16 bars, or once a lap. It's counted on the road itself, not from the
-- start line, so it never breaks on odd laps (a 2-bar repeat over a 5-bar lap just drifts against the start
-- line). Skulls live on a loop this long; the lap (start line, obstacles) stays as it is.
R.REPEATS = { "1 bar", "2 bars", "4 bars", "8 bars", "16 bars", "every lap" }   -- (SPIKE: "ONCE A LAP" ran off the screen)
local REPEAT_BARS = { 1, 2, 4, 8, 16 }
function R.period()
  local b = REPEAT_BARS[p("rw_repeat")]
  return b and b * BAR_PX or R.lap_px()
end
local function timed() return p("rw_mode") == 2 end
function R.speed_px() return 10 + 110 * p("rw_speed") ^ 1.5 end      -- free: px a second

local function wrap(w) return w % R.period() end          -- a skull's place on its loop
local function snap(v) return math.floor(v / 4 + 0.5) * 4 end

function R.count()
  local n = 0
  for _, sk in ipairs(R.skulls) do if not sk.dust then n = n + 1 end end
  return n
end

local function fresh_bite(except)
  local used, free = {}, {}
  for _, sk in ipairs(R.skulls) do used[sk.bite] = true end
  for b = 1, S.N do if not used[b] and b ~= except then free[#free + 1] = b end end
  if #free == 0 then for b = 1, S.N do if b ~= except then free[#free + 1] = b end end end
  return free[math.random(#free)]
end

-- ---------- where things are on screen ----------
-- a point on the lap -> every screen row it shows at (a short lap can show up more than once)
local function rows_of(w, h, fn, L)
  L = L or R.lap_px()
  local d = (w - R.dist) % L
  local y = YREF - d
  while y > TOP - h do y = y - L end
  y = y + L
  while y < 128 do fn(math.floor(y + 0.5)); y = y + L end
end
R.rows_of = rows_of
-- where a skull shows (every repeat)
local function skull_rows(sk, h, fn) rows_of(sk.w, h, fn, R.period()) end
R.skull_rows = skull_rows

-- a screen row -> the point on the lap shown there
function R.w_at(y) return wrap(R.dist + YREF - y) end

local function car_y(c) return YREF - c.ahead end
function R.car_y(c) return math.floor(car_y(c) + 0.5) end

-- ---------- skulls ----------
-- add a skull with this bite: at a lane and a point on the lap, or (nil) just up the road, out of sight
local function put(bite, lane, w)
  R.id = R.id + 1
  R.skulls[#R.skulls + 1] = { id = R.id, bite = bite, lane = lane, w = wrap(snap(w)), hits = 0, last = {} }
end

function R.add(bite, lane, w)
  if not S.ready then R.say("LOADING") return false end
  if R.count() >= p("rw_skulls") then R.say("FULL") return false end
  lane = lane or math.random(8)
  if not w then w = R.dist + (YREF - TOP) + 6 + math.random(0, 12) end
  put(bite, lane, w)
  return true
end

function R.add_random() return R.add(fresh_bite()) end

local function remove(sk)
  for i, s in ipairs(R.skulls) do if s == sk then table.remove(R.skulls, i) return end end
end

function R.remove_one()
  local pick
  for _, sk in ipairs(R.skulls) do if not sk.dust and (not pick or sk.id > pick.id) then pick = sk end end
  if not pick then R.say("NO SKULLS") return false end
  remove(pick)
  R.say("BEGONE")
  return true
end

function R.remove_bite(b)
  local any = false
  for i = #R.skulls, 1, -1 do
    local sk = R.skulls[i]
    if sk.bite == b and not sk.dust then table.remove(R.skulls, i); any = true end
  end
  if any then R.say("BEGONE") end
  return any
end

function R.has_bite(b)
  for _, sk in ipairs(R.skulls) do if sk.bite == b and not sk.dust then return true end end
  return false
end

function R.trim()
  local over = R.count() - p("rw_skulls")
  for _ = 1, over do R.remove_one() end
end

-- the skull on screen near (x, y), if any
function R.skull_at(x, y, pad)
  pad = pad or 3
  local hit
  for _, sk in ipairs(R.skulls) do
    if not sk.dust and math.abs(LANE_X[sk.lane] - x) <= 3 + pad then
      skull_rows(sk, 3, function(sy) if math.abs(sy - y) <= 2 + pad then hit = sk end end)
    end
  end
  return hit
end

function R.remove(sk) remove(sk) end

-- the lap length changed: everything keeps its place on the lap (stretched or squeezed)
function R.relap(old_bars, new_bars)
  local k = new_bars / old_bars
  if not REPEAT_BARS[p("rw_repeat")] then                   -- once a lap: the skulls stretch with it
    for _, sk in ipairs(R.skulls) do sk.w = snap(sk.w * k) % (new_bars * BAR_PX) end
  end
  for _, o in ipairs(R.obst) do o.w = (o.w * k) % (new_bars * BAR_PX) end
end

-- the skull repeat changed: each skull keeps its place in the bar (folded into the shorter loop)
function R.rerepeat()
  for _, sk in ipairs(R.skulls) do sk.w = wrap(sk.w); sk.last = {} end
end

-- ---------- sound ----------
local function pan_of(x) return util.clamp((x - 32) / 23, -1, 1) * p("rw_width") end
local function flash(b, n) R.bite_flash[b] = n or 6; R.last_bite = b end

local function puff(x, y, n, lv, up)
  for _ = 1, n do
    R.puffs[#R.puffs + 1] = { x = x + (math.random() - 0.5) * 4, y = y, vx = (math.random() - 0.5) * 0.8,
      vy = -(math.random() * (up or 0.6) + 0.1), life = 6 + math.random(8), lv = lv or 5 }
  end
  while #R.puffs > 50 do table.remove(R.puffs, 1) end
end

-- a car runs a skull over
local function crunch(c, i, sk)
  local life = p("rw_life")
  local amp = 1 - sk.hits / life                     -- each crunch quieter: 100 / 75 / 50 / 25 % (life 4)
  local x = LANE_X[sk.lane]
  local pan = pan_of(x)
  local b = sk.bite
  local skip = c.bump > 0                             -- just hit a crack: it skips backwards
  if c.tar > 0 then                                   -- in the tar: smeared
    S.grind(b, { time = 2.2, smear = 1, pan = pan, amp = amp * 0.9 })
  elseif c.rattle > 0 then                            -- just bounced over a branch: rattled to bits
    S.stutter(b, { chop = 3, bits = 6, pan = pan, amp = amp, rev = skip }, 7)
  elseif i == 1 then                                  -- CRUSHER: crushed and a bit lower
    S.bite(b, { bits = 6, semi = skip and -8 or -3, pan = pan, amp = amp, rev = skip, chop = skip and 2 or 0 })
  elseif i == 2 then                                  -- COFFIN: chopped into a stutter
    S.stutter(b, { chop = skip and 2 or 1, pan = pan, amp = amp, rev = skip }, skip and 5 or 3)
  else                                                -- CAULDRON: bent up or down
    local bend = (math.random() < 0.5) and -(5 + math.random(7)) or (5 + math.random(7))
    S.bite(b, { semi = 0, semi_end = bend, glide = 0.25, pan = pan, amp = amp, rev = skip })
  end
  flash(b, 8)
  c.last_bite = b
  c.kick = 4
  sk.hits = sk.hits + 1
  -- bits off the front of the car
  local y = R.car_y(c)
  for _ = 1, 7 do
    R.bits[#R.bits + 1] = { x = x + (math.random() - 0.5) * 6, y = y - 1, vx = (math.random() - 0.5) * 1.6,
      vy = -(0.4 + math.random() * 1.2), life = 6 + math.random(6), lv = 7 + math.random(8) }
  end
  if sk.hits >= life then                             -- worn out: crumbles to dust
    sk.dust = 1
    puff(x, y, 6, 5, 0.5)
  end
end

-- ---------- cars meet things ----------
local function car_front(c, stepped)
  local a = c.ahead
  if stepped then a = snap(a) end
  return R.dist + a
end

-- which skulls lie between where the car's front was and where it is now
local function sweep(c, i, f0, f1)
  if f1 <= f0 then return end
  local L = R.period()
  local span = f1 - f0
  if span >= L then span = L - 0.001 end
  for _, sk in ipairs(R.skulls) do
    -- round 4 (SPIKE: a column of skulls, only the first one sounded): if the car is drawn over the skull,
    -- it crunches it (car half-width + the skull's 2 px). it was 1 px short, so a car drifting a little
    -- between lanes rolled over skulls without a sound
    if not sk.dust and math.abs(LANE_X[sk.lane] - c.x) <= c.hw + 2 then
      local d = (sk.w - f0) % L
      if d > 0 and d <= span and (not sk.last[i] or f1 - sk.last[i] > L * 0.5) then
        sk.last[i] = f1
        crunch(c, i, sk)
      end
    end
  end
end

local function meet_obstacles(c, f0, f1)
  if f1 <= f0 then return end
  local L = R.lap_px()
  for _, o in ipairs(R.obst) do
    if o.fade == nil and c.x + c.hw >= o.x0 and c.x - c.hw <= o.x1 then
      local d = (o.w - f0) % L
      if d > 0 and d <= f1 - f0 then
        local pan = pan_of(c.x)
        if o.kind == "tar" then
          -- round 6 (SPIKE: more intense): stuck longer, dragged further back, a heavier smear
          c.tar, c.lag = 4, math.max(c.lag, 20)
          if c.last_bite then S.grind(c.last_bite, { time = 2.4, smear = 1, pan = pan, amp = 0.75 }) end
          puff(c.x, R.car_y(c) + 4, 4, 2, 0.3)
        elseif o.kind == "branch" then                -- round 5 (SPIKE): bounces over it, rattles, snaps it
          c.rattle, c.kick = 2.2, 6
          c.lag = math.max(c.lag, 7)
          c.x = util.clamp(c.x + ((math.random() < 0.5) and -2 or 2), ROAD0 + 1 + c.hw, ROAD1 - 1 - c.hw)
          if c.last_bite then S.stutter(c.last_bite, { chop = 3, bits = 5, pan = pan, amp = 0.75 }, 7) end
          if not o.snap then o.snap = util.clamp(math.floor(c.x - o.x0 + 0.5), 3, o.x1 - o.x0 - 3) end
          local y = R.car_y(c)
          for _ = 1, 5 do
            R.bits[#R.bits + 1] = { x = c.x + (math.random() - 0.5) * 6, y = y, vx = (math.random() - 0.5) * 1.8,
              vy = -(0.3 + math.random() * 0.8), life = 4 + math.random(5), lv = 8 }
          end
        else                                          -- the pothole: drops in, bumps out, skips backwards
          c.bump, c.kick = 2.2, 6
          c.lag = math.max(c.lag, 6)
          c.x = util.clamp(c.x + ((math.random() < 0.5) and -6 or 6), ROAD0 + 1 + c.hw, ROAD1 - 1 - c.hw)
          c.tx = c.x
          if c.last_bite then                                -- a slam down into it, then it skips back out
            S.bite(c.last_bite, { semi = -12, bits = 4, dur = 0.08, pan = pan, amp = 0.8 })
            S.bite(c.last_bite, { rev = true, chop = 2, semi = -5, pan = pan, amp = 0.7 })
          end
          puff(c.x, R.car_y(c), 8, 7, 1.0)
        end
      end
    end
  end
end

-- ---------- obstacles: come and go at random ----------
local function spawn_obstacle()
  if #R.obst >= 2 then return end
  local o = {}
  local r = math.random(3)
  if r == 1 then
    o.kind = "tar"
    local l = math.random(1, 7)
    o.x0, o.x1, o.h = LANE_X[l] - 4, LANE_X[l + 1] + 4, 8
  elseif r == 2 then R.make_pothole(o, math.random(1, 7), math.random(1, 2))
  else R.make_branch(o, math.random(1, 5), math.random(3, 4)) end
  -- round 6 (SPIKE: one popped up at the bottom): obstacles live on the lap, not the skull loop. (round 4's
  -- skull repeat changed wrap(), so on a lap longer than the repeat they could land on screen)
  o.w = (R.dist + (YREF - TOP) + 10 + math.random(0, 20)) % R.lap_px()
  o.until_d = R.dist + R.lap_px() * math.random(1, 3) + 200
  R.obst[#R.obst + 1] = o
end

-- round 5 (SPIKE picked C and F from "racetrack obstacles v2"): the crack is now a POTHOLE (a ragged black hole,
-- lit far rim, broken bits of road round it), and a dead BRANCH lies across the road
function R.make_pothole(o, l, n)
  o.kind = "pothole"
  -- round 6 (SPIKE: way too big): 1-2 lanes, not as deep
  o.x0, o.x1, o.h = LANE_X[l] - 3, LANE_X[l + n - 1] + 3, 7
  local rx, ry = (o.x1 - o.x0) / 2 - 1, 2.4
  local cx = (o.x1 - o.x0) / 2
  o.hole, o.cells = {}, {}
  for dy = -3, 3 do
    for dx = 0, math.floor(o.x1 - o.x0) do
      local e = ((dx - cx) / rx) ^ 2 + (dy / ry) ^ 2 + (math.random() - 0.5) * 0.35
      if e <= 1 then o.hole[dy * 100 + dx] = true; o.cells[#o.cells + 1] = { dx, dy } end
    end
  end
  o.bits = {}
  for _ = 1, 2 + n do                                   -- broken bits of road round it
    local a = math.random() * 2 * math.pi
    o.bits[#o.bits + 1] = { math.floor(cx + math.cos(a) * (rx + 1 + math.random(2))), math.floor(math.sin(a) * (ry + 1.5)),
      math.random(4, 6) }
  end
end

function R.make_branch(o, l, n)
  o.kind = "branch"
  o.x0, o.x1, o.h = LANE_X[l] - 3, LANE_X[l + n - 1] + 3, 10
  local len = math.floor(o.x1 - o.x0)
  local slope = (math.random() < 0.5 and -1 or 1) * (0.12 + math.random() * 0.12)
  local ph = math.random() * 6
  o.pts, o.twigs = {}, {}
  for dx = 0, len do
    o.pts[dx] = { math.floor(-slope * (dx - len / 2) + math.sin(dx / 3 + ph) * 0.8 + 0.5),
      (dx < len * 0.6) and 2 or 1, (dx % 7 == 3) }
  end
  for k = 1, math.random(3, 5) do
    o.twigs[k] = { math.random(2, len - 2), (math.random() < 0.5) and -1 or 1, (math.random() < 0.7) and -1 or 1,
      math.random(2, 4) }
  end
end

local function obstacles_tick(dt)
  local amt = p("rw_obst")
  if amt > 0 then
    R.obst_t = R.obst_t + dt
    -- v1.2 cleanup (SPIKE: even at 1% too often): a much wider spread. 1% ~ every 2 min, 40% ~ 30 s, 100% 3 s
    local every = 3 * 40 ^ (1 - amt)
    if R.obst_t >= every then
      R.obst_t = math.random() * every * 0.3
      spawn_obstacle()
    end
  end
  for i = #R.obst, 1, -1 do
    local o = R.obst[i]
    if o.fade then
      o.fade = o.fade + dt
      if o.fade >= 1 then table.remove(R.obst, i) end
    elseif R.dist >= o.until_d or amt <= 0 then
      o.fade = 0
    end
  end
end

-- ---------- the imps at the wheel ----------
local function pick_target(c)
  -- often a lane with a skull coming up (they like the crunch), else anywhere
  local L = R.period()
  if math.random() < 0.6 then
    local best, bd
    for _, sk in ipairs(R.skulls) do
      if not sk.dust then
        local d = (sk.w - (R.dist + c.ahead)) % L
        if d < 90 and (not bd or d < bd) then best, bd = sk, d end
      end
    end
    if best then return LANE_X[best.lane] end
  end
  return LANE_X[math.random(8)]
end

local function car_tick(c, i, dt)
  c.t = c.t + dt
  if c.tar > 0 then c.tar = math.max(0, c.tar - dt) end
  if c.bump > 0 then c.bump = math.max(0, c.bump - dt) end
  if c.rattle > 0 then c.rattle = math.max(0, c.rattle - dt) end
  if c.kick > 0 then c.kick = c.kick - 1 end
  if c.chev > 0 then c.chev = c.chev - 1 end
  c.lag = math.max(0, c.lag - dt * ((c.tar > 0) and 1 or 6))
  -- overtaking (SPIKE): now and then a car picks a new place in the pack and drives up to it (or drops
  -- back), passing the others. its crunches still land on a 1/16 on the clock.
  c.slot_wait = c.slot_wait - dt
  if c.slot_wait <= 0 then
    c.slot_wait = 5 + math.random() * 9
    c.base_t = math.random(0, SLOT_MAX // 4) * 4
  end
  if c.aggro > 0 then
    c.aggro = c.aggro - dt
    local rv = c.rival
    c.base_t = math.min(SLOT_MAX, rv.base + 6)            -- right up alongside it
    if c.hold <= 0 then c.tx = rv.x end                    -- and into it
    if c.aggro <= 0 then c.rival, c.base_t = nil, c.base end
  end
  local sp = ((c.aggro > 0) and 22 or 7) * dt
  local old_base, old_ahead = c.base, c.ahead
  c.base = c.base + util.clamp(c.base_t - c.base, -sp, sp)
  -- free: the cars jostle forward and back a little too
  local jostle = timed() and 0 or math.floor(4 * math.sin(c.t * 0.35 + i * 2.1) + 0.5)
  c.ahead = c.base + jostle - c.lag
  -- round 5: moving up or back in the pack, never straight into a car in the way: wait, and steer out
  -- round it first (a rampaging car doesn't care)
  if c.aggro <= 0 and c.ahead ~= old_ahead then
    for _, o in ipairs(R.CARS) do
      if o ~= c and math.abs(c.x - o.x) < c.hw + o.hw + 2 then
        local was = old_ahead
        local now_beside = R.beside(c, o)
        c.ahead = was
        local before = R.beside(c, o)
        c.ahead = c.base + jostle - c.lag
        if now_beside and not before then
          c.base, c.ahead = old_base, old_ahead
          if c.hold <= 0 then                                -- go round it, on the side with room
            local gap = c.hw + o.hw + 3
            local left, right = o.x - gap, o.x + gap
            local lo, hi = ROAD0 + 1 + c.hw, ROAD1 - 1 - c.hw
            if left >= lo and (right > hi or c.x <= o.x) then c.tx = left else c.tx = math.min(right, hi) end
          end
          break
        end
      end
    end
  end
  -- steering
  if c.hold > 0 then
    c.hold = c.hold - dt
  else
    c.wait = c.wait - dt
    if c.wait <= 0 then
      local st = p("rw_steer")
      c.wait = (6.5 - 5.5 * st) * (0.5 + math.random())
      if math.random() < 0.3 + 0.7 * st then c.tx = pick_target(c) end
    end
  end
  local lo, hi = ROAD0 + 1 + c.hw, ROAD1 - 1 - c.hw
  c.tx = util.clamp(c.tx, lo, hi)
  local dx = c.tx - c.x
  local turn = (c.aggro > 0) and 0.9 or 0.5
  c.x = c.x + util.clamp(dx, -turn, turn)
  if c.bang_t > 0 then c.bang_t = c.bang_t - dt end
  -- don't drive through each other: side by side, push apart (that's how they get past each other).
  -- round 5 (SPIKE: they floated over each other): "side by side" = their whole pictures overlap top to
  -- bottom (they're different lengths), and a car you nudged gets pushed too instead of creeping back in
  for j, o in ipairs(R.CARS) do
    if j ~= i and R.beside(c, o) then
      local gap = c.hw + o.hw + 2
      local ddx = c.x - o.x
      if math.abs(ddx) < gap then
        if c.aggro > 0 and o == c.rival and c.bang_t <= 0 then R.ram(c, o) end
        local dir = (ddx > 0 or (ddx == 0 and i > j)) and 1 or -1
        local push = dir * math.min(1, (gap - math.abs(ddx)) / 2 + 0.2)
        c.x = util.clamp(c.x + push, lo, hi)
        if c.hold > 0 or c.aggro <= 0 then c.tx = c.tx + push end
        if c.aggro <= 0 and c.hold <= 0 then c.tx = c.x end
      end
    end
  end
end

-- are two cars level with each other (their pictures overlap top to bottom)?
function R.beside(c, o)
  local cy, oy = car_y(c), car_y(o)
  return cy < oy + o.sp.h + 1 and oy < cy + c.sp.h + 1
end

-- a car rams another: the other is shoved aside, sparks, a clank (its last crunch, short and crushed)
function R.ram(c, o)
  c.bang_t = 1.6
  R.rams = R.rams + 1
  c.rams_left = (c.rams_left or 1) - 1
  if c.rams_left <= 0 then c.aggro = 0.01 end              -- got it out of its system: calms down
  local dir = (o.x >= c.x) and 1 or -1
  o.x = util.clamp(o.x + dir * 5, ROAD0 + 1 + o.hw, ROAD1 - 1 - o.hw)
  o.tx, o.kick, c.kick = o.x, 4, 4
  o.lag = math.max(o.lag, 6)                                -- knocked back a bit
  local mx, my = (c.x + o.x) / 2, (R.car_y(c) + R.car_y(o)) / 2 + 6
  for _ = 1, 6 do
    R.bits[#R.bits + 1] = { x = mx + (math.random() - 0.5) * 3, y = my + (math.random() - 0.5) * 6,
      vx = (math.random() - 0.5) * 2, vy = -(0.3 + math.random()), life = 4 + math.random(5), lv = 12 + math.random(3) }
  end
  local b = o.last_bite or c.last_bite
  if b then S.bite(b, { dur = 0.06, bits = 4, semi = -12, pan = pan_of(mx), amp = 0.6 }) end
end

-- now and then one car goes mad and goes after another (PARAMS > aggression; 0 = never)
local function aggro_tick(dt)
  local a = p("rw_aggro")
  if a <= 0 then R.aggro_t = 0 return end
  R.aggro_t = R.aggro_t + dt
  if R.aggro_t < 26 - 22 * a then return end
  R.aggro_t = math.random() * 4
  local i = math.random(#R.CARS)
  local c = R.CARS[i]
  if c.aggro > 0 or c.hold > 0 then return end
  local others = {}
  for j, o in ipairs(R.CARS) do if j ~= i then others[#others + 1] = o end end
  c.rival = others[math.random(#others)]
  c.aggro = 3 + math.random() * 2
  c.rams_left = math.random(1, 2)                  -- (round 3, SPIKE: no "RAMS!" on screen)
end

-- nudge the picked car (an encoder or the arc): px left (-) / right (+)
function R.nudge(px)
  local c = R.CARS[R.sel]
  c.x = util.clamp(c.x + px, ROAD0 + 1 + c.hw, ROAD1 - 1 - c.hw)
  -- round 5: nudged into a car alongside = a bump. it's shoved over; if it's against the curb, you stop at it
  for _, o in ipairs(R.CARS) do
    if o ~= c and R.beside(c, o) then
      local gap = c.hw + o.hw + 2
      local ddx = o.x - c.x
      if math.abs(ddx) < gap and ddx * px > 0 then
        local dir = (ddx > 0) and 1 or -1
        local want = c.x + dir * gap
        o.x = util.clamp(want, ROAD0 + 1 + o.hw, ROAD1 - 1 - o.hw)
        o.tx = o.x
        if o.x ~= want then c.x = o.x - dir * gap end     -- it can't go further: neither can you
        if (c.bang_t or 0) <= 0 then
          c.bang_t, o.kick, c.kick = 0.4, 4, 4
          local b = o.last_bite or c.last_bite
          if b then S.bite(b, { dur = 0.04, bits = 5, semi = -12, pan = pan_of((c.x + o.x) / 2), amp = 0.35 }) end
          local mx, my = (c.x + o.x) / 2, (R.car_y(c) + R.car_y(o)) / 2 + 6
          for _ = 1, 3 do
            R.bits[#R.bits + 1] = { x = mx, y = my + (math.random() - 0.5) * 6, vx = (math.random() - 0.5) * 1.5,
              vy = -(0.2 + math.random() * 0.6), life = 3 + math.random(4), lv = 12 }
          end
        end
      end
    end
  end
  c.tx = c.x
  c.hold = 3                                          -- holds the line a while before steering again
  c.chev = 10
  c.chev_dir = (px < 0) and -1 or 1
  R.sel_t = 3
end

function R.pick(i)
  R.sel = util.clamp(i, 1, #R.CARS)
  R.sel_t = 3
  R.say(R.CARS[R.sel].name)
end

-- the car on screen at (x, y), if any
function R.car_at(x, y)
  for i, c in ipairs(R.CARS) do
    local y0 = R.car_y(c)
    if math.abs(x - c.x) <= c.hw + 2 and y >= y0 - 3 and y <= y0 + c.sp.h + 2 then return i end
  end
end

-- ---------- on the clock: every 1/16 ----------
-- the road is the clock's: 16 px a beat. the cars meet the skulls on the 1/16 they cross
function R.on_step()
  if not (R.running and timed()) then return end
  local beats = math.floor(clock.get_beats() * 4 + 0.5) / 4
  local d = beats * 16
  for i, c in ipairs(R.CARS) do
    local f = d + snap(c.ahead)
    if c.f_step then sweep(c, i, c.f_step, f) end
    c.f_step = f
  end
end

-- forget where the cars' fronts were (after a stop, a mode change, a new lap length)
function R.rebase()
  for _, c in ipairs(R.CARS) do c.f_step, c.f_free, c.f_obst = nil, nil, nil end
end

-- ---------- per frame ----------
function R.tick(dt)
  R.frame = R.frame + 1
  if R.msg_t > 0 then R.msg_t = R.msg_t - 1 end
  if R.sel_t > 0 then R.sel_t = R.sel_t - dt end
  for b, v in pairs(R.bite_flash) do if v > 0 then R.bite_flash[b] = v - 1 end end
  for i = #R.puffs, 1, -1 do
    local q = R.puffs[i]
    q.x, q.y, q.vy, q.life = q.x + q.vx, q.y + q.vy, q.vy + 0.04, q.life - 1
    if q.life <= 0 then table.remove(R.puffs, i) end
  end
  for i = #R.bits, 1, -1 do
    local q = R.bits[i]
    q.x, q.y, q.vy, q.life = q.x + q.vx, q.y + q.vy, q.vy + 0.12, q.life - 1
    if q.life <= 0 then table.remove(R.bits, i) end
  end
  for i = #R.skulls, 1, -1 do                         -- dust blows away
    local sk = R.skulls[i]
    if sk.dust then
      sk.dust = sk.dust + 1
      if sk.dust > 24 then table.remove(R.skulls, i) end
    end
  end
  if not R.running then return end

  -- the road
  if timed() then R.dist = clock.get_beats() * 16
  else R.dist = R.dist + R.speed_px() * dt end

  for i, c in ipairs(R.CARS) do
    car_tick(c, i, dt)
    local f = car_front(c, false)
    if not timed() then
      if c.f_free then sweep(c, i, c.f_free, f) end
      c.f_free = f
    end
    if c.f_obst then meet_obstacles(c, c.f_obst, f) end
    c.f_obst = f
  end
  obstacles_tick(dt)
  aggro_tick(dt)

  -- imps toss in new skulls (PARAMS > new skulls). round 6 (SPIKE: with the road empty they never did): they
  -- keep the road topped up to the max, one skull every 1-3 s, whatever emptied it (dust, removed, nothing yet)
  if p("rw_feed") == 2 and R.count() + #R.feed_t < p("rw_skulls") then
    R.feed_t[#R.feed_t + 1] = (#R.feed_t + 1) * (1 + math.random() * 2)
  end
  for i = #R.feed_t, 1, -1 do
    R.feed_t[i] = R.feed_t[i] - dt
    if R.feed_t[i] <= 0 then
      table.remove(R.feed_t, i)
      if R.count() < p("rw_skulls") then R.add_random() end
    end
  end
end

-- ---------- start / stop / reset ----------
function R.reset()
  R.skulls, R.obst, R.bits, R.puffs, R.feed_t = {}, {}, {}, {}, {}
  R.bite_flash = {}
  R.last_bite = nil
  R.obst_t, R.aggro_t = 0, 0
  R.dist = timed() and clock.get_beats() * 16 or 0
  for i, c in ipairs(R.CARS) do
    c.x = LANE_X[c.lane]; c.tx = c.x
    c.home = c.home or c.base
    c.base, c.base_t, c.slot_wait, c.aggro, c.rival, c.bang_t = c.home, c.home, 4 + i * 3, 0, nil, 0
    c.ahead, c.t, c.wait, c.hold = c.base, 0, 1 + i, 0
    c.tar, c.bump, c.lag, c.kick, c.chev, c.chev_dir, c.rattle = 0, 0, 0, 0, 0, 1, 0
    c.last_bite = nil
  end
  R.rebase()
end

function R.start()
  R.reset()
  R.sel, R.sel_t = 1, 0
  local n = math.min(p("rw_start"), p("rw_skulls"))
  local L = R.period()
  for k = 1, n do
    -- spread round the loop, in different lanes
    put(fresh_bite(), math.random(8), (k - 0.5) * L / n + math.random(0, 3) * 4)
  end
end

-- ---------- drawing ----------
-- the dead lands either side of the road: one tile 128 rows tall that scrolls with the road
local SIDE = {}
do
  local rs = 11
  local function rnd() rs = (rs * 1103515245 + 12345) % 2147483648; return rs / 2147483648 end
  local function put(x, y, v) SIDE[#SIDE + 1] = { x, y % 128, v } end
  for y = 0, 127 do
    for x = 0, 63 do
      if (x < ROAD0 - 1 or x > ROAD1 + 1) and rnd() < 0.16 then
        local r = rnd()
        put(x, y, (r < 0.25) and 1 or ((r < 0.8) and 2 or 3))
      end
    end
  end
  local function rock(x, y, w, h)
    for j = 0, h - 1 do for i = 0, w - 1 do
      if not ((i == 0 or i == w - 1) and (j == 0 or j == h - 1)) then put(x + i, y + j, (j == 0 or i == 0) and 5 or 3) end
    end end
  end
  for _, r in ipairs({ { 1, 7, 4, 3 }, { 58, 19, 5, 4 }, { 2, 40, 3, 3 }, { 57, 59, 4, 3 }, { 1, 76, 5, 4 },
    { 59, 94, 3, 3 }, { 2, 110, 4, 3 } }) do rock(r[1], r[2], r[3], r[4]) end
  local function bone(x, y, dx, dy, n)
    for k = 0, n - 1 do put(x + dx * k, y + dy * k, 6) end
    put(x - 1, y, 8); put(x + dx * (n - 1) + 1, y + dy * (n - 1), 8)
  end
  bone(2, 27, 1, 1, 4); bone(58, 41, 0, 1, 5); bone(3, 91, 1, -1, 4); bone(59, 79, 1, 1, 3)
  for j = 0, 8 do for x = 1 + j // 4, 5 - j // 4 do put(x, 57 - j, (j % 3 ~= 0) and 4 or 6) end end
  for j = 0, 6 do for x = 58 + j // 3, 62 - j // 3 do put(x, 105 - j, (j % 3 ~= 0) and 4 or 6) end end
end

local function draw_road()
  local off = math.floor(R.dist) % 128
  for _, s in ipairs(SIDE) do
    local y = (s[2] + off) % 128
    if y >= TOP then FB.px(s[1], y, s[3]) end
  end
  local d = math.floor(R.dist)
  for y = TOP, 127 do
    local wy = d + YREF - y                          -- the point on the road at this row
    local on = (wy // 3) % 2 == 0
    FB.px(ROAD0, y, on and 9 or 3); FB.px(ROAD1, y, on and 9 or 3)
    FB.px(ROAD0 - 1, y, 2); FB.px(ROAD1 + 1, y, 2)
  end
  -- on the clock: a bar marker every bar, the start line once a lap (twice as tall)
  if timed() then
    for k = 0, p("rw_lap") - 1 do
      local rows, lv = (k == 0) and 8 or 4, (k == 0) and 12 or 7
      rows_of(k * BAR_PX, rows, function(y)
        for j = 0, rows - 1 do
          local yy = y - rows + 1 + j
          if yy >= TOP then
            for x = ROAD0 + 1, ROAD1 - 1 do
              if ((x - ROAD0 - 1) // 2 + j // 2) % 2 == 1 then FB.px(x, yy, lv) end
            end
          end
        end
      end)
    end
  end
end

local function draw_obstacles()
  for _, o in ipairs(R.obst) do
    local k = o.fade and (1 - o.fade) or 1
    local function lv(v) return math.max(1, math.floor(v * k + 0.5)) end
    rows_of(o.w, o.h, function(y)
      if o.kind == "tar" then
        local cx, cy = (o.x0 + o.x1) / 2, y - o.h / 2
        local rx, ry = (o.x1 - o.x0) / 2 + 0.5, o.h / 2
        for yy = y - o.h, y do
          for x = math.floor(o.x0), math.ceil(o.x1) do
            local e = ((x - cx) / rx) ^ 2 + ((yy - cy) / ry) ^ 2
            if e <= 1 and yy >= TOP then
              local up = ((x - cx) / rx) ^ 2 + ((yy - 1 - cy) / ry) ^ 2 > 1
              FB.px(x, yy, up and lv(4) or 1)
            end
          end
        end
        if (R.frame // 10) % 3 == 0 then FB.px(math.floor(cx) + 2, math.floor(cy), lv(6)) end   -- a bubble
      elseif o.kind == "pothole" then
        local x0, cy = math.floor(o.x0), y - 4
        local function at(dx, dy, v) if cy + dy >= TOP then FB.px(x0 + dx, cy + dy, v) end end
        for _, b in ipairs(o.bits) do at(b[1], b[2], lv(b[3])); at(b[1] + 1, b[2], lv(b[3] - 2)) end
        for _, cl in ipairs(o.cells) do at(cl[1], cl[2], 0) end
        for _, cl in ipairs(o.cells) do
          local dx, dy = cl[1], cl[2]
          if not o.hole[(dy - 1) * 100 + dx] then at(dx, dy - 1, lv(12)) end          -- the far rim, lit
          if not o.hole[(dy + 1) * 100 + dx] then
            at(dx, dy + 1, lv(5))                                                       -- the near rim
            at(dx, dy, lv(3))                                                           -- its wall, inside
          end
        end
      else                                                                              -- the branch
        local x0, cy = math.floor(o.x0), y - 5
        local function at(dx, dy, v) if cy + dy >= TOP then FB.px(x0 + dx, cy + dy, v) end end
        for dx, pt in pairs(o.pts) do
          local gap = o.snap and dx >= o.snap - 1 and dx <= o.snap        -- snapped by the first car over it
          if not gap then
            local dy = pt[1] + ((o.snap and dx > o.snap) and 1 or 0)
            at(dx, dy - 1, lv(9))                                         -- the lit top of the bark
            for k = 0, pt[2] - 1 do at(dx, dy + k, lv(pt[3] and 11 or 6)) end
            at(dx, dy + pt[2], lv(2))                                     -- its shadow on the road
          end
        end
        for _, t in ipairs(o.twigs) do
          local bx, dir, up, n = t[1], t[2], t[3], t[4]
          local by = o.pts[bx][1] + ((o.snap and bx > o.snap) and 1 or 0)
          for k = 1, n do at(bx + dir * k, by + up * k - ((up < 0) and 1 or 0), lv((k < n) and 8 or 11)) end
        end
      end
    end)
  end
end

local function draw_skulls()
  for _, sk in ipairs(R.skulls) do
    local x = math.floor(LANE_X[sk.lane] - 2 + 0.5)
    skull_rows(sk, 5, function(y)
      if sk.dust then
        local f = sk.dust / 24
        for _, d in ipairs({ { 2, 2 }, { 1, 3 }, { 3, 3 }, { 0, 4 }, { 2, 4 }, { 4, 4 } }) do
          local yy = y - 2 + d[2] - math.floor(f * 3)
          if yy >= TOP then FB.px(x + d[1], yy, math.max(1, math.floor(6 * (1 - f)))) end
        end
      else
        local life = p("rw_life")
        local st = util.clamp(math.floor(sk.hits / life * 4) + 1, 1, 4)
        local k = WEAR_DIM[st]
        local sp = SKULL[st]
        local y0 = y - 2
        if y0 >= TOP - 4 then
          FB.outline(sp, x, y0)
          FB.draw(sp, x, y0, false, function(v, i, j)
            if y0 + j < TOP then return nil end
            return (v == 0) and 0 or math.max(1, math.floor(v * k + 0.5))
          end)
        end
      end
    end)
  end
end

local function draw_cars()
  for i, c in ipairs(R.CARS) do
    local x = math.floor(c.x - c.cx + 0.5)
    local y = R.car_y(c)
    if c.bump > 0.8 then y = y + (((R.frame // 2) % 2 == 0) and -1 or 1) end
    if c.kick > 2 then y = y + 1 end
    if c.rattle > 0.6 then x = x + (((R.frame // 2) % 2 == 0) and -1 or 1) end   -- rattling off the branch
    if i == R.sel and R.sel_t > 0 then
      for _, pt in ipairs(outline_of(c.sp)) do FB.px(x + pt[1], y + pt[2], pt[3]) end
    else
      FB.outline(c.sp, x, y)
    end
    local tarred = c.tar > 0
    FB.draw(c.sp, x, y, false, tarred and function(v) return (v == 0) and 0 or math.max(1, v - 4) end or nil)
    if tarred and R.frame % 4 == 0 then FB.px(x + c.cx + math.random(-2, 2), y + c.sp.h, 2) end   -- dripping tar
    -- on the rampage: steam out the back
    if c.aggro > 0 and (R.frame // 3) % 2 == 0 then
      FB.px(x + c.cx - 3, y + c.sp.h + 1, 9); FB.px(x + c.cx + 3, y + c.sp.h + 1, 9); FB.px(x + c.cx, y + c.sp.h + 2, 6)
    end
    -- nudged: chevrons the way it was pushed
    if c.chev > 0 then
      local cy = y + 6
      for k = 0, 1 do
        local cx = (c.chev_dir < 0) and (x - 3 - k * 3) or (x + c.sp.w + 2 + k * 3)
        local tip = (c.chev_dir < 0) and -1 or 1
        FB.px(cx, cy - 1, 15); FB.px(cx + tip, cy, 15); FB.px(cx, cy + 1, 15)
      end
    end
  end
end

local function draw_hud()
  local left
  if R.msg_t > 0 and R.msg then left = R.msg
  elseif S.loading then left = "LOADING"
  elseif not R.running then left = "II RACEWAY"
  else left = "RACEWAY" end
  FB.text(left, 1, 0, 15)
  if #left <= 11 then
    if timed() then                               -- on the clock: the beat
      local beat = math.floor(clock.get_beats()) % 4
      for i = 0, 3 do
        FB.px(51 + i * 3, 4, (i == beat) and 15 or 5)
        if i == beat then FB.px(51 + i * 3, 3, 15) end
      end
    else                                          -- free: a wave
      for i, dy in ipairs({ 1, 0, 0, 1, 2, 2, 1, 0, 0, 1, 2 }) do FB.px(50 + i, 2 + dy, 9) end
    end
  end
  FB.hline(0, 63, 6, 3)
end

function R.draw()
  FB.clear()
  draw_road()
  draw_obstacles()
  draw_skulls()
  draw_cars()
  for _, b in ipairs(R.bits) do
    if b.y >= TOP then FB.px(math.floor(b.x), math.floor(b.y), (b.life < 4) and math.max(2, b.lv - 6) or b.lv) end
  end
  for _, q in ipairs(R.puffs) do if q.y >= TOP then FB.px(math.floor(q.x), math.floor(q.y), q.lv) end end
  draw_hud()
end

return R
