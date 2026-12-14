-- pandemoNOIZium :: frame buffer
-- everything is drawn upright, the way you see it on the turned norns:
-- 64 wide x 128 tall, levels 0-15. flush() turns it onto the norns'
-- own 128 x 64 screen (turned 90 deg clockwise: upright (x, y) = native (y, 63 - x)),
-- merging runs of pixels into rects, one fill per brightness level.

local FB = {}
local W, H = 64, 128
FB.W, FB.H = W, H

local buf = {}
for i = 1, W * H do buf[i] = 0 end

local floor = math.floor

function FB.clear()
  for i = 1, W * H do buf[i] = 0 end
end

function FB.px(x, y, v)
  x, y = floor(x), floor(y)
  if x >= 0 and x < W and y >= 0 and y < H then
    v = floor(v)   -- whole levels 0-15 only (the screen string needs bytes)
    if v > 15 then v = 15 elseif v < 0 then v = 0 end
    buf[y * W + x + 1] = v
  end
end

function FB.get(x, y)
  x, y = floor(x), floor(y)
  if x >= 0 and x < W and y >= 0 and y < H then return buf[y * W + x + 1] end
  return 0
end

-- brighten only (keeps darker pixels from wiping brighter ones)
function FB.max(x, y, v)
  x, y = floor(x), floor(y)
  if x >= 0 and x < W and y >= 0 and y < H then
    local i = y * W + x + 1
    v = floor(v)
    if v > 15 then v = 15 end
    if buf[i] < v then buf[i] = v end
  end
end

function FB.hline(x0, x1, y, v) for x = x0, x1 do FB.px(x, y, v) end end
function FB.vline(x, y0, y1, v) for y = y0, y1 do FB.px(x, y, v) end end

function FB.rect(x0, y0, x1, y1, v)
  for y = y0, y1 do for x = x0, x1 do FB.px(x, y, v) end end
end

function FB.line(x0, y0, x1, y1, v)
  x0, y0, x1, y1 = floor(x0), floor(y0), floor(x1), floor(y1)
  local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
  local sx = x0 < x1 and 1 or -1
  local sy = y0 < y1 and 1 or -1
  local err = dx + dy
  while true do
    FB.px(x0, y0, v)
    if x0 == x1 and y0 == y1 then break end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x0 = x0 + sx end
    if e2 <= dx then err = err + dx; y0 = y0 + sy end
  end
end

