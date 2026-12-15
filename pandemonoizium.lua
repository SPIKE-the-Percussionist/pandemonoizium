-- pandemoNOIZium
-- v2.0.1
-- SPIKE the Percussionist
-- manipulate.net
--
-- a hellish world of sound toys.
-- turn the norns 90 deg clockwise
-- (K1 and E1 at the top right).
--
-- MAP    E1-E3 pick a place
--        K3 go in
--        grid row 16, middle keys: map page 1 / 2
-- TOWER  E1 clumsiness
--        E2 flick strength
--        E3 burn time
--        K1+E1 throw height
--        K1+E2 mangle
--        K1+E3 catch speed
--        K2 play / stop
--        K3 toss in a skull
--        hold K3 take one away
--        K1+K2 back to the map
--        K1+K3 burn the pit
-- HARP   E1 drop time
--        E2 bounce
--        E3 bite <> string
--        K1+E1 root, K1+E2 random bounce
--        K1+E3 ring time
--        K1+K3 feed the mouth
--        (K2, K3, K1+K2 as tower)
-- PACHINKO E1 drop time
--        E2 / E3 left / right aim
--        K1+E1 bounce, K1+E2 meddle
--        K1+E3 sink time
--        K1+K3 send out an imp
--        hold K1+K3 park the imps
-- FACTORY E1 skull gap
--        E2 work speed, E3 trapdoors
--        K1+E1 belt speed
--        K1+E2 laziness
--        K1+E3 monster bite
--        K1+K3 call the boss
-- BONEYARD E1 fire rate (timed: division)
--        E2 aim near / far
--        E3 aim left / right
--        K1+E1 crush time, K1+E2 spread
--        K1+E3 the hand (how often)
--        K1+K3 imp drags a grave to the aim
-- RACEWAY E1 pick a car
--        E2 nudge it left / right
--        E3 skull repeat (bars)
--        K1+E1 road speed (free)
--        K1+E2 imp steering
--        K1+E3 lap length (bars)
--        K1+K3 free / on the clock
-- DUNGEON E1 imp speed
--        E2 creatures
--        E3 danger
--        K1+E1 treasure
--        K1+E2 big creatures
--        K1+E3 dungeon size
--        K1+K3 a new dungeon
-- DATA PIT grid: rows 1-12 the bits, row 14
--        hold = bit ON, 15 = bit OFF
--        (SHIFT + press latches)
-- DATA PIT E1 formula
--        E2 step (1/4 ... 1/32T)
--        E3 imp busyness
--        K1+E1 / K1+E2 the formula's
--        1st / 2nd number
--        K1+E3 effects
--        K3 send an imp to work
--        hold K3 numbers back
--        K1+K3 reboot (t = 0)
-- GRID   128, portrait:
--        bites, the tower, faders,
--        gestures, SHIFT/PIT/MAP/PLAY
-- ARC    throw, flick, mangle, burn time
--        hold K1 or grid SHIFT:
--        clumsiness, catch speed,
--        reverb, max skulls

engine.name = "Pandemonoizium"

local FB = include("lib/fb")
local S = include("lib/sound")
local T = include("lib/tower")
local HP = include("lib/harp")      -- v0.2: HELL HARP
local PK = include("lib/pachinko")  -- v0.3: HELL PACHINKO
local FA = include("lib/factory")   -- v0.4: FACTORY
local BY = include("lib/boneyard")  -- v1.1: BONEYARD (the Dead Lands)
local RW = include("lib/raceway")   -- v1.2: RACEWAY (the Dead Lands)
local DG = include("lib/dungeon")   -- v1.3: DUNGEON (the Dead Lands)
local DP = include("lib/datapit")   -- v1.4: DATA PIT (the Dead Lands, place 3)
local M = include("lib/map")
local SPL = include("lib/splash") -- the NoiZ Temple startup screen (turned)
T.init(FB, S)
HP.init(FB, S)
PK.init(FB, S)
FA.init(FB, S)
BY.init(FB, S)
RW.init(FB, S)
DG.init(FB, S)
DP.init(FB, S)
M.init(FB)

local VERSION = "2.0.1"
local FPS = 30
local scene = "map"
local k1 = false
local fade_id = 0
local frame = 0
local main_metro
local alive = true          -- false once the script is cleared: nothing may light up after that
local last_tick = 0
local prev_osc
local latched, held_gest = {}, {}   -- grid gestures: latched with SHIFT / held down

-- ---------- helpers ----------
local function pct(p) return string.format("%d%%", math.floor(p:get() * 100 + 0.5)) end
-- v0.4.6 (SPIKE): burn TIME, up = longer (0 = 0.8 s ... 1 = 20 s). Param id still burn_rate.
local function burn_secs(v) return 20 * (0.04 ^ (1 - v)) end
-- v0.1.6: slow to fast, each straight value followed by its triplet
local BY_HAND = { "never", "rare", "sometimes", "often" }
local CATCH = { "1/2", "1/2T", "1/4", "1/4T", "1/8", "1/8T", "1/16", "1/16T" }

local function say(s)
  if scene == "tower" then T.say(s) elseif scene == "harp" then HP.say(s)
  elseif scene == "pachinko" then PK.say(s) elseif scene == "factory" then FA.say(s)
  elseif scene == "boneyard" then BY.say(s) elseif scene == "raceway" then RW.say(s)
  elseif scene == "dungeon" then DG.say(s) elseif scene == "datapit" then DP.say(s) else M.say(s) end
end

-- the place we're in (tower or harp), for the things they share
local function here()
  if scene == "harp" then return HP elseif scene == "pachinko" then return PK elseif scene == "factory" then return FA end
  if scene == "boneyard" then return BY end
  if scene == "raceway" then return RW end
  if scene == "dungeon" then return DG end
  if scene == "datapit" then return DP end
  return T
end

-- what a param shows when you turn it
local LABEL = {
  clumsy = function() return "CLUMSY " .. math.floor(T.clumsy_chance(params:get("clumsy")) * 100 + 0.5) .. "%" end,
  flick = function() return "FLICK " .. math.floor(params:get("flick") * 100 + 0.5) .. "%" end,
  burn_rate = function() return string.format("BURN %.1fS", burn_secs(params:get("burn_rate"))) end,
  throw = function() return "THROW " .. math.floor(params:get("throw") * 100 + 0.5) .. "%" end,
  mangle = function() return "MANGLE " .. math.floor(params:get("mangle") * 100 + 0.5) .. "%" end,
  catch_speed = function() return "CATCH " .. CATCH[params:get("catch_speed")] end,
  pdm_verb = function() return "REVERB " .. math.floor(params:get("pdm_verb") * 100 + 0.5) .. "%" end,
  max_skulls = function() return "MAX " .. params:get("max_skulls") end,
  harp_drop = function() return string.format("DROP %.1fS", HP.drop_secs()) end,
  harp_tension = function() return "BOUNCE " .. math.floor(params:get("harp_tension") * 100 + 0.5) .. "%" end,
  harp_blend = function() return "STRING " .. math.floor(params:get("harp_blend") * 100 + 0.5) .. "%" end,
  harp_scatter = function() return "RANDOM " .. math.floor(params:get("harp_scatter") * 100 + 0.5) .. "%" end,
  harp_ring = function() return string.format("RING %.1fS", params:get("harp_ring")) end,
  harp_scale = function() return string.upper(HP.SCALES[params:get("harp_scale")]) end,
  harp_root = function() return "ROOT " .. HP.NOTES[params:get("harp_root")] end,
  harp_skulls = function() return "MAX " .. params:get("harp_skulls") end,
  pk_drop = function() return string.format("DROP %.1fS", PK.drop_secs()) end,
  pk_aim_l = function() return "LEFT AIM " .. math.floor(params:get("pk_aim_l") * 100 + 0.5) .. "%" end,
  pk_aim_r = function() return "RIGHT AIM " .. math.floor(params:get("pk_aim_r") * 100 + 0.5) .. "%" end,
  pk_bounce = function() return "BOUNCE " .. math.floor(params:get("pk_bounce") * 100 + 0.5) .. "%" end,
  pk_meddle = function() return "MEDDLE " .. math.floor(params:get("pk_meddle") * 100 + 0.5) .. "%" end,
  pk_sink = function() return string.format("SINK %.1fS", params:get("pk_sink")) end,
  pk_maw_hits = function() return "MAW HITS " .. params:get("pk_maw_hits") end,
  pk_skulls = function() return "MAX " .. params:get("pk_skulls") end,
  fac_rate = function() return "GAP " .. FA.RATE_TICKS[params:get("fac_rate")] end,   -- v0.4.6: belt ticks between skulls
  fac_belt = function() return "BELT " .. FA.BELT_NAMES[params:get("fac_belt")] end,
  fac_work = function() return "WORK " .. math.floor(params:get("fac_work") * 100 + 0.5) .. "%" end,
  fac_trap = function() return "TRAPS " .. math.floor(params:get("fac_trap") * 100 + 0.5) .. "%" end,
  fac_lazy = function() return "LAZY " .. math.floor(params:get("fac_lazy") * 100 + 0.5) .. "%" end,
  fac_bite = function() return "BITE " .. math.floor(params:get("fac_bite") * 100 + 0.5) .. "%" end,
  fac_jam = function() return "JAM " .. params:get("fac_jam") end,
  fac_skulls = function() return "MAX " .. params:get("fac_skulls") end,
  by_rate = function() return string.format("RATE %.1fS", BY.fire_secs()) end,
  by_div = function() return "EVERY " .. BY.DIVS[params:get("by_div")] end,
  -- (aim: no popup, the crosshairs show it. SPIKE, v1.2 cleanup)
  by_spread = function() return "SPREAD " .. math.floor(params:get("by_spread") * 100 + 0.5) .. "%" end,
  by_crush = function() return "CRUSH " .. string.upper(BY.CRUSH[params:get("by_crush")]) end,
  by_respawn = function() return string.format("RESPAWN %dS", math.floor(params:get("by_respawn") + 0.5)) end,
  by_hand = function() return "HAND " .. string.upper(BY_HAND[params:get("by_hand")]) end,
  by_skulls = function() return "MAX " .. params:get("by_skulls") end,
  rw_lap = function() return "LAP " .. params:get("rw_lap") .. ((params:get("rw_lap") == 1) and " BAR" or " BARS") end,
  rw_speed = function()
    if params:get("rw_mode") == 2 then return "ON THE CLOCK" end
    return "SPEED " .. math.floor(params:get("rw_speed") * 100 + 0.5) .. "%"
  end,
  rw_aggro = function() return "AGGRO " .. math.floor(params:get("rw_aggro") * 100 + 0.5) .. "%" end,
  rw_repeat = function() return "REPEAT " .. string.upper(RW.REPEATS[params:get("rw_repeat")]) end,
  rw_steer = function() return "STEER " .. math.floor(params:get("rw_steer") * 100 + 0.5) .. "%" end,
  rw_obst = function() return "OBSTACLES " .. math.floor(params:get("rw_obst") * 100 + 0.5) .. "%" end,
  rw_skulls = function() return "MAX " .. params:get("rw_skulls") end,
  dg_speed = function() return "SPEED " .. math.floor(params:get("dg_speed") * 100 + 0.5) .. "%" end,
  dg_crowd = function() return "CREATURES " .. math.floor(params:get("dg_crowd") * 100 + 0.5) .. "%" end,
  dg_danger = function() return "DANGER " .. math.floor(params:get("dg_danger") * 100 + 0.5) .. "%" end,
  dg_treasure = function() return "TREASURE " .. math.floor(params:get("dg_treasure") * 100 + 0.5) .. "%" end,
  dg_big = function() return "BIG ONES " .. math.floor(params:get("dg_big") * 100 + 0.5) .. "%" end,
  dg_size = function() return "SIZE " .. string.upper(DG.SIZE_NAMES[params:get("dg_size")]) end,
  dg_fx = function() return "EFFECTS " .. math.floor(params:get("dg_fx") * 100 + 0.5) .. "%" end,
  dp_div = function() return "STEP " .. DP.DIVS[params:get("dp_div")] end,
  dp_busy = function() return "BUSY " .. math.floor(params:get("dp_busy") * 100 + 0.5) .. "%" end,
  dp_fx = function() return "EFFECTS " .. math.floor(params:get("dp_fx") * 100 + 0.5) .. "%" end,
  dp_width = function() return "WIDTH " .. math.floor(params:get("dp_width") * 100 + 0.5) .. "%" end,
}

local function pdelta(id, d)
  params:delta(id, d)
  if LABEL[id] then say(LABEL[id]()) end
end

-- ---------- burning ----------
local burn_boost_id = 0
local function restore_burn()
  T.set_burn_mult(T.gest.inferno and 8 or 1)
end

local function burn_pit()
  burn_boost_id = burn_boost_id + 1
  local id = burn_boost_id
  T.set_burn_mult(30)
  T.say("BURN!")
  clock.run(function()
    clock.sleep(1.5)
    if burn_boost_id == id then restore_burn() end
  end)
end

