-- pandemoNOIZium :: HELL TOWER
-- the Prince juggles skulls on his balcony. every catch plays that skull's bite:
-- the skulls in the air are the loop. now and then he drops one; it tumbles down
-- the tower, the imps fork it (and change it) and flick it back up to him, or it
-- lands in the pit, burns away bit by bit and is reborn clean at the top.
-- upright screen, 64 x 128 (the norns is turned 90 deg clockwise).

-- FB (the frame buffer) and S (the sound) are shared with the main script:
-- T.init() hands them over. (fb is included here too, but only to build sprites.)
local FB = include("lib/fb")
local S

local T = {}

function T.init(fb, snd)
  FB, S = fb, snd
end

local G = 0.15            -- gravity, px per frame per frame (30 fps)
local OY = 7              -- the Prince is drawn 7 px lower than his sketch
local HANDS = { { 18, 21 }, { 46, 21 } }
local PIT_TOP = 108
local REST_Y = 111        -- where a skull lies in the pit (top of the skull)

-- ledges: top y, x from, x to
local LEDGES = {
  { 47, 16, 47 },                     -- the Prince's balcony
  { 70, 5, 22 }, { 70, 41, 58 },      -- floor 2
  { 92, 20, 43 },                     -- floor 3 centre
  { 92, 5, 10 }, { 92, 53, 58 },      -- floor 3 wall perches
}

-- the imps: where they stand, which way they face, what their fork does
local IMPS = {
  { x = 8, y = 61, flip = false, fx = 14, effect = "down" },   -- an octave down
  { x = 50, y = 61, flip = true, fx = 49, effect = "up" },     -- a fifth up
  { x = 22, y = 83, flip = false, fx = 28, effect = "stut" },  -- stutter
  { x = 36, y = 83, flip = true, fx = 35, effect = "chop" },   -- chop shorter
}
for _, imp in ipairs(IMPS) do imp.ty = imp.y - 6; imp.jab = 0 end
T.IMPS = IMPS

-- ---------- sprites ----------
local SKULL = FB.sprite({
  ".cfc.",
  "cfffc",
  "cffca",
  "f0c0a",
  "cfffa",
  ".a5a.",
  ".a.a.",
})
local IMP = FB.sprite({
  "9...9.",
  ".aaa..",
  "af2aa.",
  ".a0a..",
  "..aaa.",
  ".aaaa.",
  ".a.a8.",
  ".a..a.",
  "a8..a8",
})
local HEAD = FB.sprite({
  "..........9..9",
  ".........9..9.",
  ".........a9a9.",
  "......abbdddba",
  "....abbbddddbb",
  "...abb0f0bbbbb",
  "..abbb000bbbba",
  "aabbbbbbbbbba.",
  "ab..abbbbba...",
  "a....8aaa8....",
  "5.............",
  ".5............",
})
local FLAME = FB.sprite({
  "...f....",
  "..fd....",
  "..dd..f.",
  ".dba.fd.",
  ".ba8.db.",
  "ba86dba8",
  "a8648a86",
  "86426864",
  "64214642",
})
T.SKULL = SKULL

-- ---------- state ----------
T.skulls = {}
T.step = 0           -- juggle steps so far
T.sched = {}         -- sched[step] = skull landing in a hand on that step
T.step_beat = 0      -- clock beat of the last step
T.frac = 0           -- how far we are into the current step (0-1)
T.running = true
T.frame = 0
T.next_hand = 1
T.last_bite = nil
T.bite_flash = {}
T.hand_flash = { 0, 0 }
T.eye_flash = 0
T.flash = { strike = 0, mangle = 0, drop = 0, catch = 0 }
T.msg, T.msg_t = nil, 0
T.burn_mult = 1      -- INFERNO / burn the pit
T.id = 0
local bg = nil

-- ---------- helpers ----------
local function p(id) return params:get(id) end
local function pan_of(x) return util.clamp((x + 2 - 32) / 28, -1, 1) end
local function lerp(a, b, t) return a + (b - a) * t end

function T.say(s, frames)
  T.msg, T.msg_t = s, frames or 36
end