-- sprites: rows of hex digits ('.' = see-through), compiled once
function FB.sprite(rows)
  local sp = { w = 0, h = #rows, pts = {} }
  for j, r in ipairs(rows) do
    sp.w = math.max(sp.w, #r)
    for i = 1, #r do
      local c = r:sub(i, i)
      if c ~= "." then
        sp.pts[#sp.pts + 1] = { i - 1, j - 1, tonumber(c, 16) }
      end
    end
  end
  return sp
end

-- draw a sprite. flip = mirror left/right. lv: nil, a number (all pixels
-- that level), or a function(level, dx, dy) -> level or nil (skip)
function FB.draw(sp, x, y, flip, lv)
  x, y = floor(x), floor(y)
  local t = type(lv)
  for _, p in ipairs(sp.pts) do
    local dx = flip and (sp.w - 1 - p[1]) or p[1]
    local v = p[3]
    if t == "number" then v = lv
    elseif t == "function" then v = lv(v, p[1], p[2]) end
    if v then FB.px(x + dx, y + p[2], v) end
  end
end

-- a 1 px black ring around a sprite, so it reads over busy things
function FB.outline(sp, x, y, flip)
  x, y = floor(x), floor(y)
  for _, p in ipairs(sp.pts) do
    local dx = flip and (sp.w - 1 - p[1]) or p[1]
    FB.px(x + dx - 1, y + p[2], 0); FB.px(x + dx + 1, y + p[2], 0)
    FB.px(x + dx, y + p[2] - 1, 0); FB.px(x + dx, y + p[2] + 1, 0)
  end
end

-- 3 x 5 font
local F = {
  A = "010101111101101", B = "110101110101110", C = "011100100100011", D = "110101101101110",
  E = "111100110100111", F = "111100110100100", G = "011100101101011", H = "101101111101101",
  I = "111010010010111", J = "001001001101010", K = "101101110101101", L = "100100100100111",
  M = "101111111101101", N = "110101101101101", O = "010101101101010", P = "110101110100100",
  Q = "010101101110011", R = "110101110101101", S = "011100010001110", T = "111010010010010",
  U = "101101101101111", V = "101101101101010", W = "101101111111101", X = "101101010101101",
  Y = "101101010010010", Z = "111001010100111",
  ["0"] = "111101101101111", ["1"] = "010110010010111", ["2"] = "110001010100111",
  ["3"] = "110001010001110", ["4"] = "101101111001001", ["5"] = "111100110001110",
  ["6"] = "011100111101111", ["7"] = "111001010010010", ["8"] = "111101111101111",
  ["9"] = "111101111001110", [" "] = "000000000000000", [":"] = "000010000010000",
  ["-"] = "000000111000000", ["."] = "000000000000010", ["/"] = "001001010100100",
  ["%"] = "101001010100101", ["?"] = "110001010000010", ["!"] = "010010010000010",
  [">"] = "100010001010100", ["<"] = "001010100010001", ["+"] = "000010111010000",
  ["#"] = "101111101111101", ["*"] = "000101010101000", ["="] = "000111000111000",
  -- v1.4 (DATA PIT formulas)
  ["("] = "001010010010001", [")"] = "100010010010100", ["|"] = "010010010010010",
  ["&"] = "010101010101011", ["^"] = "010101000000000",
}
for k, g in pairs(F) do
  local t = {}
  for i = 1, 15 do t[i] = g:sub(i, i) == "1" end
  F[k] = t
end

function FB.text(s, x, y, v)
  s = string.upper(s)
  for n = 1, #s do
    local g = F[s:sub(n, n)] or F[" "]
    for j = 0, 4 do
      for i = 0, 2 do
        if g[j * 3 + i + 1] then FB.px(x + i, y + j, v) end
      end
    end
    x = x + 4
  end
end

function FB.text_w(s) return #s * 4 - 1 end

function FB.text_c(s, cx, y, v) FB.text(s, cx - floor(FB.text_w(s) / 2), y, v) end

-- keep / restore a whole picture (static backgrounds)
function FB.save()
  local t = {}
  table.move(buf, 1, W * H, 1, t)
  return t
end

function FB.load(t) table.move(t, 1, W * H, 1, buf) end

-- v1.1 (BONEYARD quake): move the picture by dx, dy, rows from `top` down only (the HUD stays put).
-- what's uncovered goes black.
local tmp = {}
function FB.shift(dx, dy, top)
  if dx == 0 and dy == 0 then return end
  top = top or 0
  table.move(buf, 1, W * H, 1, tmp)
  for y = top, H - 1 do
    local sy = y - dy
    for x = 0, W - 1 do
      local sx = x - dx
      local v = 0
      if sx >= 0 and sx < W and sy >= top and sy < H then v = tmp[sy * W + sx + 1] end
      buf[y * W + x + 1] = v
    end
  end
end

-- turn it onto the norns screen.
-- v0.1.2: one screen.poke() a frame (the whole 128 x 64 picture as one string,
-- one byte per pixel, 0-15) instead of up to ~2000 screen.rect() calls. The rects
-- were too much for the norns: frames piled up, animation froze, controls lagged,
-- then everything came through at once.
local MAP = {}   -- native pixel (row by row, 128 x 64) -> upright buffer index
for ny = 0, 63 do
  for nx = 0, 127 do MAP[ny * 128 + nx + 1] = nx * W + (63 - ny) + 1 end
end
local out, rows = {}, {}
local char, unpack, concat = string.char, table.unpack, table.concat

local function flush_poke()
  for i = 1, 8192 do out[i] = buf[MAP[i]] end
  for r = 0, 63 do
    local a = r * 128
    rows[r + 1] = char(unpack(out, a + 1, a + 128))
  end
  screen.poke(0, 0, 128, 64, concat(rows))
  screen.update()
end

-- the old way, only for a norns too old to have screen.poke
local runs = {}
for l = 1, 15 do runs[l] = {} end
local function flush_rects()
  local n = {}
  for l = 1, 15 do n[l] = 0 end
  -- native row ny = upright column x = 63 - ny; native x = upright y
  for x = 0, W - 1 do
    local ny = 63 - x
    local y = 0
    while y < H do
      local v = buf[y * W + x + 1]
      if v > 0 then
        local y0 = y
        y = y + 1
        while y < H and buf[y * W + x + 1] == v do y = y + 1 end
        local r = runs[v]
        local k = n[v]
        r[k + 1], r[k + 2], r[k + 3] = y0, ny, y - y0
        n[v] = k + 3
      else
        y = y + 1
      end
    end
  end
  screen.clear()
  screen.aa(0)
  for l = 1, 15 do
    local k = n[l]
    if k > 0 then
      local r = runs[l]
      screen.level(l)
      for i = 1, k, 3 do screen.rect(r[i], r[i + 1], r[i + 2], 1) end
      screen.fill()
    end
  end
  screen.update()
end

function FB.flush()
  if screen.poke then flush_poke() else flush_rects() end
end

-- for testing off the norns: the raw buffer
FB._buf = buf

return FB
