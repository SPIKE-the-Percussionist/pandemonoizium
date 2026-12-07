-- hell tower :: startup screen (norns turned 90 deg clockwise, screen in portrait)
-- the NoiZ Temple logo, then it derezzes (TRON style) from the creature's eyes outward:
-- each piece flashes, breaks into a falling shard and fades, leaving the tower behind.
-- temple.png is stored in the norns' own 128x64 layout, already turned, so it shows upright
-- on the turned norns. Upright (x, y) on the turned screen = native (y, 63 - x).
-- So 'down' as you look at it is native +x, and 'right' is native -y.

local S = { active = false }

local FPS = 20
local SHOW = 2.0 * FPS      -- frames the logo stays up
local BW, BH = 4, 4         -- piece size (32 x 16 pieces)
local COLS, ROWS = 32, 16
local FALL = 6              -- frames a shard falls / fades

-- average brightness of each 4x4 piece of the turned logo (native rows, hex 0-f)
local BLOCKS = "000000000000000000000000210000000144444444444444100006502507500004ffffffffffffff400004570404600004ffffffffffffff400005029666600004ffffffffffffff400002301305500004fffffffffecb5c400002366407860004959aba63100004400000131202400004fc41200000000140000007810630000496300000000000300000050507600004fb930019752103400000059206700004fffdb829fffd5d400123000004200004fffffffeffffff40037866c206800004ffffffffffffff400353092040000004ffffffffffffff40464382006460000144444444444444100438866542300000000000000000000001210001300000"

local png, m, frame, derez_at, done_cb
local pieces = {}

local function lvl(i) return tonumber(BLOCKS:sub(i, i), 16) or 0 end

local function setup()
  pieces = {}
  local ex, ey = 27 / BW, 33 / BH -- between the eyes (native)
  for r = 0, ROWS - 1 do
    for c = 0, COLS - 1 do
      local i = r * COLS + c + 1
      local d = math.sqrt(((c + 0.5 - ex) * 1.6) ^ 2 + (r + 0.5 - ey) ^ 2) -- stretch along the tall side
      pieces[i] = {
        x = c * BW, y = r * BH, l = lvl(i),
        t = math.floor(d * 0.55 + math.random() * 4), -- when it goes
        dx = (math.random() - 0.5) * 1.5,
      }
    end
  end
end

local function draw()
  screen.clear()
  if png then screen.display_png(png, 0, 0) end
  if derez_at then
    local k = frame - derez_at
    -- first two frames: a scanline glitch
    if k < 2 then
      screen.level(0)
      for _ = 1, 6 do screen.rect(math.random(0, 127), 0, 1, 64); screen.fill() end -- across the upright screen
    end
    -- gone pieces: black, merged into runs along each row, one fill for all of them
    screen.level(0)
    for r = 0, ROWS - 1 do
      local run
      for c = 0, COLS do
        local p = c < COLS and pieces[r * COLS + c + 1]
        local gone = p and k > p.t
        if gone and not run then run = c
        elseif not gone and run then
          screen.rect(run * BW, r * BH, (c - run) * BW, BH); run = nil
        end
      end
    end
    screen.fill()
    -- flashing pieces and falling shards (only where there was something to see),
    -- grouped by brightness so each level is one fill
    local busy, by = false, {}
    for _, p in ipairs(pieces) do
      local a = k - p.t
      if a <= FALL then busy = true end
      if p.l >= 2 and a >= 0 and a <= FALL then
        local l, x, y, w
        if a == 0 then
          l, x, y, w = 15, p.x, p.y, BW
        else
          l = math.max(1, math.floor(p.l * (1 - a / FALL) + 0.5))
          x, y, w = math.floor(p.x + 1 + a * a * 0.6), math.floor(p.y + 1 - p.dx * a), 2 -- falls down the upright screen
        end
        by[l] = by[l] or {}
        local t = by[l]; t[#t + 1] = x; t[#t + 1] = y; t[#t + 1] = w
      end
    end
    for l = 1, 15 do
      local t = by[l]
      if t then
        screen.level(l)
        for i = 1, #t, 3 do screen.rect(t[i], t[i + 1], t[i + 2], t[i + 2]) end
        screen.fill()
      end
    end
    if not busy then S.finish() return end
  end
  screen.update()
end

-- start the splash; on_done runs when it has gone. false = no logo file, skipped.
function S.start(on_done)
  local path = norns.state.path .. "lib/temple.png"
  if not util.file_exists(path) then return false end
  png, done_cb, frame, derez_at = path, on_done, 0, nil
  setup()
  -- v1.0.1: no free metro (another script left the norns short): skip the splash
  m = metro.init()
  if not m then return false end
  S.active = true
  m.time = 1 / FPS
  m.event = function()
    frame = frame + 1
    if not derez_at and frame >= SHOW then derez_at = frame end
    if S.active then draw() end
  end
  m:start()
  draw()
  -- v1.0.1: watchdog on the clock (not a metro). If the splash hasn't gone
  -- after 6 s, something stalled it: end it, so the script never hangs here.
  clock.run(function()
    clock.sleep(6)
    if S.active then S.finish() end
  end)
  return true
end

-- a key / encoder / grid press: derez now
function S.skip()
  if S.active and not derez_at then derez_at = frame end
end

-- norns calls redraw() after the menu: put the splash back up
function S.redraw() if S.active then draw() end end

function S.finish()
  if not S.active then return end
  S.active = false
  if m then m:stop(); metro.free(m.id); m = nil end
  if done_cb then done_cb() end
end

-- the script is cleared: stop without calling back
function S.stop()
  S.active = false
  if m then m:stop(); metro.free(m.id); m = nil end
end

return S
