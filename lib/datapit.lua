-- pandemoNOIZium :: DATA PIT (v1.4, map area 2: THE DEAD LANDS, place 3)
--
-- SPIKE's play on bytebeat: a BITE-BEAT. A 60s/70s computer room, seen from above (the approved mock-up,
-- mock-ups/datacenter_mockup.py v4). A one-line formula runs on the clock: every step (PARAMS > step, 1/4 to
-- 1/32 and triplets) t counts up one, v = formula(t) & 255, and v picks WHERE IN THE SAMPLE to read: a bite
-- from v/256 of the way through it (pure: no raw bytebeat tone). v = 0 is a rest.
-- What you see is what you hear: the five light panels hold the last 25 steps' bits (8 lights a row, bit 7
-- on the left), read panel by panel, the lit row the step now. The row 3 oscilloscope draws the formula's
-- stepped wave, the row 1 one a sine in time with the tempo.
-- Imps work the machines in the aisles. When one finishes a job it may nudge one of the formula's numbers;
-- the change lands on the next bar (the formula up top flashes). PARAMS > imp busyness: calm -> frantic.
-- EFFECTS (round 2): an imp starting work on a machine may set off its effect (PARAMS > effects: how likely, and
-- how strong; 0 = the plain bite-beat). Each starts on the next beat and lasts a set number of beats:
--   tape drive   tape stop: the pitch dives to a near stop and spins back up (2 beats), its reels slow with it
--   scope        filter sweep down and back up over everything (2 beats), its wave stretching on the screen
--   printer      bitcrush while the paper chatters out (1 bar)
--   console      beat-repeat: the last step stutters (1 beat), its lights flash with it
--   card reader  reverse bites (1 bar), the cards in the hopper shuffling
--   blinker      echoes on the eighths, the lights blinking faster as they pile up (1 bar)
--   light panel  (no effect: working a panel only nudges the formula)
-- GRID (round 3): rows 1-12 the last 12 steps' bits (8 columns = bits 7 ... 0), the step now at the bottom.
-- Row 14 forces a bit ON, row 15 forces it OFF: hold the key (while held), or SHIFT + press to latch it.
-- Forced bits play (and light the panels): the formula's value with those bits set / cleared, every step.

local FB = include("lib/fb")
local ART = include("lib/datapit_art")
local S

local D = {}

function D.init(fb, snd) FB = fb; S = snd end

local function p(id) return params:get(id) end

local TOP = 7
local ROWS, CAB = ART.ROWS, ART.CAB
D.TOP = TOP

-- ---------- the formulas ----------
-- (bytebeat one-liners, reworked for steps: the shifts are small, so they change over bars, not samples.)
-- tpl: how it reads on screen (C precedence: * then >> then & then ^ then |), n: its numbers, lo / hi: how far
-- the imps may push them
D.FORMULAS = {
  { tpl = "T*(T>>%d|T>>%d)", n = { 3, 6 }, lo = { 1, 1 }, hi = { 8, 10 },
    f = function(t, a, b) return t * ((t >> a) | (t >> b)) end },
  { tpl = "T*(%d&T>>%d)", n = { 42, 4 }, lo = { 1, 1 }, hi = { 255, 8 },
    f = function(t, a, b) return t * (a & (t >> b)) end },
  { tpl = "T*%d&T>>%d|T>>%d", n = { 5, 3, 5 }, lo = { 1, 1, 1 }, hi = { 15, 8, 8 },
    f = function(t, a, b, c) return ((t * a) & (t >> b)) | (t >> c) end },
  { tpl = "T*(T>>%d&T>>%d&%d)", n = { 4, 2, 99 }, lo = { 1, 1, 1 }, hi = { 8, 8, 99 },
    f = function(t, a, b, c) return t * ((t >> a) & (t >> b) & c) end },
  { tpl = "(T|T>>%d|T>>%d)*%d", n = { 2, 5, 7 }, lo = { 1, 1, 1 }, hi = { 8, 8, 15 },
    f = function(t, a, b, c) return (t | (t >> a) | (t >> b)) * c end },
  { tpl = "T*(T^T>>%d)", n = { 4 }, lo = { 1 }, hi = { 8 },
    f = function(t, a) return t * (t ~ (t >> a)) end },
}
D.FORMULA_NAMES = {}
for i, F in ipairs(D.FORMULAS) do D.FORMULA_NAMES[i] = string.format(F.tpl, table.unpack(F.n)) end

