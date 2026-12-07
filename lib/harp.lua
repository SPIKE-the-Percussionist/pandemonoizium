-- pandemoNOIZium :: HELL HARP
-- a warped horror mass hangs over a harp. it lets skulls go, and they fall
-- through 8 strings. every string a skull hits plays its bite at that string's
-- note (bite <-> ringing string). springy strings bounce skulls = repeated notes.
-- imps: the tuner drifts strings, the knife imp cuts them (they grow back),
-- the flicker swats skulls back up from the lip. the rest fall into the mouth:
-- the teeth crunch them and they come back from the mass as new bites.
-- the lower teeth are the 16 bites: their heights are the sample's waveform.
-- upright screen, 64 x 128 (the norns is turned 90 deg clockwise).

local FB = include("lib/fb")
local S

local H = {}

function H.init(fb, snd)
  FB, S = fb, snd
end

-- ---------- layout ----------
local G = 0.12                -- gravity, px per frame per frame (30 fps)
local PTOP, PBOT = 27, 103    -- harp frame
local MT = 106                -- the mouth's upper lip
local TUNE_X1 = 11            -- tuner's shelf (strings 1-2 start after it)
local KNIFE_X0 = 44           -- knife imp's shelf (strings 5-6 end before it)
local function board_x(y) return 47 + (y - PTOP) * 12 // (PBOT - PTOP) end

local STR = {}
for i = 1, 8 do
  local y = 33 + (i - 1) * 9
  STR[i] = {
    y = y,
    x0 = (i <= 2) and (TUNE_X1 + 1) or 7,
    x1 = (i == 5 or i == 6) and (KNIFE_X0 - 1) or (board_x(y) - 1),
    bend = 0, hit = 0, ph = 0,     -- the wobble after a pluck
    cut_t = 0,                     -- seconds left cut (knife imp)
    detune = 0, tune_t = 0,        -- semitones off (tuner), seconds left
    flash = 0,
  }
end
H.STR = STR
H.MT = MT

local CLAWS = { 19, 25, 46 }        -- x where the mass lets skulls go

-- ---------- scales ----------
H.SCALES = { "minor", "phrygian", "harm minor", "hirajoshi", "whole tone", "diminished", "chromatic" }
local SC = {
  { 0, 2, 3, 5, 7, 8, 10 }, { 0, 1, 3, 5, 7, 8, 10 }, { 0, 2, 3, 5, 7, 8, 11 }, { 0, 2, 3, 7, 8 },
  { 0, 2, 4, 6, 8, 10 }, { 0, 2, 3, 5, 6, 8, 9, 11 }, { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 },
}
H.NOTES = { "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B" }

local function p(id) return params:get(id) end