-- ---------- places ----------
local function enter_tower()
  fade_id = fade_id + 1
  engine.killAll()
  engine.burnSpeed(1)
  engine.place(1, 0.05)
  engine.rumble(0)
  scene = "tower"
  T.running = true
  T.gest = { fumble = false, steady = false, rev = false, inferno = false }
  latched, held_gest = {}, {}
  T.start()
end

local function enter_harp()
  fade_id = fade_id + 1
  engine.killAll()
  engine.place(1, 0.05)
  engine.rumble(0)
  scene = "harp"
  HP.running = true
  HP.gest = { snap = false, tune = false, still = false, feast = false }
  latched, held_gest = {}, {}
  HP.start()
end

local function enter_pachinko()
  fade_id = fade_id + 1
  engine.killAll()
  engine.place(1, 0.05)
  engine.rumble(0)
  scene = "pachinko"
  PK.running = true
  PK.gest = { quake = false, hellfire = false, still = false }
  latched, held_gest = {}, {}
  PK.start()
end

local function enter_factory()
  fade_id = fade_id + 1
  engine.killAll()
  engine.place(1, 0.05)
  engine.rumble(0)
  scene = "factory"
  FA.running = true
  FA.gest = { strike = false, overtime = false, nofloor = false, feed = false }
  latched, held_gest = {}, {}
  FA.start()
end

local function enter_boneyard()
  fade_id = fade_id + 1
  engine.killAll()
  engine.place(1, 0.05)
  engine.rumble(0)
  scene = "boneyard"
  BY.running = true
  BY.gest = {}
  latched, held_gest = {}, {}
  BY.start()
end

local function enter_raceway()
  fade_id = fade_id + 1
  engine.killAll()
  engine.place(1, 0.05)
  engine.rumble(0)
  scene = "raceway"
  RW.running = true
  RW.gest = {}
  latched, held_gest = {}, {}
  RW.start()
end

local function enter_dungeon()
  fade_id = fade_id + 1
  engine.killAll()
  engine.place(1, 0.05)
  engine.rumble(0)
  scene = "dungeon"
  DG.running = true
  DG.gest = {}
  latched, held_gest = {}, {}
  DG.start()
end

local function enter_datapit()
  fade_id = fade_id + 1
  engine.killAll()
  engine.place(1, 0.05)
  engine.rumble(0)
  scene = "datapit"
  DP.running = true
  DP.gest = {}
  latched, held_gest = {}, {}
  DP.start()
end

local function to_map()
  if scene == "map" then return end
  scene = "map"
  fade_id = fade_id + 1
  local id = fade_id
  local ft = params:get("fade_time")
  engine.place(0, ft)
  engine.rumble(params:get("rumble"))
  T.reset()
  HP.reset()
  PK.reset()
  FA.reset()
  BY.reset()
  RW.reset()
  DG.reset()
  DP.reset()
  clock.run(function()
    clock.sleep(ft + 0.2)
    if fade_id == id then
      engine.killAll()
      engine.burnSpeed(1)
    end
  end)
end

local function enter_selected()
  if M.walking() then return end
  local pl = M.PLACES[M.sel]
  if not pl.open then M.say("NOT YET")
  elseif pl.scene == "harp" then enter_harp()
  elseif pl.scene == "pachinko" then enter_pachinko()
  elseif pl.scene == "factory" then enter_factory()
  elseif pl.scene == "boneyard" then enter_boneyard()
  elseif pl.scene == "raceway" then enter_raceway()
  elseif pl.scene == "dungeon" then enter_dungeon()
  elseif pl.scene == "datapit" then enter_datapit()
  else enter_tower() end
end

local function set_running(on)
  if scene == "harp" then HP.running = on return end
  if scene == "pachinko" then PK.running = on return end
  if scene == "factory" then FA.running = on; FA.step_beat = clock.get_beats() return end
  if scene == "boneyard" then BY.running = on return end
  if scene == "raceway" then RW.running = on; RW.rebase() return end
  if scene == "dungeon" then DG.running = on return end
  if scene == "datapit" then DP.running = on return end
  T.running = on
  T.step_beat = clock.get_beats()
  T.set_burn_mult(T.burn_mult)   -- burning pauses with everything else
end

local function toggle_play()
  local P = here()
  set_running(not P.running)
  P.say(P.running and "PLAY" or "STOP")
end

-- ---------- the juggle clock ----------
local function step_loop()
  while alive do
    clock.sync(T.step_beats())
    if alive and scene == "tower" and T.running then T.on_step() end
  end
end

-- the factory belts step on the clock too
local function belt_loop()
  while alive do
    clock.sync(FA.step_beats())
    if alive and scene == "factory" and FA.running then FA.on_step() end
  end
end

-- BONEYARD's cannon, when it fires on the clock
local function cannon_loop()
  while alive do
    clock.sync(BY.step_beats())
    if alive and scene == "boneyard" then BY.on_step() end
  end
end

-- RACEWAY on the clock: the cars meet the skulls on the 1/16
local function race_loop()
  while alive do
    clock.sync(1 / 4)
    if alive and scene == "raceway" then RW.on_step() end
  end
end

-- DATA PIT: the bite-beat steps on the clock (PARAMS > step)
local function pit_loop()
  while alive do
    clock.sync(DP.step_beats())
    if alive and scene == "datapit" then DP.on_step() end
  end
end

clock.transport.start = function()
  if scene ~= "map" then set_running(true) end
end
clock.transport.stop = function()
  if scene ~= "map" then set_running(false) end
end

-- ---------- screen sleep ----------
local SCREEN_WAKE = { "grid/arc wake", "never sleep", "norns default" }
local wake_t = 0
local function wake()
  if params.lookup["screen_wake"] and params:get("screen_wake") ~= 3 then screen.ping() end
end

-- ---------- norns keys and encoders ----------
local K3_HOLD = 0.4          -- seconds: hold K3 this long to take a skull away
local k3_held, k3_took, k3_id = false, false, 0
local imp_key, imp_key_id = false, 0       -- K1+K3 in the pachinko: tap = send an imp, hold = park them
function key(n, z)
  if SPL.active then
    if z == 1 then SPL.skip() end
    return
  end
  if n == 1 then k1 = (z == 1) return end
  -- v0.1.3: K3 in the tower: tap = toss in a skull, hold = take one away
  if n == 3 and z == 0 and imp_key then
    imp_key = false
    if not k3_took then PK.send_imp() end
    k3_took = false
    return
  end
  if n == 3 and z == 0 then
    if k3_held and not k3_took and scene ~= "map" then here().add_random() end
    k3_held = false
    return
  end
  if z == 0 then return end
  if scene == "map" then
    if n == 3 or n == 2 then enter_selected() end
    return
  end
  if n == 2 then
    if k1 then to_map() else toggle_play() end
  elseif n == 3 then
    if k1 then
      if scene == "pachinko" then
        imp_key, k3_took = true, false
        imp_key_id = imp_key_id + 1
        local id = imp_key_id
        clock.run(function()
          clock.sleep(0.6)
          if alive and imp_key and imp_key_id == id and scene == "pachinko" then
            k3_took = true
            PK.park_all()
          end
        end)
      elseif scene == "harp" then HP.feed()
      elseif scene == "factory" then FA.call_boss()
      elseif scene == "boneyard" then BY.move_to_aim()
      elseif scene == "raceway" then
        params:set("rw_mode", (params:get("rw_mode") == 1) and 2 or 1)
        RW.say((params:get("rw_mode") == 2) and "ON THE CLOCK" or "FREE")
      elseif scene == "dungeon" then DG.new_dungeon()
      elseif scene == "datapit" then DP.reboot(); DP.say("REBOOT")
      else burn_pit() end
      return
    end
    k3_held, k3_took = true, false
    k3_id = k3_id + 1
    local id = k3_id
    clock.run(function()
      clock.sleep(K3_HOLD)
      if alive and k3_held and k3_id == id and scene ~= "map" then
        k3_took = true
        here().remove_one()
      end
    end)
  end
end

function enc(n, d)
  if SPL.active then SPL.skip() return end
  if scene == "map" then M.delta(d) return end
  if scene == "datapit" then
    if k1 then
      if n == 1 then DP.set_num(1, d > 0 and 1 or -1)
      elseif n == 2 then DP.set_num(2, d > 0 and 1 or -1)
      else pdelta("dp_fx", d) end
    else
      if n == 1 then pdelta("dp_formula", d > 0 and 1 or -1)
      elseif n == 2 then pdelta("dp_div", d > 0 and 1 or -1)
      else pdelta("dp_busy", d) end
    end
    return
  end
  if scene == "dungeon" then
    if k1 then
      if n == 1 then pdelta("dg_treasure", d)
      elseif n == 2 then pdelta("dg_big", d)
      else pdelta("dg_size", d > 0 and 1 or -1) end
    else
      if n == 1 then pdelta("dg_speed", d)
      elseif n == 2 then pdelta("dg_crowd", d)
      else pdelta("dg_danger", d) end
    end
    return
  end
  if scene == "raceway" then
    if k1 then
      if n == 1 then pdelta("rw_speed", d)
      elseif n == 2 then pdelta("rw_steer", d)
      else pdelta("rw_lap", d > 0 and 1 or -1) end        -- round 4 (SPIKE): lap here, obstacles in PARAMS
    else
      if n == 1 then RW.pick(RW.sel + (d > 0 and 1 or -1))
      elseif n == 2 then RW.nudge(d * 1.5)
      else pdelta("rw_repeat", d > 0 and 1 or -1) end
    end
    return
  end
  if scene == "boneyard" then
    if k1 then
      if n == 1 then pdelta("by_crush", d > 0 and 1 or -1)
      elseif n == 2 then pdelta("by_spread", d)
      else pdelta("by_hand", d > 0 and 1 or -1) end
    else
      if n == 1 then
        if params:get("by_mode") == 2 then pdelta("by_div", d > 0 and 1 or -1) else pdelta("by_rate", d) end
      elseif n == 2 then pdelta("by_aim_y", d)
      else pdelta("by_aim_x", d) end
    end
    return
  end
  if scene == "factory" then
    if k1 then
      if n == 1 then pdelta("fac_belt", d > 0 and 1 or -1)
      elseif n == 2 then pdelta("fac_lazy", d)
      else pdelta("fac_bite", d) end
    else
      -- v0.4.6 (SPIKE): turn right = a bigger gap, like arc ring 1
      if n == 1 then pdelta("fac_rate", d > 0 and 1 or -1)
      elseif n == 2 then pdelta("fac_work", d)
      else pdelta("fac_trap", d) end
    end
    return
  end
  if scene == "pachinko" then
    if k1 then
      if n == 1 then pdelta("pk_bounce", d)
      elseif n == 2 then pdelta("pk_meddle", d)
      else pdelta("pk_sink", d) end
    else
      if n == 1 then pdelta("pk_drop", d)
      elseif n == 2 then pdelta("pk_aim_l", d)
      else pdelta("pk_aim_r", d) end
    end
    return
  end
  if scene == "harp" then
    if k1 then
      if n == 1 then pdelta("harp_root", d > 0 and 1 or -1)
      elseif n == 2 then pdelta("harp_scatter", d)   -- v0.2.3: random bounce (scale moved to arc page 2 / PARAMS)
      else pdelta("harp_ring", d) end
    else
      if n == 1 then pdelta("harp_drop", d)
      elseif n == 2 then pdelta("harp_tension", d)
      else pdelta("harp_blend", d) end
    end
    return
  end
  if k1 then
    if n == 1 then pdelta("throw", d)
    elseif n == 2 then pdelta("mangle", d)
    else pdelta("catch_speed", d > 0 and 1 or -1) end
  else
    if n == 1 then pdelta("clumsy", d)
    elseif n == 2 then pdelta("flick", d)
    else pdelta("burn_rate", d) end
  end
end

-- ---------- grid (128, portrait: 8 across, 16 down, USB top right) ----------
local g = grid.connect()
local GRID_ORIENT = { "portrait", "portrait flipped" }
local gC, gR = 8, 16
local gshift, gshift_used, gshift_armed = false, false, false
local pit_down = nil        -- frame the PIT keys were pressed
local PIT_HOLD = FPS        -- one second

local FADERS = {
  { id = "clumsy", vals = { 0, 0.03, 0.06, 0.1, 0.15, 0.22, 0.32, 0.45 }, def = 5 },   -- drop chances, see below
  { id = "flick", vals = { 0, 0.15, 0.3, 0.42, 0.5, 0.6, 0.75, 1 }, def = 5 },
  { id = "mangle", vals = { 0, 0.15, 0.3, 0.45, 0.6, 0.7, 0.85, 1 }, def = 6 },
  { id = "burn_rate", vals = { 0, 0.15, 0.3, 0.4, 0.5, 0.6, 0.8, 1 }, def = 5 },
}
-- v0.1.7: the clumsiness fader keeps its playable drop chances (0-45%):
-- turn them into positions of the new 0-100% control
for i, c in ipairs(FADERS[1].vals) do FADERS[1].vals[i] = T.clumsy_knob(c) end

local GEST = { "fumble", "fumble", "steady", "steady", "rev", "rev", "inferno", "inferno" }
local GEST_NAME = { fumble = "FUMBLE", steady = "STEADY", rev = "REV", inferno = "INFERNO" }