function T.step_beats()
  -- beats per step: 1/2, 1/2T, 1/4, 1/4T, 1/8, 1/8T, 1/16, 1/16T
  return ({ 2, 4 / 3, 1, 2 / 3, 1 / 2, 1 / 3, 1 / 4, 1 / 6 })[p("catch_speed")] or 0.5
end

function T.burn_time()
  -- burn rate 0 = 20 s, 0.5 = 4 s, 1 = 0.8 s
  return 20 * (0.04 ^ (1 - p("burn_rate")))   -- v0.4.6: burn time, up = longer
end

-- skulls in play (ones on their way out don't count)
function T.count()
  local n = 0
  for _, sk in ipairs(T.skulls) do if not sk.doomed then n = n + 1 end end
  return n
end

local function juggled()
  local n = 0
  for _, sk in ipairs(T.skulls) do if sk.state == "juggle" then n = n + 1 end end
  return n
end
T.juggled = juggled

local function remove(sk)
  for i, s in ipairs(T.skulls) do
    if s == sk then table.remove(T.skulls, i) return end
  end
end

-- the next free step at or after n
local function free_step(n)
  while T.sched[n] do n = n + 1 end
  return n
end

-- ---------- the gestures (set by the grid) ----------
T.gest = { fumble = false, steady = false, rev = false, inferno = false }

-- v0.1.7: the clumsiness control (0-1) -> chance the Prince drops a catch.
-- the first 80% of the turn covers 0-45% (where you can still hear a juggle),
-- the last 20% tips over, faster and faster, to 100%: total butterfingers.
function T.clumsy_chance(k)
  k = util.clamp(k or 0, 0, 1)
  if k <= 0.8 then return k / 0.8 * 0.45 end
  local t = (k - 0.8) / 0.2
  return 0.45 + 0.55 * t * t
end

-- and back: the control setting that gives a drop chance (for the grid fader)
function T.clumsy_knob(c)
  if c <= 0.45 then return c / 0.45 * 0.8 end
  return 0.8 + 0.2 * math.sqrt((c - 0.45) / 0.55)
end

local function clumsiness()
  if T.gest.fumble then return 1 end
  if T.gest.steady then return 0 end
  return T.clumsy_chance(p("clumsy"))
end

-- ---------- juggling ----------
-- into the juggle: from a point (top of the screen, a hand, mid-air) to a hand
local function toss_in(sk, x, y)
  sk.state = "juggle"
  sk.fx, sk.fy = x, y
  sk.to = T.next_hand
  T.next_hand = 3 - T.next_hand
  sk.launch = T.step
  sk.land = free_step(T.step + 2)
  T.sched[sk.land] = sk
end

-- a new skull (grid / K3 / reborn): it drops in from above
local function enter(sk)
  toss_in(sk, 22 + math.random(0, 20), -10)
end

function T.add(bite)
  if not S.ready then T.say("LOADING") return false end
  if T.count() >= p("max_skulls") then
    if p("when_full") == 2 then
      -- drop the oldest juggled skull to make room
      local oldest
      for _, sk in ipairs(T.skulls) do
        if sk.state == "juggle" and (not oldest or sk.id < oldest.id) then oldest = sk end
      end
      if oldest then T.doom(oldest) else T.say("FULL") return false end
    else
      T.say("FULL")
      return false
    end
  end
  T.id = T.id + 1
  local sk = { id = T.id, bite = bite, semi = 0, stut = 0, chop = 0, x = 30, y = -10, vx = 0, vy = 0,
    cd = 0, nostrike = 0, nocatch = 0 }
  T.skulls[#T.skulls + 1] = sk
  enter(sk)
  return true
end

-- a random bite, preferring ones not already in play
local function fresh_bite(except)
  local used, free = {}, {}
  for _, sk in ipairs(T.skulls) do used[sk.bite] = true end
  for b = 1, S.N do if not used[b] and b ~= except then free[#free + 1] = b end end
  if #free == 0 then for b = 1, S.N do if b ~= except then free[#free + 1] = b end end end
  return free[math.random(#free)]
end

function T.add_random()
  return T.add(fresh_bite())
end

-- ---------- taking skulls away ----------
-- a doomed skull is let go: the Prince won't catch it, the imps won't fork it,
-- and when it has burned down in the pit it is gone for good.
local function doom(sk)
  if sk.doomed then return end
  sk.doomed = true
  if sk.state == "juggle" then T.drop(sk) end
end

T.doom = doom

-- take one away: the newest one in the air (else the newest at all)
function T.remove_one()
  local pick
  for _, sk in ipairs(T.skulls) do
    if not sk.doomed and sk.state == "juggle" and (not pick or sk.id > pick.id) then pick = sk end
  end
  if not pick then
    for _, sk in ipairs(T.skulls) do
      if not sk.doomed and (not pick or sk.id > pick.id) then pick = sk end
    end
  end
  if not pick then T.say("NO SKULLS") return false end
  doom(pick)
  T.say("BEGONE")
  return true
end

-- take away every skull playing bite b (a grid press on a lit bite)
function T.remove_bite(b)
  local any = false
  for _, sk in ipairs(T.skulls) do
    if sk.bite == b and not sk.doomed then doom(sk); any = true end
  end
  if any then T.say("BEGONE") end
  return any
end

function T.has_bite(b)
  for _, sk in ipairs(T.skulls) do if sk.bite == b and not sk.doomed then return true end end
  return false
end

-- max skulls turned down below what's in play: the newest extras are let go
function T.trim()
  local over = T.count() - p("max_skulls")
  for _ = 1, over do T.remove_one() end
end

-- where a juggled skull is now (top-left of its sprite)
local function juggle_pos(sk)
  local span = math.max(sk.land - sk.launch, 1)
  local t = util.clamp((T.step - sk.launch + T.frac) / span, 0, 1)
  local h = HANDS[sk.to]
  local tx, ty = h[1] - 2, h[2] - 8
  local fx, fy = sk.fx, sk.fy
  local x = lerp(fx, tx, t)
  local y = lerp(fy, ty, t)
  -- arc height: throw height, longer flights go higher, never above the HUD
  local H = (4 + 10 * p("throw")) * math.sqrt(math.min(span, 6) / 3)
  H = math.min(H, math.max(0, math.min(fy, ty) - 8))
  y = y - H * 4 * t * (1 - t)
  return x, y, t
end
T.juggle_pos = juggle_pos

-- how long a catch rings: throw height sets the note length
local function gate()
  local sb = T.step_beats() * clock.get_beat_sec()
  return sb * lerp(0.3, 3, p("throw"))
end

local function play(sk, pan, extra)
  local o = { semi = sk.semi, chop = sk.chop, pan = pan, rev = T.gest.rev, dur = gate() }
  if extra then for k, v in pairs(extra) do o[k] = v end end
  S.stutter(sk.bite, o, sk.stut)
  T.last_bite = sk.bite
  T.bite_flash[sk.bite] = 6
end

local function catch(sk)
  local hand = sk.to
  T.hand_flash[hand] = 5
  T.eye_flash = 4
  T.flash.catch = 1
  play(sk, hand == 1 and -0.6 or 0.6)
  if math.random() < clumsiness() then
    T.drop(sk, hand)
  else
    local n = juggled()
    local flight = math.max(2, n)
    local h = HANDS[hand]
    sk.fx, sk.fy = h[1] - 2, h[2] - 8
    sk.to = 3 - hand
    sk.launch = T.step
    sk.land = free_step(T.step + flight)
    T.sched[sk.land] = sk
  end
end

-- one juggle step (from the clock)
function T.on_step()
  T.step = T.step + 1
  T.step_beat = clock.get_beats()
  T.frac = 0
  local sk = T.sched[T.step]
  T.sched[T.step] = nil
  if sk and sk.state == "juggle" and sk.land == T.step then catch(sk) end
end

-- ---------- dropping and falling ----------
function T.drop(sk, hand)
  -- leave the juggle (free its landing step)
  if sk.state == "juggle" and T.sched[sk.land] == sk then T.sched[sk.land] = nil end
  local x, y
  if hand then
    x, y = HANDS[hand][1] - 2, HANDS[hand][2] - 8
  else
    x, y = juggle_pos(sk)
    hand = (x + 2 < 32) and 1 or 2
  end
  sk.state = "fall"
  sk.x, sk.y = x, y
  local out = hand == 1 and -1 or 1
  sk.vx = out * (0.4 + math.random() * 0.7)
  sk.vy = -1.2
  sk.nostrike = 0
  sk.nocatch = 25
  T.flash.drop = 1
  -- the falling sound: the bite sliding down
  S.bite(sk.bite, { semi = sk.semi, semi_end = sk.semi - 12, glide = 0.7, dur = 0.7, chop = sk.chop,
    rev = T.gest.rev, pan = pan_of(x), amp = 0.8 })
  T.bite_flash[sk.bite] = 6
end

local function bounce_click(sk, speed)
  if speed > 0.9 and sk.cd <= 0 then
    S.click(sk.bite, math.min(1, speed / 4), pan_of(sk.x))
    sk.cd = 4
  end
end

-- an imp forks a skull: it changes (maybe) and flies back up
local function strike(imp, sk)
  imp.jab = 5
  T.flash.strike = 1
  if math.random() < p("mangle") then
    T.flash.mangle = 1
    if imp.effect == "down" then sk.semi = math.max(-24, sk.semi - 12)
    elseif imp.effect == "up" then sk.semi = math.min(24, sk.semi + 7)
    elseif imp.effect == "stut" then sk.stut = math.min(3, sk.stut + 1)
    elseif imp.effect == "chop" then sk.chop = math.min(3, sk.chop + 1) end
  end
  play(sk, pan_of(sk.x), { dur = math.min(gate(), 0.4) })
  sk.vy = -(2.0 + p("flick") * 3.5)
  sk.vx = (32 - (sk.x + 2)) * 0.035 + (math.random() - 0.5) * 0.3
  sk.y = imp.ty - 8
  sk.nostrike = 10
end
T.strike = strike

-- jab the imps (grid): any skull close to their fork gets struck
function T.jab(imp)
  imp.jab = 5
  for _, sk in ipairs(T.skulls) do
    if sk.state == "fall" then
      local cx, bot = sk.x + 2, sk.y + 7
      if math.abs(cx - imp.fx) <= 5 and bot >= imp.ty - 12 and bot <= imp.ty + 4 then
        strike(imp, sk)
      end
    end
  end
end

local function to_pit(sk)
  sk.state = "burn"
  sk.y = REST_Y
  sk.x = util.clamp(sk.x, 5, 54)
  sk.vx, sk.vy = 0, 0
  sk.prog = 0
  sk.btime = T.burn_time()
  S.burn(sk.bite, sk, sk.btime, pan_of(sk.x))
  S.click(sk.bite, 0.8, pan_of(sk.x))
end

local function fall(sk)
  local px, py = sk.x, sk.y
  sk.vy = sk.vy + G
  sk.x = sk.x + sk.vx
  sk.y = sk.y + sk.vy
  if sk.cd > 0 then sk.cd = sk.cd - 1 end
  if sk.nostrike > 0 then sk.nostrike = sk.nostrike - 1 end
  if sk.nocatch > 0 then sk.nocatch = sk.nocatch - 1 end

  -- walls and ceiling
  if sk.x < 5 then sk.x = 5; bounce_click(sk, math.abs(sk.vx) * 2); sk.vx = math.abs(sk.vx) * 0.6 end
  if sk.x > 54 then sk.x = 54; bounce_click(sk, math.abs(sk.vx) * 2); sk.vx = -math.abs(sk.vx) * 0.6 end
  if sk.y < 7 then sk.y = 7; bounce_click(sk, math.abs(sk.vy)); sk.vy = math.abs(sk.vy) * 0.5 end

  local cx = sk.x + 2
  local pbot, bot = py + 7, sk.y + 7

  -- the Prince grabs skulls that drift into reach gently
  if not sk.doomed and sk.nocatch <= 0 and sk.vy > -1.6 and sk.vy < 1.6 and sk.y + 3 >= 12 and sk.y + 3 <= 30 and cx >= 12 and cx <= 52 then
    local hand = cx < 32 and 1 or 2
    T.hand_flash[hand] = 5
    toss_in(sk, sk.x, sk.y)
    return
  end

  if sk.vy > 0 then
    -- forks first: a skull landing on the tines gets flicked
    if sk.nostrike <= 0 and not sk.doomed then
      for _, imp in ipairs(IMPS) do
        if pbot <= imp.ty + 1 and bot >= imp.ty and math.abs(cx - imp.fx) <= 3 then
          if math.random() < p("imp_aim") then
            strike(imp, sk)
            return
          end
          -- missed: it glances off the tines and carries on down
          sk.y = imp.ty - 7
          sk.vy = -math.abs(sk.vy) * 0.3
          sk.vx = (cx < imp.fx and -1 or 1) * (0.5 + math.random() * 0.4)
          sk.nostrike = 15
          bounce_click(sk, 2)
          break
        end
      end
    end
    -- ledges
    for _, l in ipairs(LEDGES) do
      if pbot <= l[1] and bot >= l[1] and cx >= l[2] - 1 and cx <= l[3] + 1 then
        sk.y = l[1] - 7
        bounce_click(sk, sk.vy)
        sk.vy = -sk.vy * 0.45
        sk.vx = sk.vx * 0.9
        if math.abs(sk.vy) < 0.6 then
          -- resting: roll off towards the nearer edge.
          -- v0.1.3: ledges that meet a wall roll towards the open edge,
          -- or a skull rolls into the wall and sits there forever
          sk.vy = 0
          local mid = (l[2] + l[3]) / 2
          local dir = cx < mid and -1 or 1
          if l[2] <= 6 then dir = 1 elseif l[3] >= 57 then dir = -1 end
          sk.vx = util.clamp(sk.vx + dir * 0.08, -0.7, 0.7)
        end
        break
      end
    end
  end

  if sk.y + 7 >= PIT_TOP + 3 then to_pit(sk) end
end

local function burn(sk, dt)
  sk.prog = sk.prog + dt * T.burn_mult / sk.btime
  if sk.prog >= 1 then
    if sk.doomed then remove(sk) return end
    -- reborn clean, back into the juggle from the top.
    -- v0.1.3: by default it comes back as a different bite of the sample,
    -- so the loop keeps travelling through the sound
    sk.semi, sk.stut, sk.chop = 0, 0, 0
    sk.prog = nil
    if p("reborn") == 1 then sk.bite = fresh_bite(sk.bite) end
    enter(sk)
  end
end

-- ---------- per frame ----------
function T.tick(dt)
  T.frame = T.frame + 1
  if T.msg_t > 0 then T.msg_t = T.msg_t - 1 end
  for h = 1, 2 do if T.hand_flash[h] > 0 then T.hand_flash[h] = T.hand_flash[h] - 1 end end
  if T.eye_flash > 0 then T.eye_flash = T.eye_flash - 1 end
  for k, v in pairs(T.flash) do T.flash[k] = math.max(0, v - 0.1) end
  for b, v in pairs(T.bite_flash) do if v > 0 then T.bite_flash[b] = v - 1 end end
  for _, imp in ipairs(IMPS) do if imp.jab > 0 then imp.jab = imp.jab - 1 end end
  -- copy: skulls may change state while we walk the list
  local list = {}
  for i, sk in ipairs(T.skulls) do list[i] = sk end
  -- v0.1.5: skulls in the pit keep burning while the tower is stopped,
  -- so a burn always finishes (the rest of the tower waits)
  for _, sk in ipairs(list) do
    if sk.state == "burn" then burn(sk, dt) end
  end
  if not T.running then return end
  local sb = T.step_beats()
  T.frac = util.clamp((clock.get_beats() - T.step_beat) / sb, 0, 1)
  for _, sk in ipairs(list) do
    if sk.state == "fall" then fall(sk) end
  end
end

-- INFERNO / burn the whole pit: everything in the pit burns faster
function T.set_burn_mult(m)
  T.burn_mult = m
  engine.burnSpeed(m)   -- v0.1.5: the pit keeps burning even when the tower is stopped
end

-- ---------- start / stop / reset ----------
function T.reset()
  T.skulls = {}
  T.sched = {}
  T.step = 0
  T.frac = 0
  T.step_beat = clock.get_beats()
  T.last_bite = nil
  T.bite_flash = {}
  for _, imp in ipairs(IMPS) do imp.jab = 0 end
  T.burn_mult = 1
end

function T.start()
  T.reset()
  local n = p("start_skulls")
  n = math.min(n, p("max_skulls"))
  for _ = 1, n do T.add_random() end
end

-- ---------- drawing ----------
local function draw_bg()
  FB.clear()
  local px = FB.px
  -- tower walls
  local function bricks(x0, x1, y0, y1)
    for y = y0, y1 do
      for x = x0, x1 do
        local row = (y - y0) // 3
        if (y - y0) % 3 == 2 or (x + (row % 2) * 2) % 4 == 3 then px(x, y, 1)
        else px(x, y, 3 + (((y - y0) % 3 == 0) and 1 or 0)) end
      end
    end
  end
  bricks(0, 3, 7, PIT_TOP)
  bricks(60, 63, 7, PIT_TOP)
  FB.vline(4, 7, PIT_TOP, 6)
  FB.vline(59, 7, PIT_TOP, 6)
  local function ledge(x0, x1, y)
    FB.hline(x0, x1, y, 11)
    FB.hline(x0, x1, y + 1, 6)
    for x = x0, x1 do px(x, y + 2, (x % 3 ~= 0) and 3 or 1) end
  end
  for _, l in ipairs(LEDGES) do ledge(l[2], l[3], l[1]) end
  FB.vline(18, 50, 52, 4); FB.vline(45, 50, 52, 4)
  px(18, 53, 2); px(45, 53, 2)

  -- the Prince
  local cx = 32
  local function P(x, y, v) px(x, y + OY, v) end
  local function L(x0, y0, x1, y1, v) FB.line(x0, y0 + OY, x1, y1 + OY, v) end
  for _, s in ipairs({ -1, 1 }) do
    local hx = cx + s * 2
    L(hx, 30, hx + s * 3, 33, 10)
    L(hx + s * 3, 33, hx + s, 36, 10)
    L(hx + s, 36, hx + s * 3, 39, 9)
    P(hx + s * 3, 33, 13)
    local fx = hx + s * 3
    P(fx - 1, 39, 12); P(fx + 1, 39, 12); P(fx + s * 2, 39, 12)
  end
  for x = cx - 2, cx + 2 do P(x, 29, 8) end
  for x = cx - 1, cx + 1 do P(x, 30, 6) end
  for y = 20, 28 do
    if y % 2 == 0 then
      local w = (y < 26) and 3 or 2
      for x = cx - w, cx + w do P(x, y, 12) end
      P(cx - w, y, 9); P(cx + w, y, 9)
    else
      P(cx, y, 10)
    end
  end
  for x = cx - 3, cx + 3 do P(x, 19, 9) end
  for y = 15, 18 do P(cx, y, (y % 2 == 1) and 11 or 7) end
  FB.draw(HEAD, cx - 8, 4 + OY)
  for _, s in ipairs({ -1, 1 }) do
    local sx = cx + s * 3
    local pts = { { sx, 19 }, { sx + s * 4, 22 }, { sx + s * 7, 17 }, { sx + s * 9, 21 }, { sx + s * 11, 14 } }
    for i = 1, 4 do L(pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2], 10) end
    for i = 2, 4 do P(pts[i][1], pts[i][2], 13) end
  end

  -- pit rim, HUD lines
  FB.hline(4, 59, PIT_TOP, 5)
  FB.hline(0, 63, 6, 3)
  FB.hline(0, 63, 120, 3)
  bg = FB.save()
end

local function draw_hands()
  for h = 1, 2 do
    local hx, hy = HANDS[h][1], HANDS[h][2]
    local f = T.hand_flash[h] > 0
    local a, b = f and 15 or 12, f and 15 or 14
    FB.px(hx - 1, hy - 1, a); FB.px(hx, hy - 2, a); FB.px(hx + 1, hy - 1, a)
    FB.px(hx - 1, hy - 2, b); FB.px(hx, hy - 3, 15); FB.px(hx + 1, hy - 2, b)
  end
  -- the eye glows on every catch
  local eye = T.eye_flash > 0 and 15 or 13
  FB.px(31, 16, eye)
end

local function draw_imp(imp)
  local up = imp.jab > 0 and 1 or 0
  local x, y = imp.x, imp.y - up
  FB.draw(IMP, x, y, imp.flip)
  local fx = imp.fx
  local top = imp.ty - (imp.jab > 0 and 2 or 0)
  FB.vline(fx, top + 4, imp.y + 8, 6)
  FB.hline(fx - 1, fx + 1, top + 3, 9)
  for _, t in ipairs({ -2, 0, 2 }) do
    FB.px(fx + t, top, imp.jab > 0 and 15 or 14)
    FB.px(fx + t, top + 1, 10)
    FB.px(fx + t, top + 2, 9)
  end
end

local function hash(a, b, c) local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453 return v - math.floor(v) end

local function draw_skull(sk, x, y)
  if sk.state == "burn" then
    -- losing pixels as it loses bits, flickering
    local pr = sk.prog or 0
    FB.draw(SKULL, x, y, false, function(v, i, j)
      if hash(sk.id, i, j) < pr then return nil end
      local f = (T.frame + i * 3 + j) % 5 == 0 and 2 or 0
      return util.clamp(math.floor(v * (1 - pr * 0.6)) + f, 1, 15)
    end)
  elseif sk.doomed then
    FB.draw(SKULL, x, y, false, function(v) return math.max(1, v // 3) end) -- let go: a dim ghost
  else
    FB.draw(SKULL, x, y)
  end
  -- mutation marks: a dot over the skull for each change it carries
  local marks = (sk.semi ~= 0 and 1 or 0) + sk.stut + sk.chop
  for k = 1, math.min(marks, 4) do FB.px(x - 1 + k, y - 2, 7) end
end

local function draw_flames()
  local ph = (T.frame // 4) % 2
  for k = 0, 7 do
    local flip = ((k + ph) % 2) == 1
    FB.draw(FLAME, k * 8, 110 + ((k + T.frame // 6) % 2), flip)
  end
end

local function draw_strip()
  for i = 1, S.N do
    local x = (i - 1) * 4
    local h = math.max(1, math.floor((S.heights[i] or 0) * 5 + 0.5) + 1)
    local inplay = false
    for _, sk in ipairs(T.skulls) do if sk.bite == i then inplay = true break end end
    local v = inplay and 9 or 4
    if (T.bite_flash[i] or 0) > 0 then v = 15 end
    for j = 0, h - 1 do FB.px(x + 1, 126 - j, v); FB.px(x + 2, 126 - j, v) end
    if i == T.last_bite then
      FB.vline(x, 121, 127, 15); FB.vline(x + 3, 121, 127, 15)
      FB.hline(x, x + 3, 121, 15); FB.hline(x, x + 3, 127, 15)
    end
  end
end

local MINI = FB.sprite({ ".c.", "ccc", "c0c", ".c." })
local function draw_hud()
  local left
  if T.msg_t > 0 and T.msg then left = T.msg
  elseif S.loading then left = "LOADING"
  elseif not T.running then left = "II TOWER"
  else left = "TOWER" end
  FB.text(left, 1, 0, 15)
  local n = string.format("%02d", T.count())
  FB.text(n, 56, 0, 12)
  FB.draw(MINI, 51, 1)
end

-- skulls lying in the pit go behind the flames' front row
function T.draw()
  if not bg then draw_bg() end
  FB.load(bg)
  draw_hands()
  for _, imp in ipairs(IMPS) do draw_imp(imp) end
  -- glowing eyes in the walls blink now and then
  for i, e in ipairs({ { 6, 80 }, { 57, 58 }, { 57, 100 } }) do
    if (T.frame + i * 37) % 97 > 3 then FB.px(e[1], e[2], 15); FB.px(e[1] + 1, e[2], 2) end
  end
  draw_flames()
  for _, sk in ipairs(T.skulls) do
    if sk.state == "burn" then
      FB.outline(SKULL, sk.x, sk.y)
      draw_skull(sk, sk.x, sk.y)
    end
  end
  for _, sk in ipairs(T.skulls) do
    if sk.state == "fall" then
      FB.outline(SKULL, sk.x, sk.y)
      draw_skull(sk, sk.x, sk.y)
    elseif sk.state == "juggle" then
      local x, y = juggle_pos(sk)
      if y >= 2 then
        FB.outline(SKULL, x, y)       -- a black ring so it reads over the Prince
        draw_skull(sk, x, y)
      end
    end
  end
  draw_hud()
  draw_strip()
end

-- for the grid's view of the tower
T.LEDGES = LEDGES

return T