-- semitones from the root for string i: bottom string = root an octave down,
-- climbing the scale to the top string
function H.semi(i)
  local sc = SC[p("harp_scale")] or SC[2]
  local k = 8 - i
  local n = #sc
  return -12 + sc[k % n + 1] + 12 * (k // n) + STR[i].detune
end

local function midicps(m) return 440 * 2 ^ ((m - 69) / 12) end

-- ---------- sprites ----------
local SKULL = FB.sprite({
  ".cfc.", "cfffc", "cffca", "f0c0a", "cfffa", ".a5a.", ".a.a.",
})
local IMP = FB.sprite({
  "9...9.", ".aaa..", "af2aa.", ".a0a..", "..aaa.", ".aaaa.", ".a.a8.", ".a..a.", "a8..a8",
})
H.SKULL = SKULL
local MINI = FB.sprite({ ".c.", "ccc", "c0c", ".c." })

-- ---------- state ----------
H.skulls = {}
H.running = true
H.frame = 0
H.id = 0
H.drop_t = 0
H.bite_flash = {}
H.last_bite = nil
H.msg, H.msg_t = nil, 0
H.gest = { snap = false, tune = false, still = false, feast = false }
H.jaw = 0              -- frames of the jaw snapping shut
H.flick = 0            -- frames of the flicker's swat
H.knife = 0            -- frames of the knife jab
H.tuner = 0            -- frames of the tuner twisting
H.blink = {}           -- eyes blinking
local t_knife, t_tune, t_wobble = 8, 5, 0

-- v0.2.1: the tuner climbs the pillar to the string he picks, cranks its peg,
-- tests it with a soft pluck, then climbs back to his shelf
local TUNER_HOME = 33 + 9 - 8          -- top of his sprite on the shelf (string 2)
local tun = { y = TUNER_HOME, state = "home", i = 2, dir = 1, t = 0, spin = 0 }
H.tun = tun
local function tuner_target(i) return STR[i].y - 6 end

-- v0.2.2: the knife imp does the same: climbs the soundboard to a string,
-- winds up, slashes it (a twang and a spark), and climbs back to his shelf
local KNIFE_HOME = 33 + 5 * 9 - 8       -- top of his sprite on the shelf (string 6)
local knf = { y = KNIFE_HOME, state = "home", i = 6, t = 0, spark = 0, sx = 0 }
H.knf = knf
local function knife_target(i) return STR[i].y - 5 end
local SLASH = 0.7                       -- seconds: wind up, strike, follow through
local STRIKE = 0.25                     -- the moment the blade comes down

function H.say(s, frames) H.msg, H.msg_t = s, frames or 36 end

function H.count()
  local n = 0
  for _, sk in ipairs(H.skulls) do if not sk.doomed then n = n + 1 end end
  return n
end

local function remove(sk)
  for i, s in ipairs(H.skulls) do if s == sk then table.remove(H.skulls, i) return end end
end

local function fresh_bite(except)
  local used, free = {}, {}
  for _, sk in ipairs(H.skulls) do used[sk.bite] = true end
  for b = 1, S.N do if not used[b] and b ~= except then free[#free + 1] = b end end
  if #free == 0 then for b = 1, S.N do if b ~= except then free[#free + 1] = b end end end
  return free[math.random(#free)]
end

local function release(sk, x, y)
  local c = CLAWS[math.random(#CLAWS)]
  sk.state = "fall"
  sk.x = x or (c - 2 + math.random(-1, 1))
  sk.y = y or 22
  sk.vx = (x and 0) or (math.random() - 0.5) * 0.4
  sk.vy = 0.3
  sk.cool = {}
  sk.flicked = false
  sk.plunge = sk.doomed or false
end

-- a new skull. x, y: drop it there (grid); otherwise from the mass's claws
function H.add(bite, x, y)
  if not S.ready then H.say("LOADING") return false end
  if H.count() >= p("harp_skulls") then H.say("FULL") return false end
  H.id = H.id + 1
  local sk = { id = H.id, bite = bite, state = "hold" }
  H.skulls[#H.skulls + 1] = sk
  release(sk, x, y)
  return true
end

function H.add_random() return H.add(fresh_bite()) end

-- ---------- taking skulls away ----------
local function doom(sk)
  if sk.doomed then return end
  sk.doomed = true
  if sk.state == "hold" then remove(sk) else sk.plunge = true end
end

function H.remove_one()
  local pick
  for _, sk in ipairs(H.skulls) do
    if not sk.doomed and (not pick or sk.id > pick.id) then pick = sk end
  end
  if not pick then H.say("NO SKULLS") return false end
  doom(pick)
  H.say("BEGONE")
  return true
end

function H.remove_bite(b)
  local any = false
  for _, sk in ipairs(H.skulls) do
    if sk.bite == b and not sk.doomed then doom(sk); any = true end
  end
  if any then H.say("BEGONE") end
  return any
end

function H.has_bite(b)
  for _, sk in ipairs(H.skulls) do if sk.bite == b and not sk.doomed then return true end end
  return false
end

function H.trim()
  local over = H.count() - p("harp_skulls")
  for _ = 1, over do H.remove_one() end
end

-- the mouth eats everything falling (K1+K3 / grid MOUTH)
function H.feed()
  local n = 0
  for _, sk in ipairs(H.skulls) do
    if sk.state == "fall" then sk.plunge = true; sk.vy = math.max(sk.vy, 2); n = n + 1 end
  end
  H.say(n > 0 and "FEED!" or "HUNGRY")
end

-- ---------- sound ----------
local function pan_of(x) return util.clamp((x - 30) / 26, -1, 1) end
local function ring_secs() return p("harp_ring") end

-- string i is plucked by bite b at x, with strength 0-1
local function pluck(i, b, x, strength, amp)
  local st = STR[i]
  local semi = H.semi(i)
  local ring = ring_secs()
  S.string(b, {
    semi = semi,
    freq = midicps(60 + (p("harp_root") - 1) + semi),
    blend = p("harp_blend"),
    ring = ring,
    dur = util.clamp(ring * 0.6, 0.06, 1.2),
    pan = pan_of(x),
    amp = amp or util.clamp(0.35 + strength * 0.65, 0.3, 1),
  })
  st.bend = util.clamp(1 + strength * 3, 1, 4)
  st.hit = util.clamp(x, st.x0 + 3, st.x1 - 3)
  st.ph = 0
  st.flash = 4
  H.bite_flash[b] = 6
  H.last_bite = b
end

-- grid: play string i by hand at x (when no skull is free to drop)
function H.pluck_by_hand(i, x)
  local b = H.last_bite
  if not b then for _, sk in ipairs(H.skulls) do b = sk.bite break end end
  b = b or 1
  if STR[i].cut_t > 0 or H.gest.snap then return end
  pluck(i, b, x, 0.6)
end

-- grid: drop a skull onto string i at x
function H.drop_at(i, x)
  local y = STR[i].y - 9
  if H.add(fresh_bite(), x - 2, y) then return end
  H.msg_t = 0
  H.pluck_by_hand(i, x)
end

-- ---------- physics ----------
local function is_cut(st) return H.gest.snap or st.cut_t > 0 end

-- v0.4.6 (SPIKE): skulls no longer vanish at the upper fangs. They drop past the lip
-- into the mouth ("sink", drawn behind the fangs), land on the lower teeth, the jaw
-- clamps and the skull SHATTERS into shards that spray and fade ("chew").
-- Still no sound when the teeth get it (v0.2.1 / v0.2.3: SPIKE wants it silent).
H.shards = {}

local function chew(sk)
  sk.state = "sink"
  sk.vy = math.max(sk.vy, 1.5)
  sk.vx = sk.vx * 0.3
end

-- the top of the lower teeth under x0 .. x0+4 (the tallest tooth there)
local function teeth_top(x0)
  local top = 126
  for x = math.floor(x0), math.floor(x0) + 4 do
    local b = (x - 1) // 4 + 1
    if b >= 1 and b <= S.N then
      top = math.min(top, 126 - (2 + math.floor((S.heights[b] or 0) * 9 + 0.5)))
    end
  end
  return top
end

local function shatter(sk)
  sk.state = "chew"
  sk.chew_t = 0.55
  H.jaw = 8
  H.bite_flash[sk.bite] = 8
  local n = sk.doomed and 8 or 16
  for _ = 1, n do
    H.shards[#H.shards + 1] = {
      x = sk.x + math.random() * 4, y = sk.y + 1 + math.random() * 5,
      vx = (math.random() - 0.5) * 4.2, vy = -(0.4 + math.random() * 1.5),
      life = 14 + math.random(10), big = math.random() < 0.4, v = sk.doomed and 6 or ((math.random() < 0.5) and 15 or 11),
    }
  end
end

local function sink(sk)
  sk.vy = sk.vy + G
  sk.x = util.clamp(sk.x + sk.vx, 0, 59)
  sk.y = sk.y + sk.vy
  if sk.y + 7 >= teeth_top(sk.x) then
    sk.y = teeth_top(sk.x) - 7
    shatter(sk)
  end
end

local function shards_tick()
  local keep = {}
  for _, s in ipairs(H.shards) do
    s.vy = s.vy + G * 1.5
    s.x, s.y = s.x + s.vx, s.y + s.vy
    s.vx = s.vx * 0.96
    if s.y > 125 then s.y = 125; s.vy = -s.vy * 0.3; s.vx = s.vx * 0.5 end
    if s.x < 0 or s.x > 63 then s.vx = -s.vx; s.x = util.clamp(s.x, 0, 63) end
    s.life = s.life - 1
    if s.life > 0 then keep[#keep + 1] = s end
  end
  H.shards = keep
end

local function fall(sk)
  local pbot = sk.y + 7
  sk.vy = sk.vy + G
  sk.x = sk.x + sk.vx
  sk.y = sk.y + sk.vy
  sk.vx = sk.vx * 0.995
  for i, c in pairs(sk.cool) do if c > 0 then sk.cool[i] = c - 1 end end

  -- the frame: pillar on the left, the slanted soundboard on the right
  local right = board_x(math.max(PTOP, sk.y + 3)) - 6
  if sk.x < 6 then sk.x = 6; sk.vx = math.abs(sk.vx) * 0.6 end
  if sk.x > right then sk.x = right; sk.vx = -math.abs(sk.vx) * 0.6 end
  -- the underside of the mass: big springs bounce off it instead of flying off screen
  if sk.y < 20 and sk.vy < 0 then sk.y = 20; sk.vy = math.abs(sk.vy) * 0.3 end

  local cx, bot = sk.x + 2, sk.y + 7
  if not sk.plunge and sk.vy > 0 then
    for i, st in ipairs(STR) do
      if pbot <= st.y and bot >= st.y and cx >= st.x0 and cx <= st.x1 and (sk.cool[i] or 0) <= 0 and not is_cut(st) then
        local speed = sk.vy
        local rnd = H.gest.still and 0 or p("harp_scatter")
        -- v0.2.1 random bounce: now and then a skull slips past a string without a sound
        if math.random() < rnd * 0.15 then
          sk.cool[i] = 10
          break
        end
        pluck(i, sk.bite, cx, util.clamp(speed / 3, 0, 1))
        local rest = H.gest.still and 0 or (0.15 + 0.6 * p("harp_tension"))
        local nv = speed * rest
        -- ...bounces come off a little higher or lower, and kick sideways
        -- (never more than 85% of the hit, so even the springiest harp lets skulls down)
        nv = math.min(nv * (1 + (math.random() - 0.35) * rnd * 0.9), speed * 0.85)
        local kick = (math.random() - 0.5) * rnd * 2.6
        -- ...and sometimes the string springs it way back up, past the strings above
        if math.random() < rnd * 0.08 and speed > 1.2 then
          nv = 2.6 + math.random() * 1.8
          kick = kick * 1.5
        end
        if nv >= 0.75 then
          sk.y = st.y - 7
          sk.vy = -nv
          sk.vx = sk.vx * 0.6 + kick
        else
          sk.cool[i] = 10     -- too soft to bounce: it slips through
          sk.vy = speed * 0.7
          sk.vx = sk.vx + kick * 0.5
        end
        break
      end
    end
  end

  -- the flicker on the lip swats some skulls back up
  if sk.vy < 0 and sk.y < MT - 40 then sk.flicked = false end
  if not sk.plunge and not sk.flicked and bot >= MT - 9 and sk.vy > 0 then
    sk.flicked = true
    if not H.gest.feast and cx >= 20 and cx <= 44 and math.random() < p("harp_guard") then
      sk.vy = -(3.6 + math.random() * 1.4)
      sk.vx = (math.random() - 0.5) * 1.6
      sk.y = MT - 16
      H.flick = 6
      S.click(sk.bite, 0.7, pan_of(cx))
      return
    end
  end

  if bot >= MT + 4 then chew(sk) end
end

-- the knife comes down: the string twangs one last time and snaps where he cut it
function H.knife_cut(i)
  local st = STR[i]
  local x = knf.sx - 6
  if not is_cut(st) then
    local b = H.last_bite
    if not b then for _, sk in ipairs(H.skulls) do b = sk.bite break end end
    -- v0.2.3: its own level (PARAMS > hell harp > knife twang). 65% = about as loud as
    -- a hard skull hit, 100% = half as loud again, 0 = a silent cut
    local tw = p("harp_twang") * 1.5
    if b and tw > 0 then pluck(i, b, x, 0.9, tw) end
  end
  st.cut_t = 3 + math.random() * 2
  st.cut_x = util.clamp(x, st.x0 + 7, st.x1 - 2)
  knf.spark = 6
  H.knife = 8
end

-- the tuner starts cranking: the string goes off by a semitone and he tests it
function H.tune_start()
  local st = STR[tun.i]
  st.detune = tun.dir
  st.tune_t = 4 + 1.2
  H.tuner = 36
  H.tune_test()
end

function H.tune_test()
  local st = STR[tun.i]
  if is_cut(st) then return end
  local b = H.last_bite
  if not b then for _, sk in ipairs(H.skulls) do b = sk.bite break end end
  if b then pluck(tun.i, b, st.x0 + 4, 0.15) end
end

-- ---------- per frame ----------
function H.tick(dt)
  H.frame = H.frame + 1
  if H.msg_t > 0 then H.msg_t = H.msg_t - 1 end
  for _, k in ipairs({ "jaw", "flick", "knife", "tuner" }) do if H[k] > 0 then H[k] = H[k] - 1 end end
  for b, v in pairs(H.bite_flash) do if v > 0 then H.bite_flash[b] = v - 1 end end
  -- strings settle
  for _, st in ipairs(STR) do
    if st.bend > 0 then
      st.ph = st.ph + 1
      st.bend = st.bend * 0.88
      if st.bend < 0.3 then st.bend = 0 end
    end
    if st.flash > 0 then st.flash = st.flash - 1 end
  end
  -- eyes blink now and then
  for e = 1, 3 do
    local b = H.blink[e] or 0
    if b > 0 then H.blink[e] = b - 1 elseif math.random() < 0.006 then H.blink[e] = 5 end
  end
  -- the mouth finishes chewing even when stopped
  local list = {}
  for i, sk in ipairs(H.skulls) do list[i] = sk end
  shards_tick()
  for _, sk in ipairs(list) do
    if sk.state == "sink" then sink(sk) end
    if sk.state == "chew" then
      sk.chew_t = sk.chew_t - dt
      if sk.chew_t <= 0 then
        if sk.doomed then remove(sk)
        else
          if p("reborn") == 1 then sk.bite = fresh_bite(sk.bite) end
          sk.state = "hold"
        end
      end
    end
  end
  if not H.running then return end

  -- string timers: cuts grow back, detunes settle
  for _, st in ipairs(STR) do
    if st.cut_t > 0 then st.cut_t = math.max(0, st.cut_t - dt); if st.cut_t == 0 then st.flash = 6 end end
    if st.tune_t > 0 then st.tune_t = math.max(0, st.tune_t - dt); if st.tune_t == 0 and not H.gest.tune then st.detune = 0 end end
  end
  -- the knife imp
  if knf.spark > 0 then knf.spark = knf.spark - 1 end
  if knf.state == "home" and not H.gest.snap then
    t_knife = t_knife - dt
    if t_knife <= 0 then
      t_knife = 6 + math.random() * 8
      knf.i = math.random(1, 8)
      knf.state = "go"
    end
  elseif knf.state == "go" or knf.state == "back" then
    local target = (knf.state == "go") and knife_target(knf.i) or KNIFE_HOME
    local d = target - knf.y
    if math.abs(d) <= 1.5 then
      knf.y = target
      if knf.state == "go" then knf.state = "slash"; knf.t = 0; knf.cut = false
      else knf.state = "home" end
    else
      knf.y = knf.y + ((d > 0) and 1.5 or -1.5)
    end
  elseif knf.state == "slash" then
    knf.t = knf.t + dt
    if not knf.cut and knf.t >= STRIKE then
      knf.cut = true
      H.knife_cut(knf.i)
    end
    if knf.t >= SLASH then knf.state = "back" end
  end
  -- the tuner
  if tun.state == "home" and not H.gest.tune then
    t_tune = t_tune - dt
    if t_tune <= 0 then
      t_tune = 5 + math.random() * 7
      tun.i = math.random(1, 8)
      tun.dir = (math.random() < 0.5) and -1 or 1
      tun.state = (tun.i == 2) and "twist" or "go"
      if tun.state == "twist" then tun.t = 1.2; H.tune_start() end
    end
  elseif tun.state == "go" or tun.state == "back" then
    local target = (tun.state == "go") and tuner_target(tun.i) or TUNER_HOME
    local d = target - tun.y
    if math.abs(d) <= 1.5 then
      tun.y = target
      if tun.state == "go" then tun.state = "twist"; tun.t = 1.2; H.tune_start()
      else tun.state = "home" end
    else
      tun.y = tun.y + ((d > 0) and 1.5 or -1.5)
    end
  elseif tun.state == "twist" then
    tun.t = tun.t - dt
    tun.spin = tun.spin + 1
    if tun.t <= 0 then
      H.tune_test()
      tun.state = (tun.i == 2) and "home" or "back"
    end
  end
  -- TUNE gesture: every string wanders
  if H.gest.tune then
    t_wobble = t_wobble - dt
    if t_wobble <= 0 then
      t_wobble = 0.5
      for _, st in ipairs(STR) do st.detune = math.random(-1, 1) end
      H.tuner = 6
    end
  end

  -- the mass lets the next skull go
  H.drop_t = H.drop_t + dt
  if H.drop_t >= H.drop_secs() then
    local held
    for _, sk in ipairs(H.skulls) do
      if sk.state == "hold" and (not held or sk.id < held.id) then held = sk end
    end
    if held then release(held); H.drop_t = 0 else H.drop_t = H.drop_secs() end
  end

  for _, sk in ipairs(list) do
    if sk.state == "fall" then fall(sk) end
  end
end

-- drop TIME, 0-1 -> 0.25 s (all the way down) ... 10 s (all the way up, v0.2.2)
function H.drop_secs() return 0.25 * (40 ^ p("harp_drop")) end

function H.untune()
  for _, st in ipairs(STR) do if st.tune_t <= 0 then st.detune = 0 end end
end

-- ---------- start / stop / reset ----------
function H.reset()
  H.skulls = {}
  H.bite_flash = {}
  H.last_bite = nil
  H.drop_t = 0
  H.jaw, H.flick, H.knife, H.tuner = 0, 0, 0, 0
  H.shards = {}
  for _, st in ipairs(STR) do st.bend, st.cut_t, st.detune, st.tune_t, st.flash = 0, 0, 0, 0, 0 end
  t_knife, t_tune = 6 + math.random() * 4, 3 + math.random() * 3
  tun.y, tun.state, tun.i, tun.t, tun.spin = TUNER_HOME, "home", 2, 0, 0
  knf.y, knf.state, knf.i, knf.t, knf.spark = KNIFE_HOME, "home", 6, 0, 0
end

function H.start()
  H.reset()
  local n = math.min(p("harp_start"), p("harp_skulls"))
  for _ = 1, n do
    H.id = H.id + 1
    H.skulls[#H.skulls + 1] = { id = H.id, bite = fresh_bite(), state = "hold" }
  end
  H.drop_t = H.drop_secs() * 0.7    -- the first one falls straight away
end

-- ---------- drawing ----------
local bg = nil
local EYES = { { 14, 12 }, { 37, 14 }, { 55, 11 } }

local function draw_bg()
  FB.clear()
  local px = FB.px
  local seed = 7
  local function rnd() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
  -- the mass: dark and shapeless, only the eyes stand out
  local depth = {}
  for x = 0, 63 do
    depth[x] = math.floor(16 + 5 * math.sin(x * 0.21 + 0.5) + 3 * math.sin(x * 0.57 + 2) + 2 * math.sin(x * 1.7))
  end
  for x = 0, 63 do
    for y = 7, depth[x] do
      local n = (math.sin(x * 0.9 + y * 0.7) + math.sin(x * 0.3 - y * 1.1)) * 0.5
      local v = (n < -0.3) and 1 or ((n < 0.4) and 2 or 3)
      if depth[x] - y <= 1 then v = 2 end
      px(x, y, v)
    end
    if rnd() < 0.35 then px(x, depth[x], 4) end
  end
  for _, x in ipairs({ 6, 17, 31, 39, 52, 60 }) do
    local n = 2 + math.floor(rnd() * 5)
    FB.vline(x, depth[x] + 1, depth[x] + n, 2); px(x, depth[x] + n + 1, 5)
  end
  for _, e in ipairs(EYES) do
    local x, y = e[1], e[2]
    FB.hline(x - 2, x + 2, y - 1, 6); FB.hline(x - 3, x + 3, y, 13); FB.hline(x - 2, x + 2, y + 1, 8)
    px(x, y, 0); px(x - 1, y, 0); px(x + 2, y - 1, 15)
  end
  for _, e in ipairs({ { 5, 10 }, { 24, 9 }, { 29, 15 }, { 45, 10 }, { 49, 16 }, { 61, 13 }, { 20, 16 } }) do
    px(e[1], e[2], 13); px(e[1] + 1, e[2], 6)
  end
  for _, c in ipairs(CLAWS) do
    local d = (c < 32) and ((c < 22) and -1 or 1) or 1
    local y0 = depth[c]
    FB.line(c, y0, c + d, y0 + 3, 6); FB.line(c + d, y0 + 3, c + d * 2, y0 + 4, 9)
    px(c + d * 2, y0 + 5, 13)
  end

  -- the harp: vertebrae pillar, slanted soundboard, curled neck, clawed foot
  for y = PTOP, PBOT do
    local seg = (y - PTOP) % 4
    local w = ({ 2, 3, 3, 1 })[seg + 1]
    for x = 1, 1 + w do px(x, y, (x < w + 1) and ({ 9, 7, 6, 3 })[seg + 1] or 4) end
    px(0, y, 2)
  end
  for y = PTOP, PBOT do
    local bx = board_x(y)
    px(bx, y, 10); px(bx + 1, y, 7); px(bx + 2, y, 5)
    if y % 5 == 0 then px(bx + 3, y, 6); px(bx + 4, y, 4) end
  end
  for x = 2, 47 do
    local y = PTOP - math.floor(3 * math.sin((x - 2) / 46 * math.pi))
    px(x, y, 8); px(x, y + 1, 4)
  end
  local fx = board_x(PBOT)
  FB.line(fx, PBOT, fx - 3, PBOT + 2, 8); FB.line(fx + 1, PBOT, fx + 4, PBOT + 2, 8)
  -- the imps' shelves
  local function shelf(x0, x1, y, sx, sy)
    FB.hline(x0, x1, y + 1, 12); FB.hline(x0, x1, y + 2, 6)
    FB.line(sx, sy, (sx < x1) and x1 or x0, y + 2, 7)
  end
  shelf(4, TUNE_X1, STR[2].y, 4, STR[2].y + 7)
  shelf(KNIFE_X0, board_x(STR[6].y) - 1, STR[6].y, board_x(STR[6].y + 7), STR[6].y + 7)
  -- tuning pegs
  for _, st in ipairs(STR) do FB.hline(st.x0 - 3, st.x0 - 1, st.y, 12); px(st.x0 - 2, st.y - 1, 14) end

  -- the mouth: lips and the fixed upper fangs
  for x = 0, 63 do
    local lip = MT + (((x // 5) % 2 == 1) and 1 or 0)
    px(x, lip, 7); px(x, lip + 1, 5)
    px(x, 127, 4)
  end
  local function fang(x, y, h, w)
    for k = 0, h - 1 do
      local half = math.max(0, (w - 1) * (h - k) // (2 * h))
      for xx = x - half, x + half do px(xx, y + k, (xx == x - half) and 7 or 10) end
    end
  end
  for _, f in ipairs({ { 3, 6, 2 }, { 10, 4, 2 }, { 16, 7, 2 }, { 23, 4, 1 }, { 34, 3, 1 }, { 41, 7, 2 }, { 48, 4, 2 }, { 54, 6, 2 }, { 61, 4, 1 } }) do
    fang(f[1], MT + 2, f[2], f[3] * 2 + 1)
  end
  FB.hline(0, 63, 6, 3)
  bg = FB.save()
end

local function draw_string(i, st)
  local v = (st.flash > 0) and 15 or ((i % 2 == 0) and 9 or 10)
  if st.detune ~= 0 then v = (H.frame // 4 % 2 == 0) and 12 or 7 end   -- out of tune: it shimmers
  if is_cut(st) then
    local a = st.x0 + (st.x1 - st.x0) // 3
    local b = st.x0 + 2 * (st.x1 - st.x0) // 3
    if st.cut_t > 0 and st.cut_x and not H.gest.snap then
      -- snapped where the knife went in: the long piece curls back, a stub stays
      a, b = st.cut_x - 6, st.cut_x + 1
    end
    FB.hline(st.x0, a, st.y, 6); FB.px(a + 1, st.y + 1, 4); FB.px(a + 2, st.y + 2, 2)
    FB.hline(b, st.x1, st.y, 6); FB.px(b - 1, st.y + 1, 4); FB.px(b - 2, st.y + 2, 2)
    return
  end
  if st.bend > 0 then
    local amp = st.bend * math.cos(st.ph * 1.3)
    local hit = st.hit
    for x = st.x0, st.x1 do
      local t = (x <= hit) and ((x - st.x0) / math.max(1, hit - st.x0)) or ((st.x1 - x) / math.max(1, st.x1 - hit))
      FB.px(x, st.y + math.floor(amp * t + 0.5), v)
    end
    if st.bend > 1.2 then for x = st.x0, st.x1, 2 do FB.max(x, st.y - 2, 3) end end   -- ringing
  else
    FB.hline(st.x0, st.x1, st.y, v)
  end
end

local function draw_imps()
  -- tuner: on his shelf, or clinging to the pillar on his way to a peg
  local home = (tun.state == "home") or (tun.i == 2 and tun.state == "twist")
  -- away from home he hangs just off the pillar, facing the pegs
  local tx = home and 4 or 7
  local flip = not home
  local ty = math.floor(tun.y + 0.5)
  local climb = (tun.state == "go" or tun.state == "back") and ((H.frame // 4) % 2) or 0
  FB.outline(IMP, tx + climb, ty, flip); FB.draw(IMP, tx + climb, ty, flip)
  local st = STR[tun.i]
  local pegx, pegy = st.x0 - 2, st.y
  if tun.state == "twist" then
    -- his arm on the peg, the peg spinning round
    if flip then FB.line(tx, ty + 4, pegx + 1, pegy - 1, 10)
    else FB.line(tx + 5, ty + 4, pegx, pegy - 1, 10) end
    local ph = (tun.spin // 3) % 4
    FB.hline(pegx - 1, pegx + 1, pegy, 2)
    if ph == 0 then FB.hline(pegx - 1, pegx + 1, pegy, 15)
    elseif ph == 1 then FB.px(pegx - 1, pegy + 1, 15); FB.px(pegx, pegy, 15); FB.px(pegx + 1, pegy - 1, 15)
    elseif ph == 2 then FB.vline(pegx, pegy - 1, pegy + 1, 15)
    else FB.px(pegx - 1, pegy - 1, 15); FB.px(pegx, pegy, 15); FB.px(pegx + 1, pegy + 1, 15) end
    -- sharp or flat, popping up over his head
    local sx, sy = tx + 1, ty - 7 - ((tun.spin // 6) % 2)
    for yy = sy - 1, sy + 5 do FB.hline(sx - 1, sx + 5, yy, 0) end      -- dark backing so it reads
    if tun.dir > 0 then
      FB.vline(sx + 1, sy, sy + 4, 14); FB.vline(sx + 3, sy, sy + 4, 14)
      FB.hline(sx, sx + 4, sy + 1, 14); FB.hline(sx, sx + 4, sy + 3, 14)    -- #
    else
      FB.vline(sx + 1, sy, sy + 4, 14); FB.hline(sx + 2, sx + 3, sy + 2, 14)
      FB.px(sx + 3, sy + 3, 14); FB.hline(sx + 2, sx + 3, sy + 4, 14)       -- b
    end
  elseif home and H.gest.tune then
    -- TUNE gesture: he's frantic on his shelf
    FB.line(tx + 5, ty + 4, TUNE_X1 - 1, STR[2].y - 1 - (H.frame // 2) % 2, 12)
  else
    FB.line(tx + 5, ty + 5, tx + 6, ty + 8, 9)   -- arm resting
  end
  -- knife imp: on his shelf, or hanging off the soundboard on his way to a string
  local khome = knf.state == "home"
  local ky0 = math.floor(knf.y + 0.5)
  local sx = khome and (KNIFE_X0 + 1) or (board_x(ky0 + 4) - 7)
  local kclimb = (knf.state == "go" or knf.state == "back") and ((H.frame // 4) % 2) or 0
  sx = sx + kclimb
  knf.sx = sx
  FB.outline(IMP, sx, ky0, true); FB.draw(IMP, sx, ky0, true)
  -- the knife: held out, raised for the wind-up, slashed down through the string
  local j, dy = 0, 0
  if knf.state == "slash" then
    if knf.t < STRIKE then dy = -2                    -- wind up
    elseif knf.t < STRIKE + 0.2 then j, dy = -3, 2     -- the slash
    else j, dy = -1, 1 end                             -- follow through
  elseif khome and H.gest.snap then
    local on = (H.frame // 3) % 2 == 0                 -- SNAP: hacking away
    j, dy = on and -3 or 0, on and 2 or -2
  end
  local ky = ky0 + 3 + dy
  FB.px(sx + 1, ky0 + 3, 10); FB.px(sx, ky0 + 3 + ((dy > 0) and 1 or ((dy < 0) and -1 or 0)), 10)
  FB.px(sx - 1 + j, ky, 6); FB.px(sx - 2 + j, ky, 7)
  FB.px(sx - 3 + j, ky - 1, 9); FB.px(sx - 3 + j, ky + 1, 9); FB.px(sx - 3 + j, ky, 8)
  FB.px(sx - 4 + j, ky, 13); FB.px(sx - 5 + j, ky + 1, 13); FB.px(sx - 6 + j, ky + 1, 13)
  FB.px(sx - 7 + j, ky, 13); FB.px(sx - 8 + j, ky - 1, (H.knife > 0) and 15 or 14)
  FB.px(sx - 5 + j, ky, 6); FB.px(sx - 6 + j, ky, 6)
  -- spark where the blade went through
  if knf.spark > 0 then
    local st = STR[knf.i]
    local cx = st.cut_x or (sx - 6)
    local r = 7 - knf.spark
    FB.px(cx - r, st.y - r, 15); FB.px(cx + r, st.y - r, 12); FB.px(cx - r, st.y + r, 12); FB.px(cx + r, st.y + r, 15)
    if knf.spark > 3 then FB.px(cx, st.y, 15) end
  end
  -- the flicker on the lip: arm up when he swats
  local fy = MT - 9
  FB.outline(IMP, 29, fy, false); FB.draw(IMP, 29, fy, false)
  if H.flick > 0 then
    FB.line(34, fy + 3, 36, fy - 3, 12); FB.px(37, fy - 4, 15); FB.px(35, fy - 4, 15)
  else
    FB.line(34, fy + 3, 37, fy - 1, 10); FB.px(38, fy - 2, 13); FB.px(36, fy - 2, 13)
  end
end

local function draw_teeth()
  local lift = (H.jaw > 0) and 3 or 0
  for b = 1, S.N do
    local x = (b - 1) * 4 + 1
    local h = 2 + math.floor((S.heights[b] or 0) * 9 + 0.5)
    local v = 6
    if H.has_bite(b) then v = 12 end
    if (H.bite_flash[b] or 0) > 0 or b == H.last_bite and (H.bite_flash[b] or 0) > 0 then v = 15 end
    local lean = b % 2
    for k = 0, h - 1 do
      local y = 126 - k - lift
      local t = k / h
      if t < 0.35 then
        FB.px(x, y, v); FB.px(x + 1, y, v); FB.px(x + 2, y, math.max(1, v - 4))
      elseif t < 0.7 then
        FB.px(x + lean, y, v); FB.px(x + 1 + lean, y, math.max(1, v - 4))
      else
        FB.px(x + 1 + lean, y, v)
      end
    end
    if b == H.last_bite then FB.px(x + 1 + lean, 126 - h - lift, 9) end
  end
end

local function draw_hud()
  local left
  if H.msg_t > 0 and H.msg then left = H.msg
  elseif S.loading then left = "LOADING"
  elseif not H.running then left = "II HARP"
  else left = "HARP" end
  FB.text(left, 1, 0, 15)
  FB.text(string.format("%02d", H.count()), 56, 0, 12)
  FB.draw(MINI, 51, 1)
end

function H.draw()
  if not bg then draw_bg() end
  FB.load(bg)
  -- blinking eyes
  for e, pos in ipairs(EYES) do
    if (H.blink[e] or 0) > 0 then
      FB.hline(pos[1] - 3, pos[1] + 3, pos[2], 3); FB.hline(pos[1] - 2, pos[1] + 2, pos[2] + 1, 2)
    end
  end
  for i, st in ipairs(STR) do draw_string(i, st) end
  -- a skull waiting in the claws
  for _, sk in ipairs(H.skulls) do
    if sk.state == "hold" then
      local c = CLAWS[(sk.id % #CLAWS) + 1]
      FB.draw(SKULL, c - 2, 17, false, function(v) return math.max(1, v // 3) end)
      break
    end
  end
  draw_imps()
  for _, sk in ipairs(H.skulls) do
    if sk.state == "fall" then
      FB.outline(SKULL, sk.x, sk.y)
      if sk.doomed then
        FB.draw(SKULL, sk.x, sk.y, false, function(v) return math.max(1, v // 3) end)
      else
        FB.draw(SKULL, sk.x, sk.y)
      end
    elseif sk.state == "sink" then
      -- dropping between the upper fangs onto the lower teeth
      FB.outline(SKULL, sk.x, sk.y)
      if sk.doomed then
        FB.draw(SKULL, sk.x, sk.y, false, function(v) return math.max(1, v // 3) end)
      else
        FB.draw(SKULL, sk.x, sk.y)
      end
    end
  end
  draw_teeth()
  -- shards of shattered skulls spraying out of the jaws, fading (over the teeth)
  for _, s in ipairs(H.shards) do
    local x, y = math.floor(s.x + 0.5), math.floor(s.y + 0.5)
    local v = math.max(1, math.min(s.v, s.life))
    FB.px(x, y, v)
    if s.big then FB.px(x + 1, y, math.max(1, v - 3)) end
  end
  draw_hud()
end

return H
