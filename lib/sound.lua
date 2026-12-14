-- pandemoNOIZium :: the sample, its 16 bites, and how a skull sounds

local S = {}
S.N = 16
S.dur = 0          -- length of the sample (s)
S.peaks = {}       -- 64-point picture of the whole sample (0-1)
S.onsets = {}      -- where the hits are (s)
S.slices = {}      -- slices[i] = { start = s, len = s }
S.heights = {}     -- 0-1 per bite, for the bite strip and the grid
S.ready = false
S.loading = false
S.load_id = 0
S.kit = true       -- true = the built-in hell kit is loaded

local function p(id) return params:get(id) end

-- cut the sample (or the chosen part of it) into 16 bites
function S.build()
  local d = S.dur
  if d <= 0 then return end
  local a = util.clamp(p("smp_start"), 0, 1) * d
  local b = util.clamp(p("smp_end"), 0, 1) * d
  if b < a + 0.05 then b = math.min(d, a + 0.05) end
  local mode = p("slicing")
  local maxb = p("bite_max") / 1000
  local starts, ends = {}, {}

  if mode == 2 then -- hits
    local hits = {}
    for _, t in ipairs(S.onsets) do
      if t >= a and t < b then hits[#hits + 1] = t end
    end
    if #hits >= 2 then
      if #hits > S.N then -- more than 16 hits: spread the picks across them
        for k = 1, S.N do
          local i = math.floor(1 + (k - 1) * (#hits - 1) / (S.N - 1) + 0.5)
          starts[k] = hits[i]
          ends[k] = hits[i + 1] or b
        end
      else -- fewer: go round them again
        for k = 1, S.N do
          local i = (k - 1) % #hits + 1
          starts[k] = hits[i]
          ends[k] = hits[i + 1] or b
        end
      end
    else
      mode = 1 -- no hits found: equal slices
    end
  end
  if mode == 1 then
    for k = 1, S.N do
      starts[k] = a + (b - a) * (k - 1) / S.N
      ends[k] = a + (b - a) * k / S.N
    end
  elseif mode == 3 then -- fixed length, wrapping round the region
    local L = p("bite_fixed") / 1000
    local span = math.max(b - a, 0.02)
    for k = 1, S.N do
      starts[k] = a + ((k - 1) * L) % span
      ends[k] = starts[k] + L
    end
  end

  for k = 1, S.N do
    local len = util.clamp(ends[k] - starts[k], 0.02, maxb)
    len = math.min(len, d - starts[k])
    S.slices[k] = { start = starts[k], len = math.max(len, 0.01) }
    -- loudest point of the bite, from the overview
    local h = 0
    if #S.peaks > 0 then
      local i0 = math.floor(starts[k] / d * 64) + 1
      local i1 = math.floor((starts[k] + len) / d * 64) + 1
      for i = util.clamp(i0, 1, 64), util.clamp(i1, 1, 64) do h = math.max(h, S.peaks[i] or 0) end
    end
    S.heights[k] = h
  end
  -- normalise the strip so the loudest bite fills it
  local top = 0
  for k = 1, S.N do top = math.max(top, S.heights[k]) end
  if top > 0 then for k = 1, S.N do S.heights[k] = S.heights[k] / top end end
  S.ready = true
end

-- /pdm/loaded: duration, 64 peaks, onset count, onsets...
function S.loaded(args)
  S.dur = tonumber(args[1]) or 0
  for i = 1, 64 do S.peaks[i] = tonumber(args[i + 1]) or 0 end
  local n = tonumber(args[66]) or 0
  S.onsets = {}
  for i = 1, n do S.onsets[i] = tonumber(args[66 + i]) end
  S.loading = false
  S.build()
end

-- load a file, or the hell kit when there's no file
function S.load(path)
  S.load_id = S.load_id + 1
  local id = S.load_id
  S.loading = true
  S.ready = false
  if path and path ~= "" and path:sub(-1) ~= "/" and util.file_exists(path) then
    S.kit = false
    engine.loadSample(path)
  else
    S.kit = true
    engine.genKit()
  end
  -- fallback: no word from the engine (osc blocked?): ask its length, slice equally
  clock.run(function()
    clock.sleep(12)
    if S.loading and S.load_id == id then
      local pl
      pl = poll.set("dur", function(v)
        if S.loading and S.load_id == id and v > 0 then
          S.dur, S.peaks, S.onsets = v, {}, {}
          S.loading = false
          S.build()
        end
        if pl then pl:stop() end
      end)
      if pl then pl:update() end
    end
  end)
end

-- play bite i. o: semi, semi_end, glide, dur, rev, chop, pan, amp, bits
function S.bite(i, o)
  local sl = S.slices[i]
  if not (S.ready and sl) then return end
  o = o or {}
  local semi = o.semi or 0
  local rate = 2 ^ (semi / 12)
  local len = sl.len / (2 ^ (o.chop or 0))
  local d = math.min(o.dur or len, len / rate)
  d = math.max(d, 0.01)
  local r0 = rate
  local r1 = 2 ^ ((o.semi_end or semi) / 12)
  local start = sl.start
  if o.rev then
    start = sl.start + math.min(len, d * rate)
    r0, r1 = -r0, -r1
  end
  engine.bite(start, d, r0, r1, o.glide or 0.01, util.clamp(o.pan or 0, -1, 1),
    (o.amp or 1) * p("bite_level"), o.bits or 16)
end

-- v1.4 DATA PIT: a bite from ANYWHERE in the sample. pos 0-1 = how far through the chosen part of it
-- (PARAMS sample start / end), dur in s. o: semi, semi_end, glide, rev, pan, amp, bits
function S.at(pos, dur, o)
  if not (S.ready and S.dur > 0) then return end
  o = o or {}
  local a = util.clamp(p("smp_start"), 0, 1) * S.dur
  local b = util.clamp(p("smp_end"), 0, 1) * S.dur
  if b < a + 0.05 then b = math.min(S.dur, a + 0.05) end
  local start = a + (b - a) * util.clamp(pos, 0, 1)
  local semi = o.semi or 0
  local rate = 2 ^ (semi / 12)
  local d = math.max(0.01, math.min(dur, (S.dur - start) / rate))
  local r0, r1 = rate, 2 ^ ((o.semi_end or semi) / 12)
  if o.rev then
    start = math.min(S.dur, start + d * rate)
    r0, r1 = -r0, -r1
  end
  if o.echo then                                -- through the echo synth: o.delay s apart, fading by o.fb
    engine.echo(start, d, r0, util.clamp(o.pan or 0, -1, 1), (o.amp or 1) * p("bite_level"), o.bits or 16,
      util.clamp(o.tone or 0, -1, 1), util.clamp(o.delay or 0.375, 0.02, 1.9), util.clamp(o.fb or 0.5, 0, 0.92))
    return
  end
  engine.bite(start, d, r0, r1, o.glide or 0.01, util.clamp(o.pan or 0, -1, 1),
    (o.amp or 1) * p("bite_level"), o.bits or 16)
end

-- v1.4 DATA PIT: a filter sweep over the whole place (down to lo Hz and back up, over dur s)
function S.sweep(dur, lo)
  engine.sweep(math.max(0.05, dur), util.clamp(lo or 400, 60, 18000))
end

-- a bite with retriggers (stutter): n extra hits inside the same time
function S.stutter(i, o, n)
  if not n or n <= 0 then S.bite(i, o) return end
  local sl = S.slices[i]
  if not sl then return end
  local total = math.min(o.dur or sl.len, sl.len)
  local seg = math.max(total / (n + 1), 0.02)
  clock.run(function()
    for k = 0, n do
      local oo = {}
      for kk, vv in pairs(o) do oo[kk] = vv end
      oo.dur = seg
      oo.amp = (o.amp or 1) * (1 - k * 0.12)
      S.bite(i, oo)
      clock.sleep(seg)
    end
  end)
end

-- a tiny tick from the start of the bite (bounces)
function S.click(i, amp, pan)
  local lv = p("click_level")
  if lv <= 0 then return end
  S.bite(i, { dur = 0.012, amp = amp * lv / math.max(p("bite_level"), 0.01), pan = pan })
end

-- HELL HARP: a skull plucks a string. o: semi (pitch of the bite, from the
-- string's note), freq (the string), blend, ring, dur, pan, amp
function S.string(i, o)
  local sl = S.slices[i]
  if not (S.ready and sl) then return end
  local rate = 2 ^ ((o.semi or 0) / 12)
  local d = util.clamp(o.dur or sl.len, 0.02, sl.len / rate)
  engine.string(sl.start, d, rate, o.freq or 220, util.clamp(o.blend or 0.5, 0, 1), o.ring or 2,
    util.clamp(o.pan or 0, -1, 1), (o.amp or 1) * p("bite_level"))
end

-- HELL PACHINKO: a bite that loops, holds, then fades away (the maw chewing,
-- a skull sinking into the lava). o: semi, rev, bits, pan, amp, hold (s), fade (s),
-- sink (1 = it goes dark and muffled as it fades, like going under),
-- chew (0-1: the maw grinding it: lower, crushed, distorted, chopped by the jaws)
function S.loop(i, o)
  local sl = S.slices[i]
  if not (S.ready and sl) then return end
  o = o or {}
  local rate = 2 ^ ((o.semi or 0) / 12)
  local len = util.clamp(sl.len / rate, 0.03, 0.6)
  if o.rev then rate = -rate end
  engine.loop(sl.start, len, rate, o.hold or 0, math.max(0.05, o.fade or 1), util.clamp(o.pan or 0, -1, 1),
    (o.amp or 1) * p("bite_level"), o.bits or 16, o.sink or 0, o.chew or 0)
end

-- BONEYARD: the graveyard quake. everything in the place repeats its last len seconds
-- (0 = stop). each call grabs a fresh slice. (v1.1 engine: needs SYSTEM > RESTART once)
function S.quake(len)
  engine.stutter(math.max(0, len or 0))
end

-- a skull burning in the pit
function S.burn(i, sk, time, pan)
  local sl = S.slices[i]
  if not (S.ready and sl) then return end
  local rate = 2 ^ ((sk.semi or 0) / 12)
  local len = util.clamp(sl.len / (2 ^ (sk.chop or 0)) / rate, 0.03, 0.6)
  engine.burn(sl.start, len, rate, time, util.clamp(pan, -1, 1), p("burn_level"))
end

-- ---------- FACTORY ----------
-- a skull's bite with its factory changes. o: semi, chop, bits, tone (-1 tar ... +1 scrubbed),
-- pan, amp, dur
local function fac_args(i, o)
  local sl = S.slices[i]
  if not (S.ready and sl) then return nil end
  local rate = 2 ^ ((o.semi or 0) / 12)
  local len = sl.len / (2 ^ (o.chop or 0))
  local d = math.max(0.01, math.min(o.dur or len, len / rate))
  return sl.start, d, rate, len
end

local function fac_one(i, o)
  local st, d, rate = fac_args(i, o)
  if not st then return d end
  engine.fac(st, d, rate, util.clamp(o.pan or 0, -1, 1), (o.amp or 1) * p("bite_level"), o.bits or 16,
    util.clamp(o.tone or 0, -1, 1), util.clamp(o.rasp or 0, 0, 1))
  return d
end

-- o.splinter = extra retriggers (v0.4.5: sawn skulls break into pieces), o.rasp = saw buzz
function S.fac(i, o)
  o = o or {}
  local n = o.splinter or 0
  if n <= 0 then fac_one(i, o) return end
  local st, d = fac_args(i, o)
  if not st then return end
  local seg = math.max(d / (n + 1), 0.02)
  clock.run(function()
    for k = 0, n do
      local oo = {}
      for kk, vv in pairs(o) do oo[kk] = vv end
      oo.dur = seg
      oo.amp = (o.amp or 1) * (1 - k * 0.15)
      fac_one(i, oo)
      clock.sleep(seg)
    end
  end)
end

-- the echo creature: the bite, then echoes every `delay` s, fading by `fb`
function S.echo(i, o)
  local st, d, rate = fac_args(i, o)
  if not st then return end
  engine.echo(st, d, rate, util.clamp(o.pan or 0, -1, 1), (o.amp or 1) * p("bite_level"), o.bits or 16,
    util.clamp(o.tone or 0, -1, 1), util.clamp(o.delay or 0.375, 0.02, 1.9), util.clamp(o.fb or 0.5, 0, 0.92))
end

-- the furnace belly: the bite loops for `time` s while it burns up, distortion `drive`
function S.furnace(i, o)
  local st, _, rate, len = fac_args(i, o)
  if not st then return end
  engine.furnace(st, util.clamp(len / rate, 0.03, 0.4), rate, o.time or 1.2, util.clamp(o.pan or 0, -1, 1),
    (o.amp or 1) * p("bite_level"), util.clamp(o.drive or 0.7, 0, 1))
end

-- the grinder: a granular smear of the bite for `time` s
function S.grind(i, o)
  local st, _, rate, len = fac_args(i, o)
  if not st then return end
  engine.grind(st, math.max(0.02, len), rate, o.time or 1.5, util.clamp(o.pan or 0, -1, 1),
    (o.amp or 1) * p("bite_level"), util.clamp(o.smear or 0.6, 0, 1))
end

return S