D.DIVS = { "1/4", "1/4T", "1/8", "1/8T", "1/16", "1/16T", "1/32", "1/32T" }
local DIV_BEATS = { 1, 2 / 3, 1 / 2, 1 / 3, 1 / 4, 1 / 6, 1 / 8, 1 / 12 }
function D.step_beats() return DIV_BEATS[p("dp_div")] or 0.25 end

-- ---------- state ----------
D.running = true
D.frame = 0
D.clock = 0               -- seconds, for the animations
D.t = 0                   -- the formula's t: one count a step
D.v = 0                   -- the value now
D.slots = {}              -- the panels: 25 rows of lights, slot (0-24) -> value
D.cur = -1                -- the slot lit as the step now
D.hist = {}               -- the last 9 values (the row 3 scope)
D.nums = {}               -- each formula's numbers as the imps have left them
D.pending = nil           -- { i = which number, v = new value, bar = the bar it was asked in }
D.changes = 0             -- how many changes have landed (tests)
D.flash_t = 0             -- the formula up top flashing after a change
D.imps = {}
D.bite_flash = {}
D.last_bite = nil
D.gest = {}
D.msg, D.msg_t = nil, 0
D.steps = 0               -- steps played (tests)
D.rests = 0
D.jobs = 0                -- jobs the imps have finished (tests)
D.fx = {}                 -- effects waiting / playing: kind -> { start, len (beats), m = the machine, on }
D.fx_fired = 0            -- effects started (tests)
D.echo_ends = {}          -- when each echo synth we've started dies away (beats): never more than ECHO_MAX alive
D.ECHO_MAX = 4            -- (SPIKE's crash: 30 echo synths at once choked the engine into one long tone)
D.hand = {}               -- number k -> the beat till which the imps leave it alone (you just set it)
D.held = { on = {}, off = {} }    -- grid keys held: column (1-8) -> true
D.latch = { on = {}, off = {} }   -- grid keys latched with SHIFT
D.rest_run = 0            -- zeros in a row
D.fallback = false        -- the formula's gone quiet for a bar: playing plain T till it comes back
D.FX_BEATS = { tape_drive = 2, scope = 2, printer = 4, console = 1, card_reader = 4, blinker = 4 }

function D.say(s, frames) D.msg, D.msg_t = s, frames or 36 end

local function fi() return util.clamp(p("dp_formula"), 1, #D.FORMULAS) end
function D.nums_of(i)
  i = i or fi()
  if not D.nums[i] then
    D.nums[i] = {}
    for k, v in ipairs(D.FORMULAS[i].n) do D.nums[i][k] = v end
  end
  return D.nums[i]
end
function D.text(i)
  i = i or fi()
  return string.format(D.FORMULAS[i].tpl, table.unpack(D.nums_of(i)))
end
function D.value(t, i)
  i = i or fi()
  local ok, v = pcall(D.FORMULAS[i].f, math.floor(t), table.unpack(D.nums_of(i)))
  if not ok then return 0 end
  return math.floor(v) & 255
end

-- a number set by hand (K1 + E1 / E2): straight away
function D.set_num(k, d)
  local i = fi()
  local F, n = D.FORMULAS[i], D.nums_of(i)
  if not n[k] then return end
  n[k] = util.clamp(n[k] + d, F.lo[k], F.hi[k])
  D.flash_t = 0.4
  -- yours wins: drop an imp's change waiting for this number, and keep them off it for 2 bars
  if D.pending and D.pending.i == k then D.pending = nil end
  D.hand[k] = clock.get_beats() + 8
  -- (no popup: the formula under the title already shows it, SPIKE)
end
function D.num(k) return D.nums_of()[k] end

-- ---------- the machines ----------
local MACH = ART.machines
local PANELS, TAPES, SCOPES, BLINKERS, CONSOLES = {}, {}, {}, {}, {}
for _, m in ipairs(MACH) do
  if m.kind == "light_panel" then PANELS[#PANELS + 1] = m
  elseif m.kind == "tape_drive" then TAPES[#TAPES + 1] = m
  elseif m.kind == "scope" then SCOPES[#SCOPES + 1] = m
  elseif m.kind == "blinker" then BLINKERS[#BLINKERS + 1] = m
  elseif m.kind == "console" then CONSOLES[#CONSOLES + 1] = m end
end
D.MACHINES = MACH
local SLOTS = #PANELS * 5

-- ---------- the imps ----------
local IMP = FB.sprite({ "9...9.", ".aaa..", "af2aa.", ".a0a..", "..aaa.", ".aaaa.", ".a.a8.", ".a..a.", "a8..a8" })
local IMP2 = FB.sprite({ "9...9.", ".aaa..", "af2aa.", ".a0a..", "..aaa.", ".aaaa.", ".a.a8.", ".a.a..", ".a8a8." })
local function aisle_y(k) return ROWS[k] + CAB + 9 end       -- feet, in the aisle in front of row k
local AISLES = { 1, 2, 2, 3, 4 }                              -- where the five imps work (as in the mock-up)
local function row_machines(k)
  local t = {}
  for _, m in ipairs(MACH) do if m.row == k then t[#t + 1] = m end end
  return t
end
local function busy() return p("dp_busy") end

local function pick_job(im)
  local ms = row_machines(im.aisle)
  local taken = {}
  for _, o in ipairs(D.imps) do if o ~= im and o.aisle == im.aisle and o.job then taken[o.job] = true end end
  local m
  for _ = 1, 8 do
    m = ms[math.random(#ms)]
    if not taken[m] and m ~= im.job then break end
  end
  im.job = m
  local cx = m.x + math.floor(m.w / 2)
  im.tx = util.clamp(cx - 3 + math.random(-3, 3), 3, 55)
  im.state, im.t = "walk", 0
end

function D.spawn_imps()
  D.imps = {}
  for i, a in ipairs(AISLES) do
    local im = { aisle = a, x = 6 + ((i * 23) % 46), right = true, t = math.random() * 2, state = "idle", id = i }
    D.imps[i] = im
  end
end

-- a job done: maybe nudge one of the formula's numbers (it lands on the next bar)
local function job_done(im)
  D.jobs = D.jobs + 1
  local m = im.job
  if not m then return end
  if math.random() < 0.35 + 0.5 * busy() then
    local i = fi()
    local F, n = D.FORMULAS[i], D.nums_of(i)
    -- (a number you've just set by hand is left alone for 2 bars: SPIKE's arc turns were being undone)
    local free = {}
    for k = 1, #n do if not (D.hand[k] and clock.get_beats() < D.hand[k]) then free[#free + 1] = k end end
    if #free == 0 then return end
    local k = free[math.random(#free)]
    local span = F.hi[k] - F.lo[k]
    local step = (span > 20) and math.random(1, 8) or 1
    -- a nudge, up or down from whatever the number is when it lands (not a value worked out now)
    D.pending = { i = k, d = (math.random() < 0.5) and -step or step, f = i, bar = math.floor(clock.get_beats() / 4) }
  end
end

local function imp_tick(im, dt)
  im.t = im.t + dt
  local b = busy()
  if im.state == "idle" then
    if im.t > (0.4 + 3.2 * (1 - b)) * (0.5 + math.random()) then pick_job(im) end
  elseif im.state == "walk" then
    local sp = (10 + 24 * b) * dt
    local d = im.tx - im.x
    im.right = d > 0
    if math.abs(d) <= sp then
      im.x = im.tx
      im.state, im.t = "work", 0
      im.work = (1.0 + 2.5 * (1 - b)) * (0.7 + math.random() * 0.6)
      local m = im.job
      D.maybe_fx(m)
      im.right = (m.x + m.w / 2) > (im.x + 3)
    else
      im.x = im.x + ((d > 0) and sp or -sp)
    end
  elseif im.state == "work" then
    if im.t >= im.work then
      job_done(im)
      im.state, im.t = "idle", 0
    end
  end
end

-- ---------- effects ----------
local function fxamt() return p("dp_fx") end

-- set off a machine's effect (it starts on the next beat). force: always (tests, the grid later)
function D.maybe_fx(m, force)
  local len = m and D.FX_BEATS[m.kind]
  if not len or D.fx[m.kind] then return false end
  if not force and math.random() >= fxamt() then return false end
  D.fx[m.kind] = { start = math.floor(clock.get_beats() + 1e-6) + 1, len = len, m = m, on = false }
  return true
end

-- how far through an effect, 0-1 (nil if it isn't playing)
function D.fx_u(kind, beats)
  local e = D.fx[kind]
  if not (e and e.on) then return nil end
  return util.clamp(((beats or clock.get_beats()) - e.start) / e.len, 0, 1)
end

-- the tape stop: the rate at u (0-1): down to a near stop by the middle, back up by the end
function D.tape_rate(u)
  local lo = 0.5 - 0.42 * fxamt()
  if u < 0.5 then local k = u / 0.5; return 1 - (1 - lo) * k * k end
  local k = (1 - u) / 0.5
  return 1 - (1 - lo) * k * k
end

-- the scope's sweep, 0 (open) to 1 (down at its lowest): the same shape as the engine's
function D.sweep_of(u)
  if u < 0.4 then return math.sin(u / 0.4 * math.pi / 2) end
  return math.cos((u - 0.4) / 0.6 * math.pi / 2)
end

local function fx_start(kind, e)
  D.fx_fired = D.fx_fired + 1
  local bs = clock.get_beat_sec()
  if kind == "scope" then
    S.sweep(e.len * bs, 900 - 700 * fxamt())
  elseif kind == "console" then
    S.quake(math.max(D.step_secs(), bs / ((fxamt() > 0.5) and 4 or 2)))
  end
end
local function fx_end(kind)
  if kind == "console" then S.quake(0) end
end

-- start / end the effects on time. starts only on a clock step; ends on a step or a frame, whichever is first
local EPS = 0.01                                 -- (the clock wakes a hair after the beat)
function D.fx_update(beats, ends_only)
  beats = beats or clock.get_beats()
  for kind, e in pairs(D.fx) do
    if not e.on and not ends_only and beats >= e.start - EPS then e.on = true; fx_start(kind, e) end
    if e.on and beats >= e.start + e.len - EPS then fx_end(kind); D.fx[kind] = nil end
  end
end

function D.fx_clear()
  for kind, e in pairs(D.fx) do if e.on then fx_end(kind) end end
  D.fx = {}
end

-- ---------- forced bits (the grid) ----------
-- column c (1-8) is bit 8 - c: column 1 = bit 7, the left light on the panels
function D.forced(kind, c) return (D.held[kind][c] or D.latch[kind][c]) and true or false end
function D.mask(kind)
  local m = 0
  for c = 1, 8 do if D.forced(kind, c) then m = m | (1 << (8 - c)) end end
  return m
end
function D.hold(kind, c, on) D.held[kind][c] = on or nil end
function D.toggle_latch(kind, c) D.latch[kind][c] = not D.latch[kind][c] or nil end
function D.clear_forced() D.held, D.latch = { on = {}, off = {} }, { on = {}, off = {} } end

-- ---------- the step (on the clock) ----------
function D.step_secs() return D.step_beats() * clock.get_beat_sec() end

local function pan_of(v) return ((v % 16) / 15 * 2 - 1) * 0.6 * p("dp_width") end

function D.on_step()
  if not D.running then return end
  -- a change the imps asked for lands on the next bar
  local bar = math.floor(clock.get_beats() / 4 + 1e-6)
  local pe = D.pending
  if pe and bar > pe.bar then
    if pe.f == fi() then
      local F, n = D.FORMULAS[pe.f], D.nums_of(pe.f)
      local k = pe.i
      local v = util.clamp(n[k] + pe.d, F.lo[k], F.hi[k])
      if v == n[k] then v = util.clamp(n[k] - pe.d, F.lo[k], F.hi[k]) end   -- at an end: bounce back
      n[k] = v
      D.flash_t = 0.6
      D.changes = D.changes + 1
    end
    D.pending = nil
  end
  D.t = D.t + 1
  local v = D.value(D.t)
  -- a formula can go quiet for a long time (all zeros: just after a reboot, or with big shifts). Past a bar of
  -- rests the machines fall back to plain T (the count itself: a slow sweep through the sample) till it plays again
  if v == 0 then D.rest_run = D.rest_run + 1 else D.rest_run = 0 end
  D.fallback = v == 0 and D.rest_run > math.floor(4 / D.step_beats() + 0.5)
  if D.fallback then v = D.t & 255 end
  v = ((v | D.mask("on")) & ~D.mask("off")) & 255          -- the grid's forced bits (OFF wins)
  D.v = v
  D.cur = D.t % SLOTS
  D.slots[D.cur] = v
  table.insert(D.hist, v)
  while #D.hist > 9 do table.remove(D.hist, 1) end
  D.steps = D.steps + 1
  local beats = clock.get_beats()
  D.fx_update(beats)
  if v == 0 then D.rests = D.rests + 1 return end
  D.plays = (D.plays or 0) + 1
  if S.ready then
    local dur = util.clamp(D.step_secs() * 0.9, 0.02, 1.0)
    local o = { pan = pan_of(v), amp = 0.8 }
    local a = fxamt()
    local u = D.fx_u("tape_drive", beats)
    if u then                                  -- the pitch follows the tape's speed, gliding through the step
      local u2 = math.min(1, u + D.step_beats() / D.fx.tape_drive.len)
      o.semi = 12 * math.log(D.tape_rate(u), 2)
      o.semi_end = 12 * math.log(D.tape_rate(u2), 2)
      o.glide = dur
    end
    if D.fx_u("printer", beats) then           -- chattering bitcrush, the bites clipped short
      o.bits = math.floor(8 - 5 * a + 0.5)
      dur = math.max(0.02, dur * (0.7 - 0.3 * a))
    end
    if D.fx_u("card_reader", beats) then o.rev = true end
    if D.fx_u("blinker", beats) then
      -- echoes on the eighths only (so they don't pile into mud at 1/32), the rest plain; and never more than
      -- ECHO_MAX echo synths ringing at once (each one holds a delay line in the engine)
      local sb = D.step_beats()
      local e8 = math.floor(beats / sb + 0.5) * sb * 2      -- this step's place on the grid, in eighths
      for i = #D.echo_ends, 1, -1 do if D.echo_ends[i] <= beats then table.remove(D.echo_ends, i) end end
      if math.abs(e8 - math.floor(e8 + 0.5)) < 1e-6 and #D.echo_ends < D.ECHO_MAX then
        local bs = clock.get_beat_sec()
        o.echo = true
        o.delay = math.min(1.9, bs * 0.75)
        o.fb = 0.3 + 0.3 * a                                 -- (0.6 at most: dies away in ~13 echoes)
        o.tone = -0.3
        -- how long the engine keeps it (the same sum as pdmEcho's), in beats
        local tail = util.clamp(dur + o.delay * (math.log(0.001) / math.log(math.max(0.05, o.fb))), 0.3, 14) + 0.2
        D.echo_ends[#D.echo_ends + 1] = beats + tail / bs
      end
    end
    S.at(v / 256, dur, o)
  end
end

-- a fresh start: t back to 0, the panels dark
function D.reboot()
  D.fx_clear()
  D.t, D.v, D.cur = 0, 0, -1
  D.rest_run, D.fallback = 0, false
  D.slots, D.hist = {}, {}
  D.pending = nil
end

-- the things the main script asks every place for
function D.add_random()                         -- K3: send the nearest idle imp to work now
  for _, im in ipairs(D.imps) do
    if im.state == "idle" then pick_job(im) return true end
  end
  return false
end
function D.remove_one()                         -- hold K3: this formula's numbers back as they were
  local i = fi()
  D.nums[i] = nil
  D.hand = {}
  D.nums_of(i)
  D.pending = nil
  D.flash_t = 0.6
end
function D.has_bite() return false end
function D.add() return false end
function D.remove_bite() end
function D.count() return 0 end
function D.trim() end

function D.tick(dt)
  D.frame = D.frame + 1
  if D.msg_t > 0 then D.msg_t = D.msg_t - 1 end
  if D.flash_t > 0 then D.flash_t = D.flash_t - dt end
  for b, v in pairs(D.bite_flash) do if v > 0 then D.bite_flash[b] = v - 1 end end
  D.fx_update(nil, true)
  if not D.running then
    if next(D.fx) then D.fx_clear() end         -- stopped: no effect hangs on
    return
  end
  D.clock = D.clock + dt
  -- the tape reels turn with the tempo (4 turns of the spoke a beat), the worked one slowing in a tape stop
  local base = dt / clock.get_beat_sec() * 4
  local tu = D.fx_u("tape_drive")
  for _, m in ipairs(TAPES) do
    local r = (tu and D.fx.tape_drive.m == m) and D.tape_rate(tu) or 1
    m.ph = (m.ph or 0) + base * r
  end
  for _, im in ipairs(D.imps) do imp_tick(im, dt) end
end

function D.reset()
  D.fx_clear()
  D.clear_forced()
  D.pending = nil
  D.msg_t = 0
end

function D.start()
  D.running = true
  D.clear_forced()
  D.reboot()
  D.spawn_imps()
  D.bg = nil
end

-- ---------- drawing ----------
local function bg()
  if not D.bg then FB.load(ART.picture(ART.room)); D.bg = FB.save() end
  return D.bg
end

local function draw_panels()
  for pi, m in ipairs(PANELS) do
    for r = 0, 4 do
      local slot = (pi - 1) * 5 + r
      local v = D.slots[slot]
      local hot = slot == D.cur
      local y = m.y + 3 + r * 2
      if hot then for x = m.x + 1, m.x + m.w - 2 do FB.px(x, y, 2) end end
      for b = 0, 7 do
        local on = v and ((v >> (7 - b)) & 1) == 1
        FB.px(m.x + 2 + b * 2, y, on and (hot and 15 or 11) or (hot and 5 or 2))
      end
    end
  end
end

local SPOKE = { { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 } }
local function draw_reel(cx, cy, ph)
  for dy = -1, 1 do for dx = -1, 1 do FB.px(cx + dx, cy + dy, 5) end end
  FB.px(cx, cy, 0)
  local s = SPOKE[ph % 4 + 1]
  FB.px(cx + s[1], cy + s[2], 13)
end

local function draw_tapes()
  for i, m in ipairs(TAPES) do
    local ph = math.floor(m.ph or 0)
    draw_reel(m.x + 3, m.y + 5, ph + i)
    draw_reel(m.x + 9, m.y + 5, ph + i + 2)
    local stop = D.fx_u("tape_drive") and D.fx.tape_drive.m == m
    for k = 0, 2 do
      local lv = ({ 15, 4, 9 })[(k + ph // 4 + i) % 3 + 1]
      if stop then lv = (k == 1) and ((D.frame // 4) % 2 == 0 and 15 or 2) or 4 end   -- the middle light warns
      FB.px(m.x + 3 + k * 3, m.y + 12, lv)
    end
  end
end

local function draw_scopes()
  for _, m in ipairs(SCOPES) do
    local x0, y0 = m.x, m.y
    for y = y0 + 3, y0 + 8 do
      for x = x0 + 2, x0 + 10 do
        FB.px(x, y, ((x - x0) % 3 == 0 and (y - y0) % 3 == 0) and 2 or 1)
      end
    end
    -- in a filter sweep the worked scope's wave stretches out (and flattens a little) as the cutoff falls
    local u = D.fx_u("scope")
    local sw = (u and D.fx.scope.m == m) and D.sweep_of(u) or 0
    local k = 1 - 0.75 * sw
    local prev
    for i = 0, 8 do
      local yy
      if m.wave == "sine" then
        local ph = clock.get_beats() * 4
        yy = y0 + 6 + math.floor(math.sin((i * k + ph) * 0.8) * 2.4 * (1 - 0.4 * sw) + 0.5)
      else
        local v = D.hist[#D.hist - 8 + math.floor(i * k + 0.5)] or 0
        yy = y0 + 8 - math.floor(((v >> 6) * 5) / 3 * (1 - 0.4 * sw) + 0.5)
      end
      yy = util.clamp(yy, y0 + 3, y0 + 8)
      if prev then for y = math.min(prev, yy) + 1, math.max(prev, yy) - 1 do FB.px(x0 + 2 + i, y, 9) end end
      FB.px(x0 + 2 + i, yy, (i >= 7) and 15 or 12)
      prev = yy
    end
  end
end

local function draw_blinkers()
  for _, m in ipairs(BLINKERS) do
    -- echoing: the lights run faster and faster as the echoes pile up
    local u = D.fx_u("blinker")
    local ph = u and math.floor(clock.get_beats() * (4 + 20 * u)) or D.t
    for k = 0, 4 do
      for c = 0, 1 do
        FB.px(m.x + 2 + c * 3, m.y + 3 + k * 2, ((ph + k * 3 + c * 5) % 4 == 0) and 13 or 3)
      end
    end
  end
  for _, m in ipairs(CONSOLES) do              -- the console's lights twinkle on the beat (all flash in a stutter)
    local beat = math.floor(clock.get_beats())
    local st = D.fx_u("console")
    for x = m.x + 2, m.x + m.w - 3, 2 do
      local on = st and (D.t % 2 == 0) or (not st and (x * 7 + beat * 3) % 5 < 2)
      FB.px(x, m.y + 7, on and 15 or 4)
    end
  end
end

-- the printer chattering: the paper feeds up and out, a fresh line printed every step, the light blinking
local function draw_printer(m)
  local x0, y0 = m.x, m.y
  local off = D.t
  for j = 0, 6 do
    local y = y0 - 1 + j
    for x = x0 + 3, x0 + 9 do FB.px(x, y, ((j + off) % 3 == 0) and 9 or 12) end
    if (j + off) % 3 == 1 then
      for x = x0 + 4, x0 + 8 do
        if ((x * 5 + (j + off) * 3 + off) % 4) < 2 then FB.px(x, y, 5) end
      end
    end
  end
  FB.px(x0 + 2, y0 + 12, (D.t % 2 == 0) and 15 or 4)
end

-- the card reader reading backwards: the cards in the hopper shuffle, its light blinks
local function draw_cards(m)
  local x0, y0 = m.x, m.y
  local off = -D.t
  for j = 0, 3 do
    for x = x0 + 2, x0 + 6 do FB.px(x, y0 + j, ((j + off) % 2 == 0) and 9 or 12) end
    FB.px(x0 + 3 + ((j + off) % 3), y0 + j, 2)
  end
  FB.px(x0 + 2, y0 + 10, (D.t % 2 == 0) and 15 or 4)
end

local function draw_fx_machines()
  for _, m in ipairs(MACH) do
    if m.kind == "printer" and D.fx_u("printer") then draw_printer(m) end
    if m.kind == "card_reader" and D.fx_u("card_reader") then draw_cards(m) end
  end
end

-- an imp at work: his hand busy at the machine, a little prop for the job
local function draw_imp(im)
  local feet = aisle_y(im.aisle)
  local x = math.floor(im.x + 0.5)
  local walking = im.state == "walk"
  local sp = (walking and (math.floor(im.t * 8) % 2 == 1)) and IMP2 or IMP
  local bob = (im.state == "work" and (math.floor(im.t * 6) % 2 == 0)) and 1 or 0
  local y = feet - 9 - bob
  local flip = im.right
  FB.outline(sp, x, y, flip); FB.draw(sp, x, y, flip)
  if im.state ~= "work" or not im.job then return end
  local hx = flip and (x + 6) or (x - 1)
  local hy = y + 5
  local k = im.job.kind
  local on = math.floor(im.t * 5) % 2 == 0
  if k == "tape_drive" then                          -- a spare reel held up
    for _, d in ipairs({ { 0, -1 }, { 1, -1 }, { 2, -1 }, { 0, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } }) do
      FB.px(hx + (flip and d[1] or -d[1]), hy - 3 + d[2], 9)
    end
  elseif k == "printer" then                         -- the printout trailing down to him
    local m = im.job
    for yy = m.y + 2, hy do FB.px(hx, yy, (yy % 3 == 0) and 9 or 12) end
  elseif k == "card_reader" then                     -- a punch card in his hand
    for d = 0, 2 do FB.px(hx + (flip and d or -d), hy - 1, 12) end
  elseif k == "console" or k == "scope" then         -- flicking switches / twiddling knobs
    FB.px(hx, hy - 1, on and 15 or 7)
  else                                               -- checking the lights
    FB.px(hx, hy - 1, on and 11 or 5)
  end
end

local function draw_hud()
  local left
  if D.msg_t > 0 and D.msg then left = D.msg
  elseif S.loading then left = "LOADING"
  elseif not D.running then left = "II DATA PIT"
  else left = "DATA PIT" end
  FB.text(left, 1, 0, 15)
  if #left <= 11 then
    local dv = D.DIVS[p("dp_div")] or ""
    FB.text(dv, 64 - #dv * 4, 0, 8)
  end
  FB.hline(0, 63, 6, 3)
  -- the formula, centred (flashing as a change lands)
  local s = D.text()
  FB.text_c(s, 32, 9, (D.flash_t > 0 and (D.frame // 3) % 2 == 0) and 15 or 11)
end

function D.draw()
  FB.load(bg())
  draw_panels()
  draw_tapes()
  draw_scopes()
  draw_blinkers()
  draw_fx_machines()
  -- the imps, front to back
  local order = {}
  for _, im in ipairs(D.imps) do order[#order + 1] = im end
  table.sort(order, function(a, b) return a.aisle < b.aisle end)
  for _, im in ipairs(order) do draw_imp(im) end
  draw_hud()
end

return D