local function orient()
  return params.lookup["grid_orient"] and params:get("grid_orient") or 1
end

-- as you hold it (c 1-8, r 1-16) <-> the grid's own x / y
local function grid_to_dev(c, r)
  if orient() == 1 then return r, gC + 1 - c end
  return gR + 1 - r, c
end

local function dev_to_grid(x, y)
  if orient() == 1 then return gC + 1 - y, x end
  return y, gR + 1 - x
end

local function shift_on() return gshift or gshift_armed end
local function use_shift()
  gshift_used = true
  gshift_armed = false
end

local function fader_step(f)
  local v = params:get(f.id)
  local best, bd = 1, math.huge
  for i, x in ipairs(f.vals) do
    local dd = math.abs(x - v)
    if dd < bd then bd, best = dd, i end
  end
  return best
end

local function apply_gestures()
  for _, name in ipairs({ "fumble", "steady", "rev", "inferno" }) do
    T.gest[name] = (held_gest[name] or 0) > 0 or latched[name] == true
  end
  restore_burn()
end

-- the tower view: row band (rows 3-10) in upright pixels
local function band(r)
  local y0 = 7 + (r - 3) * 12.5
  return y0, y0 + 12.5
end

local function tower_key(c, r, z)
  if r == 16 and c == 1 then
    if z == 1 then
      gshift, gshift_used = true, false
    else
      gshift = false
      if not gshift_used then gshift_armed = not gshift_armed end
    end
    return
  end
  if r == 15 then
    local name = GEST[c]
    if z == 1 then
      if shift_on() then
        latched[name] = not latched[name]
        use_shift()
      else
        held_gest[name] = (held_gest[name] or 0) + 1
      end
      T.say(GEST_NAME[name])
    else
      held_gest[name] = math.max(0, (held_gest[name] or 0) - 1)
    end
    apply_gestures()
    return
  end
  if r == 16 and c >= 3 and c <= 6 then
    if z == 1 then pit_down = frame else pit_down = nil end
    return
  end
  if z == 0 then return end
  wake()
  if r <= 2 then
    local b = c + (r - 1) * 8
    if T.has_bite(b) then T.remove_bite(b) else T.add(b) end
  elseif r <= 10 then
    local y0, y1 = band(r)
    for _, imp in ipairs(T.IMPS) do
      if imp.ty < y1 and imp.y + 9 >= y0 then T.jab(imp) end
    end
  elseif r <= 14 then
    local f = FADERS[r - 10]
    if shift_on() then
      params:set(f.id, f.vals[f.def])
      use_shift()
    else
      params:set(f.id, f.vals[c])
    end
    if LABEL[f.id] then T.say(LABEL[f.id]()) end
  elseif r == 16 then
    if c == 7 then to_map()
    elseif c == 8 then toggle_play() end
  end
end

-- ---------- grid: HELL HARP ----------
local HFADERS = {
  { id = "harp_drop", vals = { 0, 0.12, 0.25, 0.32, 0.38, 0.55, 0.75, 1 }, def = 5 },   -- 0.25 s ... 1 s ... 10 s
  { id = "harp_tension", vals = { 0, 0.15, 0.3, 0.4, 0.5, 0.6, 0.8, 1 }, def = 5 },
  { id = "harp_blend", vals = { 0, 0.15, 0.3, 0.4, 0.5, 0.65, 0.8, 1 }, def = 5 },
  { id = "harp_ring", vals = { 0.2, 0.4, 0.7, 1, 1.5, 2.5, 4, 7 }, def = 5 },
}
local HGEST = { "snap", "snap", "tune", "tune", "still", "still", "feast", "feast" }
local HGEST_NAME = { snap = "SNAP", tune = "TUNE", still = "STILL", feast = "FEAST" }

local function apply_harp_gestures()
  local was_tune = HP.gest.tune
  for _, name in ipairs({ "snap", "tune", "still", "feast" }) do
    HP.gest[name] = (held_gest[name] or 0) > 0 or latched[name] == true
  end
  if was_tune and not HP.gest.tune then HP.untune() end
end

-- where along string i grid column c lands (upright x)
local function string_x(i, c)
  local st = HP.STR[i]
  return math.floor(st.x0 + (c - 1) * (st.x1 - st.x0) / 7 + 0.5)
end

local function harp_key(c, r, z)
  if r == 16 and c == 1 then
    if z == 1 then
      gshift, gshift_used = true, false
    else
      gshift = false
      if not gshift_used then gshift_armed = not gshift_armed end
    end
    return
  end
  if r == 15 then
    local name = HGEST[c]
    if z == 1 then
      if shift_on() then
        latched[name] = not latched[name]
        use_shift()
      else
        held_gest[name] = (held_gest[name] or 0) + 1
      end
      HP.say(HGEST_NAME[name])
    else
      held_gest[name] = math.max(0, (held_gest[name] or 0) - 1)
    end
    apply_harp_gestures()
    return
  end
  if r == 16 and c >= 3 and c <= 6 then
    if z == 1 then pit_down = frame else pit_down = nil end
    return
  end
  if z == 0 then return end
  wake()
  if r <= 2 then
    local b = c + (r - 1) * 8
    if HP.has_bite(b) then HP.remove_bite(b) else HP.add(b) end
  elseif r <= 10 then
    local i = r - 2
    HP.drop_at(i, string_x(i, c))
  elseif r <= 14 then
    local f = HFADERS[r - 10]
    if shift_on() then
      params:set(f.id, f.vals[f.def])
      use_shift()
    else
      params:set(f.id, f.vals[c])
    end
    if LABEL[f.id] then HP.say(LABEL[f.id]()) end
  elseif r == 16 then
    if c == 7 then to_map()
    elseif c == 8 then toggle_play() end
  end
end

-- ---------- grid: HELL PACHINKO ----------
-- rows 1-2 bites, 3-12 the playfield, 13 drop time, 14 left aim (1-4) / right aim (5-8),
-- 15 parking spots (1, 8) + gestures, 16 SHIFT, MAW (hold), MAP, PLAY
local PK_DROP = { 0, 0.12, 0.25, 0.32, 0.38, 0.55, 0.75, 1 }
local PK_AIM = { 0, 0.33, 0.66, 1 }          -- steep ... flat (toward the middle)
local PGEST = { nil, "quake", "quake", "hellfire", "hellfire", "still", "still", nil }
local PGEST_NAME = { quake = "QUAKE", hellfire = "HELLFIRE", still = "STILL" }
local park_down = {}

local function apply_pk_gestures()
  for _, name in ipairs({ "quake", "hellfire", "still" }) do
    PK.gest[name] = (held_gest[name] or 0) > 0 or latched[name] == true
  end
end

-- playfield rows 3-12 <-> upright pixels
local function pk_cell_xy(c, r) return (c - 1) * 8 + 4, 23 + (r - 3) * 8.8 + 4 end
local function pk_xy_cell(x, y) return math.floor(x / 8) + 1, math.floor((y - 23) / 8.8) + 3 end

local function nearest(vals, v)
  local best, bd = 1, math.huge
  for i, x in ipairs(vals) do local dd = math.abs(x - v); if dd < bd then bd, best = dd, i end end
  return best
end

local function pachinko_key(c, r, z)
  if r == 16 and c == 1 then
    if z == 1 then
      gshift, gshift_used = true, false
    else
      gshift = false
      if not gshift_used then gshift_armed = not gshift_armed end
    end
    return
  end
  if r == 15 and (c == 1 or c == 8) then
    -- parking spots: tap = send that imp out / call him home, hold = everyone home
    local imp = PK.IMPS[(c == 1) and 1 or 2]
    if z == 1 then
      park_down[c] = frame
    else
      if park_down[c] and frame - park_down[c] < FPS * 0.6 then
        if imp.state == "park" or imp.state == "home" then PK.send_imp(nil, nil, (c == 1) and 1 or 2)
        else PK.home_imp(imp); PK.say("HOME") end
      end
      park_down[c] = nil
    end
    return
  end
  if r == 15 then
    local name = PGEST[c]
    if z == 1 then
      if shift_on() then
        latched[name] = not latched[name]
        use_shift()
      else
        held_gest[name] = (held_gest[name] or 0) + 1
      end
      PK.say(PGEST_NAME[name])
    else
      held_gest[name] = math.max(0, (held_gest[name] or 0) - 1)
    end
    apply_pk_gestures()
    return
  end
  if r == 16 and c >= 3 and c <= 6 then
    if z == 1 then pit_down = frame else pit_down = nil end
    return
  end
  if z == 0 then return end
  wake()
  if r <= 2 then
    local b = c + (r - 1) * 8
    if PK.has_bite(b) then PK.remove_bite(b) else PK.add(b) end
  elseif r <= 12 then
    local x, y = pk_cell_xy(c, r)
    local imp = PK.imp_at(x, y, 8)
    if imp then PK.home_imp(imp); PK.say("HOME") else PK.send_imp(x, y) end
  elseif r == 13 then
    if shift_on() then params:set("pk_drop", PK_DROP[5]); use_shift() else params:set("pk_drop", PK_DROP[c]) end
    PK.say(LABEL.pk_drop())
  elseif r == 14 then
    local id = (c <= 4) and "pk_aim_l" or "pk_aim_r"
    local i = (c <= 4) and c or (9 - c)
    if shift_on() then params:set(id, 0.5); use_shift() else params:set(id, PK_AIM[i]) end
    PK.say(LABEL[id]())
  elseif r == 16 then
    if c == 7 then to_map()
    elseif c == 8 then toggle_play() end
  end
end

-- ---------- grid: BONEYARD ----------
-- rows 1-2 bites, 3-14 the yard (press = aim there; press a grave, then a spot = an imp drags
-- it there; SHIFT + grave = aim at it), 15: FIRE (col 1), THE HAND (col 8), 16: SHIFT/MAP/PLAY
local function by_cell_xy(c, r) return (c - 1) * 8 + 4, 8 + (r - 3) * 9.5 + 4 end   -- the whole screen, top to bottom
local function by_xy_cell(x, y)
  return util.clamp(math.floor(x / 8) + 1, 1, 8), util.clamp(3 + math.floor((y - 8) / 9.5), 3, 14)
end

local function boneyard_key(c, r, z)
  if r == 16 and c == 1 then
    if z == 1 then
      gshift, gshift_used = true, false
    else
      gshift = false
      if not gshift_used then gshift_armed = not gshift_armed end
    end
    return
  end
  if z == 0 then return end
  wake()
  if r <= 2 then
    local b = c + (r - 1) * 8
    if BY.has_bite(b) then BY.remove_bite(b) else BY.add(b) end
  elseif r <= 14 then
    local x, y = by_cell_xy(c, r)
    local st = BY.stone_at(x, y, 4)
    if BY.pick then
      if st == BY.pick then BY.pick = nil; BY.aim_at(x, y)
      else BY.move(BY.pick, x, y); BY.pick = nil end
    elseif st and not shift_on() then
      BY.pick = st
      BY.say("WHERE TO?")
    else
      if shift_on() then use_shift() end
      BY.aim_at(x, y)
    end
  elseif r == 15 then
    if c == 1 then if BY.fire() then BY.say("FIRE!") else BY.say("NO SKULLS") end
    elseif c == 8 then BY.call_hand() end
  elseif r == 16 then
    if c == 7 then to_map()
    elseif c == 8 then toggle_play() end
  end
end

-- ---------- grid: RACEWAY ----------
-- kept to a minimum (SPIKE): rows 1-2 the bites, rows 3-14 the road (8 columns = the 8 lanes):
-- only the skulls (dimmer as they wear) and the cars. Press a car = pick it; press a skull = take it
-- away; press anywhere else on the road = drop a skull there. 16: SHIFT / MAP / PLAY
local function rw_cell_xy(c, r) return RW.LANE_X[c], 7 + (r - 3) * 10 + 5 end
local function rw_xy_cell(x, y)
  return util.clamp(math.floor((x - 9) / 6) + 1, 1, 8), util.clamp(3 + math.floor((y - 7) / 10), 3, 14)
end

-- a car on the grid: always two keys (SPIKE), from just below its front
local function rw_car_cell(cr)
  local c, r = rw_xy_cell(cr.x, RW.car_y(cr) + 3)
  return c, math.min(r, 13)
end

local function raceway_key(c, r, z)
  if r == 16 and c == 1 then
    if z == 1 then
      gshift, gshift_used = true, false
    else
      gshift = false
      if not gshift_used then gshift_armed = not gshift_armed end
    end
    return
  end
  if z == 0 then return end
  wake()
  if r <= 2 then
    local b = c + (r - 1) * 8
    if RW.has_bite(b) then RW.remove_bite(b) else RW.add(b) end
  elseif r <= 14 then
    local x, y = rw_cell_xy(c, r)
    local car
    for i, cr in ipairs(RW.CARS) do
      local cc, r0 = rw_car_cell(cr)
      if cc == c and (r == r0 or r == r0 + 1) then car = i end
    end
    if car then RW.pick(car) return end
    local sk = RW.skull_at(x, y, 4)
    if sk then RW.remove(sk); RW.say("BEGONE") return end
    local b
    for _ = 1, 32 do b = math.random(S.N) if not RW.has_bite(b) then break end end
    RW.add(b, c, RW.w_at(y))
  elseif r == 16 then
    if c == 7 then to_map()
    elseif c == 8 then toggle_play() end
  end
end

-- ---------- grid: DUNGEON ----------
-- kept clean (SPIKE): rows 1-2 the bites (lit while a creature in the room carries it), rows 3-14 the room,
-- dark but for a flash where something lands: press = drop the picked creature there (it falls to the floor
-- below); SHIFT + press = clear the creatures there. 15: keys 1-5 pick the creature (rat, bat, spider, slime,
-- zombie). 16: SHIFT / MAP / PLAY
local function dg_cell_xy(c, r) return (c - 1) * 8 + 4, 7 + (r - 3) * 10 + 5 end

local function dungeon_key(c, r, z)
  if r == 16 and c == 1 then
    if z == 1 then
      gshift, gshift_used = true, false
    else
      gshift = false
      if not gshift_used then gshift_armed = not gshift_armed end
    end
    return
  end
  if z == 0 then return end
  wake()
  if r <= 2 then
    local b = c + (r - 1) * 8
    if DG.has_bite(b) then DG.remove_bite(b) else DG.add(b) end
  elseif r <= 14 then
    local x, y = dg_cell_xy(c, r)
    if shift_on() then
      use_shift()
      DG.clear_at(x, y)
    elseif DG.drop(DG.KINDS[DG.pick], x, y) then
      DG.drops[#DG.drops + 1] = { c = c, r = r, t = 6 }
    end
  elseif r == 15 then
    if c <= #DG.KINDS then DG.pick = c end
  elseif r == 16 then
    if c == 7 then to_map()
    elseif c == 8 then toggle_play() end
  end
end

-- ---------- grid: DATA PIT ----------
-- rows 1-12 show the last 12 steps' bits (8 columns = 8 bits, bit 7 on the left), the step now bright at the
-- bottom. 14: hold a key = that bit forced ON; 15: hold = forced OFF; SHIFT + press latches either.
-- 16: SHIFT / MAP / PLAY
local function datapit_key(c, r, z)
  if r == 16 and c == 1 then
    if z == 1 then
      gshift, gshift_used = true, false
    else
      gshift = false
      if not gshift_used then gshift_armed = not gshift_armed end
    end
    return
  end
  if r == 14 or r == 15 then
    local kind = (r == 14) and "on" or "off"
    if z == 1 then
      wake()
      if shift_on() then
        DP.toggle_latch(kind, c)
        use_shift()
      else
        DP.hold(kind, c, true)
      end
    else
      DP.hold(kind, c, false)
    end
    return
  end
  if z == 0 then return end
  wake()
  if r == 16 then
    if c == 7 then to_map()
    elseif c == 8 then toggle_play() end
  end
end

-- ---------- grid: FACTORY ----------
-- rows 3-10: the factory. 3 = the horn (col 1) and the boss (col 8); 4, 6, 8, 10 = the
-- four belts (slots in the direction they run, the monster at the end); 5, 7, 9 = the
-- trapdoor key under the end of belts 1-3. 11-14 = faders, 15 = gestures, 16 = SHIFT/BOSS/MAP/PLAY
local FBELT_ROW = { 4, 6, 8, 10 }
local FMON_COL = { 8, 1, 8, 1 }
local function fac_col(b, k)
  if b == 1 then return k + 1 elseif b == 3 then return k end
  return 9 - k
end
local function fac_slot(b, c)
  for k = 1, #FA.BELTS[b].slots do if fac_col(b, k) == c then return k end end
end
local FFADERS = {
  { id = "fac_rate", opt = true, def = 4 },   -- v0.4.6: left = small gap, right = big gap
  { id = "fac_work", vals = { 0, 0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1 }, def = 5 },
  { id = "fac_trap", vals = { 0, 0.15, 0.3, 0.4, 0.5, 0.6, 0.8, 1 }, def = 5 },
  { id = "fac_lazy", vals = { 0, 0.05, 0.1, 0.2, 0.3, 0.45, 0.65, 1 }, def = 5 },
}
local FGEST = { "strike", "strike", "overtime", "overtime", "nofloor", "nofloor", "feed", "feed" }
local FGEST_NAME = { strike = "STRIKE", overtime = "OVERTIME", nofloor = "NO FLOOR", feed = "FEED" }

local function apply_fac_gestures()
  local was_strike = FA.gest.strike
  for _, name in ipairs({ "strike", "overtime", "nofloor", "feed" }) do
    FA.gest[name] = (held_gest[name] or 0) > 0 or latched[name] == true
  end
  if was_strike and not FA.gest.strike then FA.end_strike() end
end

local function factory_key(c, r, z)
  if r == 16 and c == 1 then
    if z == 1 then
      gshift, gshift_used = true, false
    else
      gshift = false
      if not gshift_used then gshift_armed = not gshift_armed end
    end
    return
  end
  if r == 15 then
    local name = FGEST[c]
    if z == 1 then
      if shift_on() then
        latched[name] = not latched[name]
        use_shift()
      else
        held_gest[name] = (held_gest[name] or 0) + 1
      end
      FA.say(FGEST_NAME[name])
    else
      held_gest[name] = math.max(0, (held_gest[name] or 0) - 1)
    end
    apply_fac_gestures()
    return
  end
  if z == 0 then return end
  wake()
  if r <= 2 then
    local b = c + (r - 1) * 8
    if FA.has_bite(b) then FA.remove_bite(b) else FA.add(b) end
  elseif r == 3 then
    if c == 8 then FA.call_boss()
    elseif c == 1 then FA.horn_n = 1000 end            -- the horn lets the next one go on the next tick
  elseif r <= 10 then
    for b = 1, 4 do
      if r == FBELT_ROW[b] then
        local k = fac_slot(b, c)
        if k == FA.BELTS[b].station then FA.kick(b)
        elseif k then FA.add_at(b, k) end
        return
      end
    end
    for b = 1, 3 do
      if r == FBELT_ROW[b] + 1 and c == fac_col(b, #FA.BELTS[b].slots) then FA.cycle_trap(b) return end
    end
  elseif r <= 14 then
    local f = FFADERS[r - 10]
    if f.opt then
      params:set(f.id, shift_on() and f.def or c)
    else
      params:set(f.id, shift_on() and f.vals[f.def] or f.vals[c])
    end
    if shift_on() then use_shift() end
    FA.say(LABEL[f.id]())
  elseif r == 16 then
    if c >= 3 and c <= 6 then FA.call_boss()
    elseif c == 7 then to_map()
    elseif c == 8 then toggle_play() end
  end
end

local MAP_DOWN, MAP_UP = 15, 2        -- the dim rows where the arrows are: down to the Dead Lands, back up to the caves
local function map_key(c, r, z)
  if z == 0 then return end
  wake()
  local page = M.page()
  -- v1.1: the arrows: "more below" on the caves, "back up" in the Dead Lands
  -- (SPIKE: the whole row, from anywhere on the map; the imp walks all the way without stopping)
  if page == 1 and r == MAP_DOWN then M.select(M.first_on(2)) return end
  if page == 2 and r == MAP_UP then M.select(M.last_on(1)) return end
  -- v1.2 cleanup (SPIKE): row 16, the two middle keys jump to map page 1 (the caves) / 2 (the Dead Lands),
  -- straight there (the imp doesn't walk it)
  if r == 16 then
    if c == 4 and page == 2 then M.jump(M.last_on(1)) end
    if c == 5 and page == 1 then M.jump(M.first_on(2)) end
    return
  end
  for i, pl in ipairs(M.PLACES) do
    if pl.page == page and c >= pl.gc[1] and c <= pl.gc[2] and r >= pl.gr[1] and r <= pl.gr[2] then
      if M.sel == i and not M.walking() then enter_selected() else M.select(i) end
      return
    end
  end
end

g.key = function(x, y, z)
  if SPL.active then
    if z == 1 then SPL.skip() end
    return
  end
  local c, r = dev_to_grid(x, y)
  if scene == "tower" then tower_key(c, r, z)
  elseif scene == "harp" then harp_key(c, r, z)
  elseif scene == "pachinko" then pachinko_key(c, r, z)
  elseif scene == "factory" then factory_key(c, r, z)
  elseif scene == "boneyard" then boneyard_key(c, r, z)
  elseif scene == "raceway" then raceway_key(c, r, z)
  elseif scene == "dungeon" then dungeon_key(c, r, z)
  elseif scene == "datapit" then datapit_key(c, r, z)
  else map_key(c, r, z) end
end

local gl = {}
local function gset(c, r, v)
  if c >= 1 and c <= gC and r >= 1 and r <= gR then
    gl[r] = gl[r] or {}
    if (gl[r][c] or 0) < v then gl[r][c] = v end
  end
end

local function grid_redraw_tower()
  -- bites
  for b = 1, S.N do
    local c, r = (b - 1) % 8 + 1, (b - 1) // 8 + 1
    local v = 2 + math.floor((S.heights[b] or 0) * 2)
    if T.has_bite(b) then v = 8 end
    if (T.bite_flash[b] or 0) > 0 then v = 15 end
    gset(c, r, v)
  end
  -- the tower: ledges, the Prince, imps, skulls
  local function cell(x, y) return math.floor(x / 8) + 1, math.floor((y - 7) / 12.5) + 3 end
  for _, l in ipairs(T.LEDGES) do
    for x = l[2], l[3], 4 do
      local c, r = cell(x, l[1])
      if r >= 3 and r <= 10 then gset(c, r, 2) end
    end
  end
  for y = 11, 46, 6 do local c, r = cell(32, y); gset(c, r, 3) end
  for _, imp in ipairs(T.IMPS) do
    local c, r = cell(imp.x + 2, imp.y + 4)
    gset(c, r, imp.jab > 0 and 15 or 5)
  end
  for _, sk in ipairs(T.skulls) do
    local x, y
    if sk.state == "juggle" then x, y = T.juggle_pos(sk) elseif sk.state == "fall" then x, y = sk.x, sk.y end
    if x and y >= 7 then
      local c, r = cell(x + 2, y + 3)
      if r >= 3 and r <= 10 then gset(c, r, sk.state == "fall" and 15 or 10) end
    end
  end
  -- faders
  for i, f in ipairs(FADERS) do
    local st = fader_step(f)
    for c = 1, 8 do gset(c, 10 + i, (c < st) and 4 or ((c == st) and 12 or 1)) end
  end
  -- gestures
  for c = 1, 8 do gset(c, 15, T.gest[GEST[c]] and 12 or 3) end
  -- bottom row: SHIFT, PIT, MAP, PLAY
  local blink = (frame // 8) % 2 == 0
  gset(1, 16, gshift and 15 or (gshift_armed and (blink and 15 or 4) or 4))
  local burning = 0
  for _, sk in ipairs(T.skulls) do if sk.state == "burn" then burning = burning + 1 end end
  for c = 3, 6 do
    local v = util.clamp(3 + burning * 2, 3, 11)
    if pit_down then
      local fill = math.floor((frame - pit_down) / PIT_HOLD * 4)
      if c - 3 < fill then v = 15 end
    end
    gset(c, 16, v)
  end
  gset(7, 16, 5)
  gset(8, 16, T.running and 12 or 4)
end

local function grid_redraw_harp()
  -- bites
  for b = 1, S.N do
    local c, r = (b - 1) % 8 + 1, (b - 1) // 8 + 1
    local v = 2 + math.floor((S.heights[b] or 0) * 2)
    if HP.has_bite(b) then v = 8 end
    if (HP.bite_flash[b] or 0) > 0 then v = 15 end
    gset(c, r, v)
  end
  -- the strings, one row each: dim = whole, dark = cut, bright where plucked
  local snap = HP.gest.snap
  for i, st in ipairs(HP.STR) do
    local r = i + 2
    local cut = snap or st.cut_t > 0
    for c = 1, 8 do
      local v = cut and ((c == 1 or c == 8) and 1 or 0) or ((st.detune ~= 0) and 5 or 3)
      gset(c, r, v)
    end
    if not cut and st.bend > 0.5 then
      local best, bd = 1, math.huge
      for c = 1, 8 do
        local dd = math.abs(string_x(i, c) - st.hit)
        if dd < bd then bd, best = dd, c end
      end
      gset(best, r, 15); gset(best - 1, r, 8); gset(best + 1, r, 8)
    end
  end
  -- falling skulls: on the row of the string just below them
  for _, sk in ipairs(HP.skulls) do
    if sk.state == "fall" then
      local bot = sk.y + 7
      for i, st in ipairs(HP.STR) do
        if bot <= st.y and bot > st.y - 9 then
          local c = util.clamp(math.floor((sk.x + 2 - st.x0) / math.max(1, st.x1 - st.x0) * 7 + 1.5), 1, 8)
          gset(c, i + 2, sk.doomed and 6 or 11)
          break
        end
      end
    end
  end
  -- faders
  for i, f in ipairs(HFADERS) do
    local st = fader_step(f)
    for c = 1, 8 do gset(c, 10 + i, (c < st) and 4 or ((c == st) and 12 or 1)) end
  end
  -- gestures
  for c = 1, 8 do gset(c, 15, HP.gest[HGEST[c]] and 12 or 3) end
  -- bottom row: SHIFT, MOUTH, MAP, PLAY
  local blink = (frame // 8) % 2 == 0
  gset(1, 16, gshift and 15 or (gshift_armed and (blink and 15 or 4) or 4))
  for c = 3, 6 do
    local v = (HP.jaw > 0) and 12 or 4
    if pit_down then
      local fill = math.floor((frame - pit_down) / PIT_HOLD * 4)
      if c - 3 < fill then v = 15 end
    end
    gset(c, 16, v)
  end
  gset(7, 16, 5)
  gset(8, 16, HP.running and 12 or 4)
end

local function grid_redraw_pachinko()
  -- bites
  for b = 1, S.N do
    local c, r = (b - 1) % 8 + 1, (b - 1) // 8 + 1
    local v = 2 + math.floor((S.heights[b] or 0) * 2)
    if PK.has_bite(b) then v = 8 end
    if (PK.bite_flash[b] or 0) > 0 then v = 15 end
    gset(c, r, v)
  end
  local function at(x, y, v)
    local c, r = pk_xy_cell(x, y)
    if r >= 3 and r <= 12 then gset(c, r, v) end
  end
  for _, pin in ipairs(PK.PINS) do at(pin.x, pin.y, pin.flash > 0 and 6 or 1) end
  for _, b in ipairs(PK.BUMPERS) do at(b.x, b.y, b.flash > 0 and 12 or 4) end
  at(PK.WHEEL.x, PK.WHEEL.y, PK.WHEEL.flash > 0 and 12 or 4)
  local ms = PK.maw.state
  local blink = (frame // 8) % 2 == 0
  at(PK.MAW.x, PK.MAW.y, (ms == "open") and (blink and 12 or 6) or ((ms == "chew") and 10 or 5))
  -- v0.3.1: skulls stay dim, the imps are the bright ones, so you can find them to call them home
  for _, sk in ipairs(PK.skulls) do
    if sk.state == "fall" or sk.state == "ride" then at(sk.x + 2, sk.y + 3, sk.doomed and 2 or 3) end
  end
  for _, imp in ipairs(PK.IMPS) do
    if imp.state ~= "park" then
      local c, r = pk_xy_cell(imp.x + 3, imp.y + 4)
      if r >= 3 and r <= 12 then gl[r] = gl[r] or {}; gl[r][c] = 15 end
    end
  end
  -- faders: drop time, then the two aims (mirrored, toward the middle)
  local st = nearest(PK_DROP, params:get("pk_drop"))
  for c = 1, 8 do gset(c, 13, (c < st) and 4 or ((c == st) and 12 or 1)) end
  local la = nearest(PK_AIM, params:get("pk_aim_l"))
  local ra = nearest(PK_AIM, params:get("pk_aim_r"))
  for i = 1, 4 do
    gset(i, 14, (i == la) and 12 or ((i < la) and 4 or 1))
    gset(9 - i, 14, (i == ra) and 12 or ((i < ra) and 4 or 1))
  end
  -- parking spots and gestures
  for i, c in ipairs({ 1, 8 }) do
    local imp = PK.IMPS[i]
    gset(c, 15, (imp.state == "park") and 12 or ((imp.state == "home") and (blink and 8 or 3) or 3))
  end
  for c = 2, 7 do gset(c, 15, PK.gest[PGEST[c]] and 12 or 3) end
  -- bottom row: SHIFT, MAW, MAP, PLAY
  gset(1, 16, gshift and 15 or (gshift_armed and (blink and 15 or 4) or 4))
  for c = 3, 6 do
    local v = (ms == "open") and 12 or 4
    if pit_down then
      local fill = math.floor((frame - pit_down) / PIT_HOLD * 4)
      if c - 3 < fill then v = 15 end
    end
    gset(c, 16, v)
  end
  gset(7, 16, 5)
  gset(8, 16, PK.running and 12 or 4)
end

local function grid_redraw_factory()
  local blink = (frame // 8) % 2 == 0
  for b = 1, S.N do
    local c, r = (b - 1) % 8 + 1, (b - 1) // 8 + 1
    local v = 2 + math.floor((S.heights[b] or 0) * 2)
    if FA.has_bite(b) then v = 8 end
    if (FA.bite_flash[b] or 0) > 0 then v = 15 end
    gset(c, r, v)
  end
  -- the horn (skulls waiting) and the boss
  local waiting, piped = 0, {}
  for _, sk in ipairs(FA.skulls) do
    if sk.state == "hold" then waiting = waiting + 1 end
    if sk.state == "pipe" then piped[#piped + 1] = sk end
  end
  gset(1, 3, (FA.horn_flash > 0) and 15 or (waiting > 0 and math.min(12, 3 + waiting * 2) or 2))
  gset(8, 3, (FA.boss.state == "home") and 8 or (blink and 15 or 5))
  -- skulls going back up the pipe (col 1, rising)
  for _, sk in ipairs(piped) do
    local r = math.floor(10 - sk.pipe_t * 7 + 0.5)
    gset(1, util.clamp(r, 3, 10), 12)
  end
  for b = 1, 4 do
    local bl = FA.BELTS[b]
    local row = FBELT_ROW[b]
    for k = 1, #bl.slots do gset(fac_col(b, k), row, 1) end
    local cnt = {}
    for _, sk in ipairs(FA.skulls) do
      if sk.state == "belt" and sk.b == b then cnt[sk.k] = (cnt[sk.k] or 0) + 1 end
    end
    for k, n in pairs(cnt) do gset(fac_col(b, k), row, math.min(10, 1 + n * 3)) end
    -- the imp at his station: slacking blinks bright
    local imp = FA.IMPS[b]
    local sc = fac_col(b, bl.station)
    local v = 6
    if imp.state == "slack" or FA.gest.strike then v = blink and 15 or 4
    elseif imp.anim > 0 then v = 12 end
    gl[row] = gl[row] or {}
    gl[row][sc] = math.max(v, (gl[row][sc] or 0))
    -- the monster
    gset(FMON_COL[b], row, (FA.mon_flash[b] > 0) and 15 or ((FA.mon[b] > 0) and 9 or 4))
    -- the trapdoor key under the belt's end
    if bl.trap then
      local t = FA.trap[b]
      local tv = (t == 2) and 13 or ((t == 3) and 2 or 6)
      if FA.trap_flash[b] > 0 then tv = 15 end
      gset(fac_col(b, #bl.slots), row + 1, tv)
    end
  end
  -- faders
  for i, f in ipairs(FFADERS) do
    local st = f.opt and params:get(f.id) or nearest(f.vals, params:get(f.id))
    for c = 1, 8 do gset(c, 10 + i, (c < st) and 4 or ((c == st) and 12 or 1)) end
  end
  for c = 1, 8 do gset(c, 15, FA.gest[FGEST[c]] and 12 or 3) end
  gset(1, 16, gshift and 15 or (gshift_armed and (blink and 15 or 4) or 4))
  for c = 3, 6 do gset(c, 16, (FA.boss.state == "home") and 5 or 12) end
  gset(7, 16, 5)
  gset(8, 16, FA.running and 12 or 4)
end

local function grid_redraw_boneyard()
  for b = 1, S.N do
    local c, r = (b - 1) % 8 + 1, (b - 1) // 8 + 1
    local v = 2 + math.floor((S.heights[b] or 0) * 2)
    if BY.has_bite(b) then v = 8 end
    if (BY.bite_flash[b] or 0) > 0 then v = 15 end
    gset(c, r, v)
  end
  local blink = (frame // 8) % 2 == 0
  local function at(x, y, v)
    local c, r = by_xy_cell(x, y)
    local row = gl[r]
    if not (row and row[c] and row[c] >= v) then gset(c, r, v) end
  end
  -- v1.2 cleanup (SPIKE): the grid shows only the bites and the graves. nothing that moves (cannon, skulls,
  -- undead, the hand, the imp, the aim marker): too confusing with all the action. A picked grave is lit full.
  for _, st in ipairs(BY.STONES) do
    local v = (st.flash > 0) and 8 or 4
    if BY.pick == st then v = 15 end
    at(st.x + st.dx + st.w / 2, st.yb - st.h / 2, v)
  end
  local h = BY.hand
  gset(1, 15, BY.recoil > 0 and 15 or 5)
  gset(8, 15, (h.state == "down") and 3 or (blink and 12 or 6))
  gset(1, 16, gshift and 15 or (gshift_armed and (blink and 15 or 4) or 4))
  gset(7, 16, 5)
  gset(8, 16, BY.running and 12 or 4)
end

local function grid_redraw_raceway()
  for b = 1, S.N do
    local c, r = (b - 1) % 8 + 1, (b - 1) // 8 + 1
    local v = 2 + math.floor((S.heights[b] or 0) * 2)
    if RW.has_bite(b) then v = 8 end
    if (RW.bite_flash[b] or 0) > 0 then v = 15 end
    gset(c, r, v)
  end
  local blink = (frame // 8) % 2 == 0
  -- skulls stay dim till they're gone (SPIKE: bright skulls got mixed up with the cars)
  for _, sk in ipairs(RW.skulls) do
    if not sk.dust then
      local v = 4
      RW.skull_rows(sk, 5, function(y)
        if y >= 7 and y <= 127 then local _, r = rw_xy_cell(0, y); gset(sk.lane, r, v) end
      end)
    end
  end
  for i, cr in ipairs(RW.CARS) do                        -- a car: two keys, front and back
    local v = 12
    if i == RW.sel and RW.sel_t > 0 then v = blink and 15 or 8 end
    local c, r0 = rw_car_cell(cr)
    gset(c, r0, v); gset(c, r0 + 1, v)
  end
  gset(1, 16, gshift and 15 or (gshift_armed and (blink and 15 or 4) or 4))
  gset(7, 16, 5)
  gset(8, 16, RW.running and 12 or 4)
end

local function grid_redraw_dungeon()
  for b = 1, S.N do
    local c, r = (b - 1) % 8 + 1, (b - 1) // 8 + 1
    local v = 2 + math.floor((S.heights[b] or 0) * 2)
    if DG.has_bite(b) then v = 8 end
    if (DG.bite_flash[b] or 0) > 0 then v = 15 end
    gset(c, r, v)
  end
  local blink = (frame // 8) % 2 == 0
  for _, d in ipairs(DG.drops) do gset(d.c, d.r, 12) end
  for i = 1, #DG.KINDS do gset(i, 15, (i == DG.pick) and 12 or 4) end
  gset(1, 16, gshift and 15 or (gshift_armed and (blink and 15 or 4) or 4))
  gset(7, 16, 5)
  gset(8, 16, DG.running and 12 or 4)
end

local function grid_redraw_datapit()
  for k = 0, 11 do
    local t = DP.t - k
    local v = (t >= 1 and k < 25) and DP.slots[t % 25]      -- (what really played, fallback and all)
    if v then
      local r = 12 - k
      for b = 0, 7 do
        local on = ((v >> (7 - b)) & 1) == 1
        gset(b + 1, r, on and ((k == 0) and 15 or 6) or ((k == 0) and 2 or 0))
      end
    end
  end
  -- 14 / 15: forced ON / OFF (held bright, latched a little less, else a faint guide)
  for c = 1, 8 do
    for r, kind in pairs({ [14] = "on", [15] = "off" }) do
      local lv = DP.held[kind][c] and 15 or (DP.latch[kind][c] and 10 or ((r == 14) and 3 or 1))
      gset(c, r, lv)
    end
  end
  local blink = (frame // 8) % 2 == 0
  gset(1, 16, gshift and 15 or (gshift_armed and (blink and 15 or 4) or 4))
  gset(7, 16, 5)
  gset(8, 16, DP.running and 12 or 4)
end

local function grid_redraw_map()
  local page = M.page()
  for c = 1, 8 do gset(c, (page == 1) and MAP_DOWN or MAP_UP, 3) end
  for _, pt in ipairs(M.path_in(page)) do
    local r = math.floor(pt[2] / 8) + 1
    if r ~= ((page == 1) and MAP_DOWN or MAP_UP) then gset(math.floor(pt[1] / 8) + 1, r, 1) end
  end
  local blink = (frame // 8) % 2 == 0
  for i, pl in ipairs(M.PLACES) do
    if pl.page ~= page then goto next end
    local v = pl.open and 8 or (pl.reveal >= 1 and 5 or 3)
    if i == M.sel and blink then v = v + 4 end
    for c = pl.gc[1], pl.gc[2] do for r = pl.gr[1], pl.gr[2] do gset(c, r, v) end end
    ::next::
  end
  local c, r = M.imp_cell()
  gset(c, r, 15)
  gset(4, 16, (page == 1) and 15 or 4)                -- the page keys: the page you're on is lit bright
  gset(5, 16, (page == 2) and 15 or 4)
end

local function grid_redraw()
  if not alive then return end
  gl = {}
  if not SPL.active then
    if scene == "tower" then grid_redraw_tower()
    elseif scene == "harp" then grid_redraw_harp()
    elseif scene == "pachinko" then grid_redraw_pachinko()
    elseif scene == "factory" then grid_redraw_factory()
    elseif scene == "boneyard" then grid_redraw_boneyard()
    elseif scene == "raceway" then grid_redraw_raceway()
    elseif scene == "dungeon" then grid_redraw_dungeon()
    elseif scene == "datapit" then grid_redraw_datapit()
    else grid_redraw_map() end
  end
  g:all(0)
  for r, row in pairs(gl) do
    for c, v in pairs(row) do
      local x, y = grid_to_dev(c, r)
      g:led(x, y, v)
    end
  end
  g:refresh()
end

-- ---------- arc (4 rings, rings count from the top) ----------
local ar = arc.connect()
-- v0.1.3: everything turned 90 deg counterclockwise from v0.1.2, so the
-- start / middle of each ring sits at the top as you look at it.
-- the other choices turn it further, clockwise, in case an arc sits differently.
local ARC_ORIENT = { "portrait", "turn 90", "turn 180", "turn 270" }
local ARC_TURN = { 180, 270, 0, 90 }
local ARC_SENS = { "slow", "medium", "fast" }
local ARC_SENS_F = { 0.5, 1, 2 }
local arc_acc = { 0, 0, 0, 0 }

local function arc_sens() return ARC_SENS_F[params:get("arc_speed")] or 1 end
local function arc_page2() return k1 or gshift end

local function led_at(deg)
  local o = params.lookup["arc_orient"] and ARC_TURN[params:get("arc_orient")] or 180
  return math.floor(((deg + o) % 360) / 360 * 64 + 0.5) % 64 + 1
end

local function arc_steps(n, d, size)
  arc_acc[n] = arc_acc[n] + d
  local st = 0
  while arc_acc[n] >= size do arc_acc[n] = arc_acc[n] - size; st = st + 1 end
  while arc_acc[n] <= -size do arc_acc[n] = arc_acc[n] + size; st = st - 1 end
  return st
end

ar.delta = function(n, d)
  if SPL.active then SPL.skip() return end
  wake()
  if scene == "map" then
    if M.walking() then arc_acc[n] = 0 return end   -- v0.2.3: let him reach the place first
    local st = arc_steps(n, d, 60)
    if st ~= 0 then M.delta(st) end
    return
  end
  local s = d * 0.1 * arc_sens()
  if scene == "datapit" then
    if arc_page2() then
      if n == 1 or n == 2 then
        local st = arc_steps(n, d, 40)
        if st ~= 0 then DP.set_num(n, st) end
      elseif n == 3 then pdelta("pdm_verb", s)
      else pdelta("dp_width", s) end
    else
      if n == 3 then pdelta("dp_busy", s)
      elseif n == 4 then pdelta("dp_fx", s)
      else
        local st = arc_steps(n, d, 60)
        if st ~= 0 then pdelta((n == 1) and "dp_formula" or "dp_div", st) end
      end
    end
    return
  end
  if scene == "dungeon" then
    if arc_page2() then
      if n == 1 then pdelta("dg_treasure", s)
      elseif n == 2 then pdelta("dg_big", s)
      elseif n == 3 then pdelta("pdm_verb", s)
      else
        local st = arc_steps(n, d, 60)
        if st ~= 0 then pdelta("dg_size", st) end
      end
    else
      pdelta(({ "dg_speed", "dg_crowd", "dg_danger", "dg_fx" })[n], s)
    end
    return
  end
  if scene == "raceway" then
    if arc_page2() then
      if n == 2 then pdelta("rw_steer", s)
      elseif n == 3 then pdelta("pdm_verb", s)
      else
        local st = arc_steps(n, d, 60)
        -- round 5 (SPIKE): ring 1 = skull repeat (lap length was here and on ring 4 too)
        if st ~= 0 then pdelta((n == 1) and "rw_repeat" or "rw_skulls", st) end
      end
    elseif n <= 3 then                                -- rings 1-3: one car each, turn = nudge it
      if RW.sel ~= n then RW.sel = n end
      RW.nudge(d * 0.05 * arc_sens())
    elseif params:get("rw_mode") == 2 then
      local st = arc_steps(n, d, 60)
      if st ~= 0 then pdelta("rw_lap", st) end
    else
      pdelta("rw_speed", s)
    end
    return
  end
  if scene == "boneyard" then
    if arc_page2() then
      if n == 2 then pdelta("by_respawn", s * 10)
      elseif n == 3 then pdelta("pdm_verb", s)
      else
        local st = arc_steps(n, d, 60)
        if st ~= 0 then pdelta((n == 1) and "by_crush" or "by_skulls", st) end
      end
    else
      if n == 1 and params:get("by_mode") == 2 then
        local st = arc_steps(n, d, 60)
        if st ~= 0 then pdelta("by_div", st) end
      else
        pdelta(({ "by_rate", "by_aim_y", "by_aim_x", "by_spread" })[n], s)
      end
    end
    return
  end
  if scene == "factory" then
    if arc_page2() then
      if n == 3 then pdelta("pdm_verb", s)
      else
        local st = arc_steps(n, d, 60)
        if st ~= 0 then pdelta(({ "fac_jam", "fac_belt", nil, "fac_skulls" })[n], st) end
      end
    else
      if n == 1 then
        local st = arc_steps(n, d, 60)
        -- v0.4.6 (SPIKE): turn right = a bigger gap (up to 16 belt ticks between skulls)
        if st ~= 0 then pdelta("fac_rate", st) end
      else
        pdelta(({ nil, "fac_work", "fac_trap", "fac_lazy" })[n], s)
      end
    end
    return
  end
  if scene == "pachinko" then
    if arc_page2() then
      if n == 2 then pdelta("pk_meddle", s)
      elseif n == 3 then pdelta("pdm_verb", s)
      else
        local st = arc_steps(n, d, 60)
        if st ~= 0 then pdelta((n == 1) and "pk_maw_hits" or "pk_skulls", st) end
      end
    else
      pdelta(({ "pk_drop", "pk_aim_l", "pk_aim_r", "pk_bounce" })[n], s)
    end
    return
  end
  if scene == "harp" then
    if arc_page2() then
      if n == 3 then pdelta("pdm_verb", s)
      else
        local st = arc_steps(n, d, 60)
        if st ~= 0 then pdelta(({ "harp_scale", "harp_root", nil, "harp_skulls" })[n], st) end
      end
    else
      pdelta(({ "harp_drop", "harp_tension", "harp_blend", "harp_ring" })[n], s)
    end
    return
  end
  if arc_page2() then
    if n == 1 then pdelta("clumsy", s)
    elseif n == 2 then local st = arc_steps(n, d, 60); if st ~= 0 then pdelta("catch_speed", st) end
    elseif n == 3 then pdelta("pdm_verb", s)
    else local st = arc_steps(n, d, 60); if st ~= 0 then pdelta("max_skulls", st) end end
  else
    local ids = { "throw", "flick", "mangle", "burn_rate" }
    pdelta(ids[n], s)
  end
end

local function ring_fill(n, frac, lv)
  local k = math.floor(util.clamp(frac, 0, 1) * 64 + 0.5)
  if k == 0 then ar:led(n, led_at(0), 2) return end
  for i = 0, k - 1 do ar:led(n, led_at(i * 360 / 64), lv) end
end

local function arc_redraw()
  if not alive then return end
  ar:all(0)
  if SPL.active then ar:refresh() return end
  if scene == "map" then
    for i = 1, #M.PLACES do
      local deg = (i - 1) * 360 / #M.PLACES
      ar:led(1, led_at(deg), i == M.sel and 15 or (M.PLACES[i].open and 6 or 2))
    end
    ar:refresh()
    return
  end
  if scene == "datapit" then
    if arc_page2() then
      for n = 1, 2 do
        local F = DP.FORMULAS[params:get("dp_formula")]
        local v = DP.num(n)
        if v then ring_fill(n, (v - F.lo[n]) / math.max(1, F.hi[n] - F.lo[n]), 5) end
      end
      ring_fill(3, params:get("pdm_verb"), 5)
      ring_fill(4, params:get("dp_width"), 5)
    else
      local f = params:get("dp_formula")
      for i = 1, #DP.FORMULAS do ar:led(1, led_at((i - 1) * 360 / #DP.FORMULAS), (i == f) and 15 or 3) end
      local dv = params:get("dp_div")
      for i = 1, #DP.DIVS do ar:led(2, led_at((i - 1) * 360 / #DP.DIVS), (i == dv) and 15 or 3) end
      ring_fill(3, params:get("dp_busy"), 5)
      ring_fill(4, params:get("dp_fx"), 5)
    end
    ar:refresh()
    return
  end
  if scene == "dungeon" then
    if arc_page2() then
      ring_fill(1, params:get("dg_treasure"), 5)
      ring_fill(2, params:get("dg_big"), 5)
      ring_fill(3, params:get("pdm_verb"), 5)
      local sz = params:get("dg_size")
      for i = 1, #DG.SIZES do ar:led(4, led_at((i - 1) * 360 / #DG.SIZES), (i == sz) and 15 or 3) end
    else
      ring_fill(1, params:get("dg_speed"), 5)
      ring_fill(2, params:get("dg_crowd"), 5)
      ring_fill(3, params:get("dg_danger"), 5)
      ring_fill(4, params:get("dg_fx"), 5)
      -- ring 1: a bright mark for the imp's energy
      local e = DG.imp and DG.imp.energy or 0
      for i = 1, DG.max_energy() do ar:led(1, led_at(180 + (i - 3) * 12), (i <= e) and 15 or 1) end
    end
    ar:refresh()
    return
  end
  if scene == "raceway" then
    if arc_page2() then
      local rp = params:get("rw_repeat")
      for i = 1, #RW.REPEATS do ar:led(1, led_at((i - 1) * 360 / #RW.REPEATS), (i == rp) and 15 or 3) end
      ring_fill(2, params:get("rw_steer"), 5)
      ring_fill(3, params:get("pdm_verb"), 5)
      local mx, cnt = params:get("rw_skulls"), RW.count()
      for i = 1, 16 do
        local v = (i <= cnt) and 12 or ((i <= mx) and 3 or 0)
        if v > 0 then ar:led(4, led_at((i - 1) * 360 / 16), v) end
      end
    else
      -- 1-3: each car, a pointer where it is across the road (brighter for the picked one), flashing on a crunch
      for i = 1, 3 do
        local cr = RW.CARS[i]
        local f = util.clamp((cr.x - 9) / 46, 0, 1)
        local hi = (i == RW.sel) and 15 or 9
        if cr.kick > 0 then hi = 15 end
        for k = -2, 2 do ar:led(i, led_at(f * 300 + k * 6), (k == 0) and hi or ((i == RW.sel) and 5 or 2)) end
      end
      if params:get("rw_mode") == 2 then              -- 4: where we are in the lap
        local L = RW.lap_px()
        local bars = params:get("rw_lap")
        for i = 1, bars do ar:led(4, led_at((i - 1) * 360 / bars), 4) end
        ar:led(4, led_at((RW.dist % L) / L * 359), 15)
      else
        ring_fill(4, params:get("rw_speed"), 5)
      end
    end
    ar:refresh()
    return
  end
  if scene == "boneyard" then
    if arc_page2() then
      -- 1: crush time (1 beat - 4 bars), the crush creeping round while the hand has a skull
      local cb = params:get("by_crush")
      for i = 1, #BY.CRUSH do ar:led(1, led_at((i - 1) * 360 / #BY.CRUSH), (i == cb) and 15 or 3) end
      local h = BY.hand
      if h.state == "crush" then ar:led(1, led_at(util.clamp(h.t / math.max(0.1, h.dur), 0, 1) * 359), 10) end
      ring_fill(2, (params:get("by_respawn") - 2) / 28, 5)
      ring_fill(3, params:get("pdm_verb"), 5)
      local mx, cnt = params:get("by_skulls"), BY.count()
      for i = 1, 16 do
        local v = (i <= cnt) and 12 or ((i <= mx) and 3 or 0)
        if v > 0 then ar:led(4, led_at((i - 1) * 360 / 16), v) end
      end
    else
      if params:get("by_mode") == 2 then
        local dv = params:get("by_div")
        for i = 1, #BY.DIVS do
          ar:led(1, led_at((i - 1) * 360 / #BY.DIVS), (i == dv) and ((BY.recoil > 0) and 15 or 12) or 3)
        end
      else
        ring_fill(1, params:get("by_rate"), 3)
        ar:led(1, led_at(util.clamp(BY.fire_t / BY.fire_secs(), 0, 1) * 359), 13)
      end
      -- aims: pointers
      local ay, ax = params:get("by_aim_y"), params:get("by_aim_x")
      for k = -2, 2 do
        ar:led(2, led_at(ay * 300 + k * 6), (k == 0) and 15 or 5)
        ar:led(3, led_at(ax * 300 + k * 6), (k == 0) and 15 or 5)
      end
      ring_fill(4, params:get("by_spread"), 5)
    end
    ar:refresh()
    return
  end
  if scene == "factory" then
    if arc_page2() then
      -- 1: jam size (2-8), with the biggest pile lit up to it
      local jam, big = params:get("fac_jam"), 0
      for b = 1, 4 do big = math.max(big, FA.pile(b)) end
      for i = 1, 8 do
        local v = (i <= big) and 12 or ((i <= jam) and 4 or 1)
        if i == jam then v = math.max(v, 9) end
        ar:led(1, led_at((i - 1) * 360 / 8), v)
      end
      local bs = params:get("fac_belt")
      for i = 1, #FA.BELT_NAMES do ar:led(2, led_at((i - 1) * 360 / #FA.BELT_NAMES), i == bs and 15 or 3) end
      ring_fill(3, params:get("pdm_verb"), 5)
      local mx, cnt = params:get("fac_skulls"), FA.count()
      for i = 1, 16 do
        local v = (i <= cnt) and 12 or ((i <= mx) and 3 or 0)
        if v > 0 then ar:led(4, led_at((i - 1) * 360 / 16), v) end
      end
    else
      -- 1: skull gap, 8 positions, lit when the horn lets one go
      -- (v0.4.6: clockwise = bigger gap, 1 at the start of the ring, 16 at the end)
      local rt = params:get("fac_rate")
      for i = 1, 8 do
        ar:led(1, led_at((i - 1) * 360 / 8), (i == rt) and ((FA.horn_flash > 0) and 15 or 12) or 3)
      end
      local busy = 0
      for b = 1, 4 do busy = math.max(busy, FA.IMPS[b].anim) end
      ring_fill(2, params:get("fac_work"), 3 + math.min(busy, 8))
      local tf = 0
      for b = 1, 3 do tf = math.max(tf, FA.trap_flash[b]) end
      ring_fill(3, params:get("fac_trap"), 3 + tf * 2)
      ring_fill(4, params:get("fac_lazy"), 3 + math.floor(FA.slack_flash))
    end
    ar:refresh()
    return
  end
  if scene == "pachinko" then
    if arc_page2() then
      local need = params:get("pk_maw_hits")
      for i = 1, need do ar:led(1, led_at((i - 1) * 360 / 12), (i <= PK.maw.hits) and 15 or 4) end
      ring_fill(2, params:get("pk_meddle"), 5)
      ring_fill(3, params:get("pdm_verb"), 5)
      local mx, cnt = params:get("pk_skulls"), PK.count()
      for i = 1, 16 do
        local v = (i <= cnt) and 12 or ((i <= mx) and 3 or 0)
        if v > 0 then ar:led(4, led_at((i - 1) * 360 / 16), v) end
      end
    else
      ring_fill(1, params:get("pk_drop"), 3)
      ar:led(1, led_at(util.clamp(PK.drop_t / PK.drop_secs(), 0, 1) * 359), 13)
      -- aims: a pointer swinging like the chute (steep at the top, flat round the side)
      local la, ra = params:get("pk_aim_l"), params:get("pk_aim_r")
      for k = -2, 2 do
        ar:led(2, led_at(la * 180 + k * 6), (k == 0) and 15 or 5)
        ar:led(3, led_at(360 - ra * 180 + k * 6), (k == 0) and 15 or 5)
      end
      local hit = 0
      for _, b in ipairs(PK.BUMPERS) do hit = math.max(hit, b.flash) end
      ring_fill(4, params:get("pk_bounce"), 3 + math.min(hit, 6))
    end
    ar:refresh()
    return
  end
  if scene == "harp" then
    if arc_page2() then
      local sc = params:get("harp_scale")
      for i = 1, #HP.SCALES do ar:led(1, led_at((i - 1) * 360 / #HP.SCALES), i == sc and 15 or 3) end
      local rt = params:get("harp_root")
      for i = 1, 12 do ar:led(2, led_at((i - 1) * 30), i == rt and 15 or 3) end
      ring_fill(3, params:get("pdm_verb"), 5)
      local mx, cnt = params:get("harp_skulls"), HP.count()
      for i = 1, 16 do
        local v = (i <= cnt) and 12 or ((i <= mx) and 3 or 0)
        if v > 0 then ar:led(4, led_at((i - 1) * 360 / 16), v) end
      end
    else
      -- 1: drop time (up = longer), with a dot creeping round to the next drop
      ring_fill(1, params:get("harp_drop"), 3)
      ar:led(1, led_at(util.clamp(HP.drop_t / HP.drop_secs(), 0, 1) * 359), 13)
      -- 2: bounce, flashes when a string is hit
      local hit = 0
      for _, st in ipairs(HP.STR) do hit = math.max(hit, st.flash) end
      ring_fill(2, params:get("harp_tension"), 3 + hit * 2)
      -- 3: bite <-> string
      ring_fill(3, params:get("harp_blend"), 5)
      -- 4: ring time (log), fading after every pluck
      local rf = math.log(params:get("harp_ring") / 0.1) / math.log(80)
      local b = 0
      for _, st in ipairs(HP.STR) do b = math.max(b, st.bend) end
      ring_fill(4, rf, 3 + math.floor(math.min(b, 4) * 2.5))
    end
    ar:refresh()
    return
  end
  if arc_page2() then
    ring_fill(1, params:get("clumsy"), 3 + math.floor(T.flash.drop * 10))
    local cs = params:get("catch_speed")
    for i = 1, #CATCH do
      local deg = (i - 1) * 360 / #CATCH
      ar:led(2, led_at(deg), i == cs and 15 or 3)
    end
    ring_fill(3, params:get("pdm_verb"), 5)
    local mx, cnt = params:get("max_skulls"), T.count()
    for i = 1, 16 do
      local v = (i <= cnt) and 12 or ((i <= mx) and 3 or 0)
      if v > 0 then ar:led(4, led_at((i - 1) * 360 / 16), v) end
    end
  else
    -- 1: throw height, with the juggled skulls flying round it
    ring_fill(1, params:get("throw"), 3)
    for _, sk in ipairs(T.skulls) do
      if sk.state == "juggle" then
        local _, _, t = T.juggle_pos(sk)
        ar:led(1, led_at(t * 360), 13)
      end
    end
    -- 2: flick strength, flashes on every strike
    ring_fill(2, params:get("flick"), 3 + math.floor(T.flash.strike * 10))
    -- 3: mangle, flashes when a skull changes
    ring_fill(3, params:get("mangle"), 3 + math.floor(T.flash.mangle * 10))
    -- 4: burn time, with the fire flickering round it
    ring_fill(4, params:get("burn_rate"), 3)
    for _, sk in ipairs(T.skulls) do
      if sk.state == "burn" then
        for _ = 1, 2 do ar:led(4, math.random(1, 64), math.random(8, 15)) end
      end
    end
  end
  ar:refresh()
end

-- ---------- params ----------
-- v1.1 (SPIKE: one long list was tedious): what every place shares is on the first page, then a sub page
-- for each place, then SETUP. add_group's number = how many params follow in that sub page: keep it right
-- when adding one (_dev/test_params.lua checks)
local function setup_params()
  params:add_separator("pandemonoizium", "pandemoNOIZium")

  params:add_separator("pdm_sample", "sample")
  params:add_file("sample", "sample", _path.audio)
  params:set_action("sample", function(path) S.load(path) end)
  -- v0.3.1: go back to the built-in hell kit (norns' file picker can't un-pick a file)
  params:add_trigger("clear_sample", "clear sample (hell kit)")
  params:set_action("clear_sample", function()
    params:set("sample", _path.audio, true)
    S.load(nil)
    say("HELL KIT")
  end)
  params:add_option("slicing", "slicing", { "equal", "hits", "fixed" }, 1)
  params:set_action("slicing", function() S.build() end)
  params:add_control("smp_start", "sample start", controlspec.new(0, 1, "lin", 0.001, 0, ""), pct)
  params:set_action("smp_start", function() S.build() end)
  params:add_control("smp_end", "sample end", controlspec.new(0, 1, "lin", 0.001, 1, ""), pct)
  params:set_action("smp_end", function() S.build() end)
  params:add_number("bite_fixed", "fixed bite (ms)", 20, 2000, 250)
  params:set_action("bite_fixed", function() S.build() end)
  params:add_number("bite_max", "max bite length (ms)", 20, 2000, 500)
  params:set_action("bite_max", function() S.build() end)

  params:add_separator("pdm_sound", "sound")
  params:add_control("out_level", "output level", controlspec.new(0, 1, "lin", 0.01, 0.8, ""), pct)
  params:set_action("out_level", function(v) engine.amp(v) end)
  params:add_control("bite_level", "bite level", controlspec.new(0, 1, "lin", 0.01, 0.8, ""), pct)
  params:add_control("click_level", "bounce clicks", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("pdm_verb", "reverb", controlspec.new(0, 1, "lin", 0.01, 0.2, ""), pct)
  params:set_action("pdm_verb", function(v) engine.verb(v) end)
  params:add_control("pdm_room", "reverb room", controlspec.new(0, 1, "lin", 0.01, 0.6, ""), pct)
  params:set_action("pdm_room", function(v) engine.room(v) end)
  params:add_option("reborn", "reborn skulls", { "new bite", "same bite" }, 1)

  params:add_separator("pdm_places", "places")

  params:add_group("pdm_tower", "TOWER", 11)
  params:add_number("max_skulls", "max skulls", 1, 16, 6)
  params:set_action("max_skulls", function() if scene == "tower" then T.trim() end end)
  params:add_option("when_full", "when full", { "do nothing", "drop the oldest" }, 1)
  params:add_number("start_skulls", "skulls at start", 0, 16, 3)
  params:add_option("catch_speed", "catch speed", CATCH, 5)
  params:add_control("throw", "throw height", controlspec.new(0, 1, "lin", 0.01, 0.4, ""), pct)
  params:add_control("clumsy", "clumsiness", controlspec.new(0, 1, "lin", 0.005, T.clumsy_knob(0.15), ""),
    function(p) return string.format("%d%%", math.floor(T.clumsy_chance(p:get()) * 100 + 0.5)) end)
  params:add_control("flick", "flick strength", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("imp_aim", "imp aim", controlspec.new(0, 1, "lin", 0.01, 0.6, ""), pct)
  params:add_control("mangle", "mangle", controlspec.new(0, 1, "lin", 0.01, 0.7, ""), pct)
  params:add_control("burn_rate", "burn time", controlspec.new(0, 1, "lin", 0.01, 0.5, ""),
    function(p) return string.format("%.1f s", burn_secs(p:get())) end)
  params:add_control("burn_level", "burn level", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)

  params:add_group("pdm_harp", "HARP", 11)
  params:add_number("harp_skulls", "max skulls", 1, 16, 5)
  params:set_action("harp_skulls", function() if scene == "harp" then HP.trim() end end)
  params:add_number("harp_start", "skulls at start", 0, 16, 3)
  params:add_control("harp_drop", "drop time", controlspec.new(0, 1, "lin", 0.01, 0.38, ""),
    function() return string.format("%.2f s", HP.drop_secs()) end)
  params:add_control("harp_tension", "bounce", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("harp_scatter", "random bounce", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("harp_blend", "bite <> string", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("harp_ring", "ring time", controlspec.new(0.1, 8, "exp", 0.01, 1.5, "s"))
  params:add_option("harp_scale", "scale", HP.SCALES, 2)
  params:add_option("harp_root", "root", HP.NOTES, 1)
  params:add_control("harp_twang", "knife twang", controlspec.new(0, 1, "lin", 0.01, 0.65, ""), pct)
  params:add_control("harp_guard", "flicker guard", controlspec.new(0, 1, "lin", 0.01, 0.35, ""), pct)

  params:add_group("pdm_pachinko", "PACHINKO", 13)
  params:add_number("pk_skulls", "max skulls", 1, 16, 6)
  params:set_action("pk_skulls", function() if scene == "pachinko" then PK.trim() end end)
  params:add_number("pk_start", "skulls at start", 0, 16, 3)
  params:add_control("pk_drop", "drop time", controlspec.new(0, 1, "lin", 0.01, 0.38, ""),
    function() return string.format("%.2f s", PK.drop_secs()) end)
  params:add_control("pk_aim_l", "left aim", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("pk_aim_r", "right aim", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("pk_bounce", "bounce", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("pk_meddle", "meddle", controlspec.new(0, 1, "lin", 0.01, 0.6, ""), pct)
  params:add_control("pk_sink", "sink time", controlspec.new(0.5, 10, "lin", 0.1, 3, "s"))
  params:add_number("pk_maw_hits", "hits to open the maw", 1, 12, 3)
  params:add_control("pk_maw_wait", "maw stays open", controlspec.new(1, 30, "lin", 0.5, 6, "s"))
  params:add_control("pk_chew", "chew time", controlspec.new(0.3, 8, "lin", 0.1, 2.5, "s"))
  params:add_control("pk_maw_fx", "maw savagery", controlspec.new(0, 1, "lin", 0.01, 0.8, ""), pct)
  params:add_control("pk_buer_long", "buer long rides", controlspec.new(0, 1, "lin", 0.01, 0.25, ""), pct)

  params:add_group("pdm_factory", "FACTORY", 13)
  params:add_number("fac_skulls", "max skulls", 1, 16, 6)
  params:set_action("fac_skulls", function() if scene == "factory" then FA.trim() end end)
  params:add_number("fac_start", "skulls at start", 0, 16, 3)
  params:add_option("fac_rate", "skull gap (ticks)", { "1", "2", "3", "4", "6", "8", "12", "16" }, 4)
  params:add_option("fac_belt", "belt speed", FA.BELT_NAMES, 3)
  params:add_control("fac_work", "work speed", controlspec.new(0, 1, "lin", 0.01, 0.6, ""), pct)
  params:add_control("fac_trap", "trapdoors", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("fac_lazy", "laziness", controlspec.new(0, 1, "lin", 0.01, 0.3, ""), pct)
  params:add_number("fac_jam", "jam size", 2, 8, 4)
  params:add_control("fac_bite", "monster bite", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("fac_echo", "echo feedback", controlspec.new(0, 1, "lin", 0.01, 0.55, ""), pct)
  params:add_control("fac_drive", "furnace drive", controlspec.new(0, 1, "lin", 0.01, 0.7, ""), pct)
  params:add_control("fac_smear", "grind smear", controlspec.new(0, 1, "lin", 0.01, 0.6, ""), pct)
  params:add_control("fac_regurg", "spit back up", controlspec.new(0, 1, "lin", 0.01, 0.75, ""), pct)

  params:add_group("pdm_boneyard", "BONEYARD", 15)
  params:add_number("by_skulls", "max skulls", 1, 16, 8)
  params:set_action("by_skulls", function() if scene == "boneyard" then BY.trim() end end)
  params:add_number("by_start", "skulls at start", 0, 16, 4)
  params:add_option("by_mode", "cannon fires", { "free", "on the clock" }, 1)
  params:add_control("by_rate", "fire rate", controlspec.new(0, 1, "lin", 0.01, 0.4, ""),
    function() return string.format("every %.2f s", BY.fire_secs()) end)
  params:add_option("by_div", "fire division", BY.DIVS, 3)
  params:add_control("by_aim_x", "aim left/right", controlspec.new(0, 1, "lin", 0.01, 0.55, ""), pct)
  params:add_control("by_aim_y", "aim far/near", controlspec.new(0, 1, "lin", 0.01, 0.7, ""), pct)
  params:add_control("by_spread", "spread", controlspec.new(0, 1, "lin", 0.01, 0.3, ""), pct)
  params:add_control("by_bounce", "bounce", controlspec.new(0, 1, "lin", 0.01, 0.35, ""), pct)
  params:add_option("by_sound", "sound", { "ringing", "sample + effects" }, 1)
  params:add_option("by_crush", "crush time", BY.CRUSH, 2)
  params:add_option("by_keep", "fire while crushing", { "off", "on" }, 1)   -- v1.1 (SPIKE): off, the hand stops everything
  params:add_option("by_stutter", "quake", { "off", "on" }, 2)         -- off = no shaking, no stutter
  params:set_action("by_stutter", function(v) if v == 1 then BY.quake_stop() end end)
  params:add_option("by_hand", "the hand", BY_HAND, 3)
  params:add_control("by_respawn", "undead respawn", controlspec.new(2, 30, "lin", 0.5, 8, "s"))

  params:add_group("pdm_raceway", "RACEWAY", 12)
  params:add_number("rw_skulls", "max skulls", 1, 16, 8)
  params:set_action("rw_skulls", function() if scene == "raceway" then RW.trim() end end)
  params:add_number("rw_start", "skulls at start", 0, 16, 4)
  params:add_option("rw_mode", "road runs", { "free", "on the clock" }, 2)
  params:set_action("rw_mode", function() RW.rebase() end)
  params:add_control("rw_speed", "road speed", controlspec.new(0, 1, "lin", 0.01, 0.4, ""),
    function() return string.format("%d px/s", math.floor(RW.speed_px() + 0.5)) end)
  params:add_number("rw_lap", "lap length (bars)", 1, 16, 4)
  local lap_was = 4
  params:set_action("rw_lap", function(v)
    if v ~= lap_was then RW.relap(lap_was, v); lap_was = v; RW.rebase() end
  end)
  params:add_option("rw_repeat", "skull repeat", RW.REPEATS, 2)
  params:set_action("rw_repeat", function() RW.rerepeat(); RW.rebase() end)
  params:add_number("rw_life", "skull life (crunches)", 1, 8, 4)
  params:add_option("rw_feed", "new skulls", { "you feed them", "imps toss them in" }, 2)   -- round 6 (SPIKE): imps by default
  params:add_control("rw_steer", "imp steering", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("rw_aggro", "aggression", controlspec.new(0, 1, "lin", 0.01, 0.3, ""), pct)
  params:add_control("rw_obst", "obstacles", controlspec.new(0, 1, "lin", 0.01, 0.4, ""), pct)
  params:add_control("rw_width", "stereo width", controlspec.new(0, 1, "lin", 0.01, 1, ""), pct)

  params:add_group("pdm_dungeon", "DUNGEON", 10)
  params:add_control("dg_speed", "imp speed", controlspec.new(0, 1, "lin", 0.01, 0.4, ""), pct)   -- % like the screen (SPIKE)
  params:add_control("dg_crowd", "creatures", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("dg_danger", "danger", controlspec.new(0, 1, "lin", 0.01, 0.4, ""), pct)
  params:add_control("dg_treasure", "treasure", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("dg_big", "big creatures", controlspec.new(0, 1, "lin", 0.01, 0.3, ""), pct)
  params:add_option("dg_size", "dungeon size", DG.SIZE_NAMES, 2)
  params:add_option("dg_respawn", "respawn", DG.RESPAWN, 1)    -- SPIKE: the last fire bowl he passed by default
  params:add_control("dg_fx", "effects", controlspec.new(0, 1, "lin", 0.01, 0.6, ""), pct)
  params:add_control("dg_width", "stereo width", controlspec.new(0, 1, "lin", 0.01, 1, ""), pct)
  params:add_trigger("dg_new", "build a new dungeon")
  params:set_action("dg_new", function() if scene == "dungeon" then DG.new_dungeon() end end)

  params:add_group("pdm_datapit", "DATA PIT", 7)
  params:add_option("dp_formula", "formula", DP.FORMULA_NAMES, 1)
  params:add_option("dp_div", "step", DP.DIVS, 5)
  params:add_control("dp_busy", "imp busyness", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)
  params:add_control("dp_fx", "effects", controlspec.new(0, 1, "lin", 0.01, 0.5, ""), pct)   -- (round 2)
  params:add_control("dp_width", "stereo width", controlspec.new(0, 1, "lin", 0.01, 1, ""), pct)
  params:add_trigger("dp_reboot", "reboot (t back to 0)")
  params:set_action("dp_reboot", function() if scene == "datapit" then DP.reboot() end end)
  params:add_trigger("dp_renum", "formula numbers back")
  params:set_action("dp_renum", function() if scene == "datapit" then DP.remove_one() end end)

  params:add_group("pdm_setup", "SETUP", 8)
  params:add_option("start_at", "start at", { "the map", "tower", "harp", "pachinko", "factory", "boneyard", "raceway",
    "dungeon", "data pit" }, 1)
  params:add_control("fade_time", "fade time", controlspec.new(0.1, 10, "lin", 0.1, 3, "s"))
  params:add_control("rumble", "underworld rumble", controlspec.new(0, 1, "lin", 0.01, 0.35, ""), pct)
  params:set_action("rumble", function(v) if scene == "map" then engine.rumble(v) end end)
  params:add_number("voices", "voices", 8, 48, 24)
  params:set_action("voices", function(v) engine.maxVoices(v) end)
  params:add_option("grid_orient", "grid", GRID_ORIENT, 1)
  params:add_option("arc_orient", "arc rotation", ARC_ORIENT, 1)
  params:add_option("arc_speed", "arc speed", ARC_SENS, 3)
  params:add_option("screen_wake", "screen sleep", SCREEN_WAKE, 1)
end

-- ---------- start ----------
local function begin()
  if params:get("start_at") == 2 then
    enter_tower()
  elseif params:get("start_at") == 3 then
    enter_harp()
  elseif params:get("start_at") == 4 then
    enter_pachinko()
  elseif params:get("start_at") == 5 then
    enter_factory()
  elseif params:get("start_at") == 6 then
    M.select(M.first_on(2)); M.s = M.PLACES[M.sel].s
    enter_boneyard()
  elseif params:get("start_at") == 7 then
    for i, pl in ipairs(M.PLACES) do if pl.scene == "raceway" then M.select(i) end end
    M.s = M.PLACES[M.sel].s
    enter_raceway()
  elseif params:get("start_at") == 8 then
    for i, pl in ipairs(M.PLACES) do if pl.scene == "dungeon" then M.select(i) end end
    M.s = M.PLACES[M.sel].s
    enter_dungeon()
  elseif params:get("start_at") == 9 then
    for i, pl in ipairs(M.PLACES) do if pl.scene == "datapit" then M.select(i) end end
    M.s = M.PLACES[M.sel].s
    enter_datapit()
  else
    scene = "map"
    engine.place(0, 0.05)
    engine.rumble(params:get("rumble"))
  end
end

local function draw_scene()
  if scene == "tower" then T.draw() elseif scene == "harp" then HP.draw()
  elseif scene == "pachinko" then PK.draw() elseif scene == "factory" then FA.draw()
  elseif scene == "boneyard" then BY.draw() elseif scene == "raceway" then RW.draw()
  elseif scene == "dungeon" then DG.draw() elseif scene == "datapit" then DP.draw() else M.draw() end
  FB.flush()
end

-- v0.1.5: norns' own system reverb off while we run (we have our own),
-- put back the way it was when the script is cleared
local sys_reverb = nil
local function system_reverb_off()
  if params.lookup["reverb"] then
    sys_reverb = params:get("reverb")
    if sys_reverb ~= 1 then params:set("reverb", 1) end
  end
end
local function system_reverb_restore()
  if sys_reverb and params.lookup["reverb"] then pcall(function() params:set("reverb", sys_reverb) end) end
end

function init()
  pcall(system_reverb_off)
  prev_osc = osc.event
  osc.event = function(path, args, from)
    if path == "/pdm/loaded" then
      S.loaded(args)
    elseif prev_osc then
      prev_osc(path, args, from)
    end
  end

  setup_params()
  params:bang()

  clock.run(step_loop)
  clock.run(belt_loop)
  clock.run(cannon_loop)
  clock.run(race_loop)
  clock.run(pit_loop)
  main_metro = metro.init(function()
    if not alive then return end
    -- v0.1.2: if the norns fell behind, ticks pile up and then arrive all at once.
    -- Skip any tick that comes much sooner than a frame after the last one,
    -- so a hiccup is just a hiccup instead of a rush of catch-up frames.
    local now = util.time()
    if now - last_tick < 0.5 / FPS then return end
    last_tick = now
    frame = frame + 1
    if scene == "tower" then T.tick(1 / FPS) elseif scene == "harp" then HP.tick(1 / FPS)
    elseif scene == "pachinko" then PK.tick(1 / FPS) elseif scene == "factory" then FA.tick(1 / FPS)
    elseif scene == "boneyard" then BY.tick(1 / FPS) elseif scene == "raceway" then RW.tick(1 / FPS)
    elseif scene == "dungeon" then DG.tick(1 / FPS) elseif scene == "datapit" then DP.tick(1 / FPS) else M.tick() end
    if pit_down and frame - pit_down >= PIT_HOLD then
      pit_down = nil
      if scene == "harp" then HP.feed()
      elseif scene == "pachinko" then PK.open_maw()
      else burn_pit() end
    end
    -- don't draw while the startup screen is up or the screen is asleep.
    -- v0.1.1: call the global redraw(), never draw_scene() directly: while the
    -- norns menu is open, norns swaps redraw() for its own, so the menu stays up.
    -- v2.0.1: norns' low-battery mode also swaps screen.update (to draw its LOW BATTERY box):
    -- that is not asleep, so keep drawing and the warning shows. Only the screensaver counts.
    local asleep = screen.update_default and screen.update ~= screen.update_default
      and screen.update ~= screen.update_low_battery
    if not SPL.active and not asleep then redraw() end
    if frame % 2 == 0 then
      grid_redraw()
      arc_redraw()
    end
    wake_t = wake_t + 1
    if wake_t >= 300 then
      wake_t = 0
      if params:get("screen_wake") == 2 then screen.ping() end
    end
  end, 1 / FPS)
  main_metro:start()

  scene = "map"
  if not SPL.start(function() begin() end) then begin() end
end

function redraw()
  if SPL.active then SPL.redraw() return end
  draw_scene()
end

function cleanup()
  -- v0.1.2: stop everything FIRST, then blank the grid and arc last,
  -- so no late tick can light them up again after we've cleared them
  alive = false
  if main_metro then main_metro:stop() end
  pcall(SPL.stop)
  if g then g.key = nil end
  if ar then ar.delta = nil end
  if g then g:all(0); g:refresh() end
  if ar then ar:all(0); ar:refresh() end
  osc.event = prev_osc
  system_reverb_restore()
end
