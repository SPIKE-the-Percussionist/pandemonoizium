-- pandemoNOIZium :: the world map
-- a descent through the underworld. your imp walks the dotted path between
-- places. every place sits under 8-bit clouds; the clouds part
-- while the imp stands there and roll back in when he leaves (v0.4.6).
-- K3 (or the grid) goes in.
-- v1.1: two areas, one screen each. Area 1 = the caves (TOWER, HARP, PACHINKO, FACTORY);
-- below its fog bank lies area 2, THE DEAD LANDS (BONEYARD first). The path runs on from
-- the FACTORY down into the fog and comes up out of the fog at the top of the Dead Lands;
-- the map shows whichever area the imp is in.

local FB = include("lib/fb")   -- only to build sprites; the shared one comes from M.init()
local ART = include("lib/art")

local M = {}

function M.init(fb)
  FB = fb
end

-- the path, top to bottom (feet positions, and which area: 1 = the caves, 2 = the Dead Lands)
local PATH = {
  -- v0.4.6: bends round the right of PACHINKO (moved left and down), FACTORY lower
  { 26, 41, 1 }, { 32, 41, 1 }, { 42, 40, 1 }, { 46, 48, 1 }, { 40, 54, 1 }, { 33, 56, 1 }, { 26, 61, 1 }, { 24, 71, 1 },
  { 22, 83, 1 }, { 28, 90, 1 }, { 37, 93, 1 }, { 44, 98, 1 }, { 40, 104, 1 }, { 32, 108, 1 },
  -- v1.1: on down into the fog bank... and up out of the fog in the Dead Lands
  { 31, 116, 1 }, { 31, 14, 2 }, { 27, 21, 2 }, { 30, 28, 2 }, { 28, 38, 2 }, { 24, 46, 2 },
  -- v1.2: on to the RACEWAY
  { 30, 52, 2 }, { 40, 57, 2 }, { 44, 64, 2 },
  -- v1.3: past place 3 (still to come, under its cloud) and on down to the DUNGEON (place 4, the last)
  { 38, 72, 2 }, { 28, 78, 2 }, { 22, 84, 2 }, { 28, 92, 2 }, { 38, 96, 2 }, { 42, 101, 2 },
}
-- the rest of the Dead Lands path (v1.3: none, the DUNGEON is the end. SPIKE: 4 places in the Dead Lands)
local PATH2_ON = {}
local SOON = {}                -- (v1.4: place 3, the DATA PIT, is open now)
local CROSS = 6       -- how far the jump from one area to the other counts, walking

-- places: which path point the imp stands on, where the clouds sit, open or not
M.PLACES = {
  -- v0.4.6 (SPIKE): the tower gets clouds too (box = its selection brackets)
  { name = "TOWER", stop = 1, open = true, scene = "tower", icon = "tower", cloud = { 15, 24 }, cloud2 = { 13, 35 },
    box = { 4, 15, 24, 40 }, gc = { 1, 3 }, gr = { 3, 5 } },
  { name = "HARP", stop = 4, open = true, scene = "harp", icon = "harp", cloud = { 49, 44 }, gc = { 6, 7 }, gr = { 5, 6 } },
  { name = "PACHINKO", stop = 9, open = true, scene = "pachinko", icon = "pachinko", cloud = { 11, 76 },
    iat = { 7, 68 }, gc = { 1, 3 }, gr = { 9, 11 } },
  { name = "FACTORY", stop = 12, open = true, scene = "factory", icon = "factory", cloud = { 47, 96 },
    gc = { 6, 7 }, gr = { 11, 13 } },
  -- v1.1: THE DEAD LANDS
  { name = "BONEYARD", stop = 20, open = true, scene = "boneyard", icon = "boneyard", cloud = { 12, 39 },
    iat = { 4, 32 }, box = { 2, 30, 20, 48 }, gc = { 1, 3 }, gr = { 4, 6 } },
  -- v1.2
  { name = "RACEWAY", stop = 23, open = true, scene = "raceway", icon = "raceway", cloud = { 52, 62 },
    iat = { 50, 50 }, box = { 47, 47, 62, 66 }, gc = { 7, 8 }, gr = { 7, 8 } },
  -- v1.4: place 3, between RACEWAY and DUNGEON (icon: a light panel on a lava pit, SPIKE option E)
  { name = "DATA PIT", stop = 26, open = true, scene = "datapit", icon = "datapit", cloud = { 12, 84 },
    iat = { 4, 76 }, box = { 2, 74, 24, 92 }, gc = { 1, 3 }, gr = { 10, 12 } },
  -- v1.3
  { name = "DUNGEON", stop = 29, open = true, scene = "dungeon", icon = "dungeon", cloud = { 52, 98 },
    iat = { 44, 86 }, box = { 43, 82, 63, 100 }, gc = { 6, 8 }, gr = { 11, 13 } },
}
for _, pl in ipairs(M.PLACES) do pl.page = PATH[pl.stop][3] end

-- distance along the path to each point
local dist = { 0 }
for i = 2, #PATH do
  local a, b = PATH[i - 1], PATH[i]
  if a[3] ~= b[3] then dist[i] = dist[i - 1] + CROSS
  else dist[i] = dist[i - 1] + math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) end
end
-- places under clouds start hidden; the clouds part while the imp is there
for _, pl in ipairs(M.PLACES) do pl.s = dist[pl.stop]; pl.reveal = pl.cloud and 0 or 1 end

M.sel = 1          -- the place we're going to / standing at
M.s = 0            -- where the imp is along the path
M.frame = 0
M.msg, M.msg_t = nil, 0

-- where the imp is: x, y, and the area he's in
local function point_at(s)
  for i = 2, #PATH do
    if s <= dist[i] or i == #PATH then
      local a, b = PATH[i - 1], PATH[i]
      local seg = dist[i] - dist[i - 1]
      local t = seg > 0 and util.clamp((s - dist[i - 1]) / seg, 0, 1) or 0
      if a[3] ~= b[3] then                    -- through the fog: gone from one area, out in the other
        if t < 0.5 then return a[1], a[2], a[3] end
        return b[1], b[2], b[3]
      end
      return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3]
    end
  end
  return PATH[1][1], PATH[1][2], PATH[1][3]
end

-- the area on screen: wherever the imp is
function M.page()
  local _, _, pg = point_at(M.s)
  return pg
end

function M.say(s, frames) M.msg, M.msg_t = s, frames or 36 end

function M.arrived() return math.abs(M.s - M.PLACES[M.sel].s) < 0.5 end

function M.select(n)
  M.sel = util.clamp(n, 1, #M.PLACES)
end

-- v1.2 (SPIKE): the grid's page keys: straight there, no walk. the imp is just standing at the place
function M.jump(n)
  M.select(n)
  M.s = M.PLACES[M.sel].s
end

-- v0.2.3: one place per turn. While the imp is still walking, further turns
-- are ignored, so he stops at every place on the way instead of sailing past.
function M.delta(d)
  if d == 0 or M.walking() then return end
  M.select(M.sel + (d > 0 and 1 or -1))
end

-- ---------- sprites ----------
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
local CLOUD = FB.sprite({
  "......5555..........",
  "....55aaaa55..555...",
  "...5aaaccaaaa5aaa5..",
  ".555accccccaaaacaa5.",
  "5aaaacccccccccaccca5",
  "5aaccccccccccccccaa5",
  "5aaaaaaaaaaaaaaaaa5.",
  ".57777777777777775..",
  "..555555555555555...",
})

-- v0.4.6 (SPIKE: option E5): a giant spine lying across the lava from bank to bank,
-- at the stepping-stone angle, spikes along the top. Drawn each frame over the lava.
local SPINE = FB.sprite({ ".................", ".................", ".............faf.", ".............e9e9",
  ".........fafae9e9", ".......fae9e9..8.", ".......e9e9e9..8.", ".....fae9........", ".....e9..........",
  "...fae9..........", "...e9............", ".f.e9............", ".e9..............", ".e9..............",
  ".8...............", ".8..............." })

-- ---------- background (drawn once) ----------
local bg = nil
local function draw_bg()
  FB.clear()
  local px = FB.px
  -- jagged cave walls
  for y = 7, 117 do
    local wl = 2 + math.floor(2 * math.abs(((y * 0.13) % 2) - 1)) + ((y % 11 == 3) and 1 or 0)
    local wr = 2 + math.floor(2 * math.abs(((y * 0.11 + 0.5) % 2) - 1)) + ((y % 9 == 5) and 1 or 0)
    for x = 0, wl - 1 do px(x, y, (x == wl - 1) and 3 or 2) end
    for x = 64 - wr, 63 do px(x, y, (x == 64 - wr) and 3 or 2) end
  end
  -- rubble
  local seed = 7
  local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n end
  for _ = 1, 40 do
    local x, y = 6 + rnd(52), 9 + rnd(107)
    if FB.get(x, y) == 0 then px(x, y, (rnd(3) == 0) and 2 or 1) end
  end
  -- dotted path (this area's part of it)
  for i = 2, #PATH do
    local a, b = PATH[i - 1], PATH[i]
    if a[3] == 1 and b[3] == 1 then
      local n = math.max(math.abs(b[1] - a[1]), math.abs(b[2] - a[2]))
      for k = 0, n, 2 do
        px(math.floor(a[1] + (b[1] - a[1]) * k / math.max(n, 1) + 0.5),
           math.floor(a[2] + (b[2] - a[2]) * k / math.max(n, 1) + 0.5), 7)
      end
    end
  end
  -- HELL TOWER: a chess rook
  local ROOK = {
    { 19, 7 }, { 20, 7 }, { 21, 7 }, { 22, 7 }, { 23, 7 }, { 24, 6 },
    { 25, 5 }, { 26, 5 }, { 27, 5 }, { 28, 5 }, { 29, 5 }, { 30, 5 }, { 31, 5 }, { 32, 5 }, { 33, 5 },
    { 34, 6 }, { 35, 6 }, { 36, 7 }, { 37, 7 }, { 38, 7 },
  }
  local cx = 14
  for _, r in ipairs(ROOK) do
    local y, h = r[1], r[2]
    for x = cx - h, cx + h do
      local gap = y <= 21 and (x == cx - 4 or x == cx - 3 or x == cx + 3 or x == cx + 4)
      if not gap then
        local v
        if y == 23 or y == 35 or y == 38 then v = 10
        else
          local mort = (y - 19) % 3 == 2 or (x + ((y - 19) // 3 % 2) * 2) % 4 == 3
          v = (mort and y >= 25 and y <= 33) and 3 or 7
        end
        if x == cx - h then v = math.max(v, 10) end
        px(x, y, v)
      end
    end
  end
  px(14, 26, 15); px(14, 27, 13)                       -- window
  for y = 31, 34 do for x = 13, 15 do px(x, y, 0) end end
  px(14, 30, 0)                                         -- door
  -- waypoints for the places still to come
  for _, pl in ipairs(M.PLACES) do
    if pl.cloud and not pl.icon then
      local x, y = pl.cloud[1], pl.cloud[2]
      for _, d in ipairs({ { -1, -2 }, { 0, -2 }, { 1, -2 }, { -2, -1 }, { 2, -1 }, { -2, 0 }, { 2, 0 },
        { -2, 1 }, { 2, 1 }, { -1, 2 }, { 0, 2 }, { 1, 2 } }) do px(x + d[1], y + d[2], 9) end
      px(x, y, 6)
      FB.hline(x - 3, x + 3, y + 4, 5)
    end
  end
  -- fog bank: more hell below
  for y = 104, 117 do
    for x = 5, 58 do
      if (x + y * 3) % ((y > 110) and 4 or 6) == 0 then px(x, y, 2) end
    end
  end
  -- HUD
  FB.text_c("PANDEMONOIZIUM", 32, 0, 15)
  FB.hline(0, 63, 6, 3)
  FB.hline(0, 63, 119, 3)
  bg = FB.save()
end

-- THE DEAD LANDS: the built-in scenery, then the path and the clouds over the places still to come
local bg2 = nil
local function draw_bg2()
  FB.load(ART.picture(ART.deadlands))
  local px = FB.px
  local function dots(pts)
    for i = 2, #pts do
      local a, b = pts[i - 1], pts[i]
      local n = math.max(math.abs(b[1] - a[1]), math.abs(b[2] - a[2]))
      for k = 0, n, 2 do
        px(math.floor(a[1] + (b[1] - a[1]) * k / math.max(n, 1) + 0.5),
           math.floor(a[2] + (b[2] - a[2]) * k / math.max(n, 1) + 0.5), 7)
      end
    end
  end
  local walk = {}
  for _, pt in ipairs(PATH) do if pt[3] == 2 then walk[#walk + 1] = pt end end
  dots(walk)
  dots(PATH2_ON)
  FB.text_c("PANDEMONOIZIUM", 32, 0, 15)
  FB.hline(0, 63, 6, 3)
  FB.hline(0, 63, 119, 3)
  bg2 = FB.save()
end

-- ---------- per frame ----------
function M.tick()
  M.frame = M.frame + 1
  if M.msg_t > 0 then M.msg_t = M.msg_t - 1 end
  local target = M.PLACES[M.sel].s
  local d = target - M.s
  if math.abs(d) > 0.5 then
    M.s = M.s + util.clamp(d, -1.0, 1.0)
  else
    M.s = target
  end
  -- v0.4.6 (SPIKE): the clouds part while the imp stands at a place and
  -- roll back in once he walks away
  local here = not M.walking()
  for i, pl in ipairs(M.PLACES) do
    if pl.cloud then
      if here and i == M.sel then pl.reveal = math.min(1, pl.reveal + 1 / 24)
      else pl.reveal = math.max(0, pl.reveal - 1 / 24) end
    end
  end
end

function M.walking() return math.abs(M.PLACES[M.sel].s - M.s) > 0.5 end

local draw_icon
local function draw_clouds(pl, at)
  if pl.reveal >= 1 then return end
  at = at or pl.cloud
  local x, y = at[1], at[2]
  local part = math.floor(pl.reveal * 12)
  local function lv(v, i, j)
    if part >= 6 then
      local m = (part >= 9) and 2 or 3
      if (x + i + y + j + part) % m == 0 then return nil end
    end
    return v
  end
  FB.draw(CLOUD, x - 14 - part, y - 7, false, lv)
  FB.draw(CLOUD, x - 6 + part, y - 2, true, lv)
end

-- BONEYARD: a little crypt with an inverted cross on its roof, a rounded headstone each side
local CRYPT = FB.sprite({
  ".......c.......",
  ".......c.......",
  ".......c.......",
  "......ccc......",
  ".......c.......",
  "......bbb......",
  ".....bbbbb.....",
  "....bbbbbbb....",
  "....9bb0bb9....",
  ".aa.9b000b9.aa.",
  "aaaa9b000b9aaaa",
  "a33a9b000b9a33a",
  "aaaa9b000b9aaaa",
  "a8aa9bbbbb9aa8a",
  "555555555555555",
})

-- DUNGEON: a cave mouth breaking up out of the ground, fanged (SPIKE's pick: option B,
-- mock-ups/dungeon_map_icon_mockup.py v3)
local CAVE = FB.sprite({
  "........c..........",
  "......c.8..8.......",
  "......9c3cc888.....",
  "......83868877.....",
  "....cc88886777.....",
  "....3868dd95738....",
  "....883dc0c95768...",
  "..cc88d0c0fc9466...",
  "..8868c0f00cf6368..",
  "..888df0000f096358.",
  ".c8880000000003535.",
  "c868300000000035538",
  "8335700f0000f035353",
  "8877500b0f00b033554",
  "4444422222222244444",
})

-- a little picture of a place (under its clouds until they part)
draw_icon = function(pl)
  if pl.icon == "tower" then return end
  local x0, y0 = pl.cloud[1] + 1, pl.cloud[2] - 12   -- beside the path, so the imp doesn't stand on it
  if pl.iat then x0, y0 = pl.iat[1], pl.iat[2] end
  if pl.icon == "boneyard" then
    FB.outline(CRYPT, x0, y0); FB.draw(CRYPT, x0, y0)
    return
  end
  if pl.icon == "datapit" then
    -- a short light panel standing on a lava pit's rim (2026-12-13, SPIKE option E, mock-ups/datapit_icon_mockup.py
    -- v2: "the bottom of D with B on top"). The lights blink the bite-beat's bits, the lava shifts under the grate.
    local fr = (M.frame // 8) % 2
    local pts = {}
    local function put(x, y, v) pts[#pts + 1] = { x, y, v } end
    local function bb(t) return (t * ((t >> 5) | (t >> 8))) & 255 end
    local x1, y1 = x0, y0                                     -- the panel: 13 wide, 10 tall
    for y = y1, y1 + 9 do
      for x = x1, x1 + 12 do
        local edge = x == x1 or x == x1 + 12 or y == y1 + 9
        put(x, y, edge and 6 or 3)
      end
    end
    for x = x1, x1 + 12 do put(x, y1, 9) end
    for x = x1 + 1, x1 + 11 do put(x, y1 + 1, 5) end
    for y = y1 + 2, y1 + 8 do for x = x1 + 1, x1 + 11 do put(x, y, 1) end end
    for r = 0, 2 do
      local v = bb(3000 + (r + fr * 2) * 37)
      local hot = r == (fr * 2) % 3
      for b = 0, 4 do
        local on = ((v >> (7 - b)) & 1) == 1
        put(x1 + 2 + b * 2, y1 + 3 + r * 2, on and (hot and 15 or 11) or (hot and 5 or 2))
      end
    end
    local px0, top = x0 - 1, y0 + 10                          -- the pit: 15 wide, its lit rim, lava under a grate
    for x = px0, px0 + 14 do put(x, top, 7) end
    for y = top + 1, top + 4 do
      for x = px0, px0 + 14 do
        if x == px0 or x == px0 + 14 or y == top + 4 then put(x, y, 5)
        elseif x % 3 == 0 then put(x, y, 2)
        else
          local band = (x // 3 + y // 2 + fr) % 5
          put(x, y, band == 0 and 9 or (band == 1 and 6 or 4))
        end
      end
    end
    local P, on = FB.px, {}
    for _, q in ipairs(pts) do on[q[1] * 256 + q[2]] = true end
    for _, q in ipairs(pts) do                                -- a black outline, like the other icons
      for dx = -1, 1 do
        for dy = -1, 1 do
          if not on[(q[1] + dx) * 256 + q[2] + dy] then P(q[1] + dx, q[2] + dy, 0) end
        end
      end
    end
    for _, q in ipairs(pts) do P(q[1], q[2], q[3]) end
    return
  end
  if pl.icon == "dungeon" then
    FB.outline(CAVE, x0, y0); FB.draw(CAVE, x0, y0)
    return
  end
  if pl.icon == "raceway" then
    -- a checkered flag on a pole, waving. (2026-12-13, SPIKE option A, mock-ups/raceway_flag_mockup.py:
    -- it blended into the dead tree behind it) a black halo all round, white checks, a brighter pole
    local P = FB.px
    local wave = (M.frame // 8) % 2
    local pts = {}
    for y = y0, y0 + 13 do pts[#pts + 1] = { x0, y, 11 } end
    pts[#pts + 1] = { x0, y0 - 1, 15 }
    for j = 0, 5 do
      for i = 0, 7 do
        local dy = ((i // 2 + wave) % 2 == 0) and 0 or 1
        pts[#pts + 1] = { x0 + 1 + i, y0 + j + dy, ((i // 2 + j // 2) % 2 == 0) and 15 or 4 }
      end
    end
    for x = x0 - 2, x0 + 2 do pts[#pts + 1] = { x, y0 + 14, 6 } end
    local on = {}
    for _, q in ipairs(pts) do on[q[1] * 256 + q[2]] = true end
    for _, q in ipairs(pts) do                                -- the halo first
      for dx = -1, 1 do
        for dy = -1, 1 do
          if not on[(q[1] + dx) * 256 + q[2] + dy] then P(q[1] + dx, q[2] + dy, 0) end
        end
      end
    end
    for _, q in ipairs(pts) do P(q[1], q[2], q[3]) end
    return
  end
  if pl.icon == "factory" then
    -- a skull with factory smokestacks coming out of the top of it, smoke rolling off
    local P = FB.px
    local sx, sy = x0, y0 + 6                     -- top left of the skull
    -- three stacks of different heights, banded
    for _, st in ipairs({ { 2, 2 }, { 5, 0 }, { 8, 3 } }) do
      local cx, top = sx + st[1], y0 + st[2]
      for y = top, sy do P(cx, y, 9); P(cx + 1, y, 6) end
      P(cx, top, 12); P(cx + 1, top, 11)
      if top + 2 < sy then P(cx, top + 2, 5); P(cx + 1, top + 2, 4) end
    end
    -- smoke puffs drifting up and off to the right
    for k = 0, 2 do
      local t = (M.frame // 5 + k * 4) % 12
      local px, py = sx + 5 + t // 3, y0 - 1 - t // 2
      if py >= 7 then P(px, py, math.max(2, 7 - t // 2)) end
    end
    -- the skull
    local SK = {
      "..ccccccc..",
      ".ccccccccc.",
      "ccccccccccc",
      "cc000c000cc",
      "cc000c000cc",
      "ccccc0ccccc",
      ".ccccccccc.",
      "..c.c.c.c..",
    }
    for j, row in ipairs(SK) do
      for i = 1, #row do
        local c = row:sub(i, i)
        if c == "c" then P(sx + i - 1, sy + j, (i <= 2) and 13 or 11)
        elseif c == "0" then P(sx + i - 1, sy + j, 0) end
      end
    end
    -- the eyes glow like furnace windows now and then
    if (M.frame // 6) % 5 ~= 0 then P(sx + 3, sy + 5, 6); P(sx + 7, sy + 5, 6) end
    return
  end
  if pl.icon == "pachinko" then
    -- a little pachinko machine: rounded cabinet, pins, a ball falling, a tray
    local P = FB.px
    FB.hline(x0 + 2, x0 + 8, y0, 11)
    P(x0 + 1, y0 + 1, 11); P(x0 + 9, y0 + 1, 11)
    FB.vline(x0, y0 + 2, y0 + 12, 11); FB.vline(x0 + 10, y0 + 2, y0 + 12, 9)
    FB.hline(x0, x0 + 10, y0 + 13, 11); FB.hline(x0 + 1, x0 + 9, y0 + 14, 6)
    for _, d in ipairs({ { 3, 4 }, { 7, 4 }, { 5, 6 }, { 2, 8 }, { 8, 8 }, { 5, 10 } }) do P(x0 + d[1], y0 + d[2], 8) end
    local by = y0 + 2 + (M.frame // 4) % 10                  -- the ball, falling through the pins
    P(x0 + 4 + ((M.frame // 8) % 3), by, 15)
    FB.hline(x0 + 3, x0 + 7, y0 + 12, 5)                      -- tray
    return
  end
  if pl.icon == "harp" then
    -- an old Irish harp: bowed front pillar on the left, swan-necked top,
    -- thick slanted soundbox on the right, strings running down between
    local P = FB.px
    -- soundbox (2 px thick), top right down to the foot
    FB.line(x0 + 9, y0 + 2, x0 + 6, y0 + 14, 11); FB.line(x0 + 10, y0 + 3, x0 + 7, y0 + 14, 7)
    -- the neck: up from the pillar, a dip, then a swan's head rising to the soundbox
    P(x0 + 1, y0 + 3, 12); P(x0 + 2, y0 + 2, 12); P(x0 + 3, y0 + 1, 12); P(x0 + 4, y0 + 1, 10)
    P(x0 + 5, y0 + 2, 10); P(x0 + 6, y0 + 2, 10); P(x0 + 7, y0 + 1, 12); P(x0 + 8, y0, 13); P(x0 + 9, y0 + 1, 12)
    -- forepillar, bowed outwards, meeting the soundbox at the foot
    P(x0 + 1, y0 + 4, 11); P(x0, y0 + 5, 11); P(x0, y0 + 6, 11); P(x0, y0 + 7, 11); P(x0 + 1, y0 + 8, 11)
    P(x0 + 1, y0 + 9, 11); P(x0 + 2, y0 + 10, 11); P(x0 + 3, y0 + 11, 11); P(x0 + 4, y0 + 12, 11); P(x0 + 5, y0 + 13, 11)
    P(x0 + 6, y0 + 15, 9); P(x0 + 5, y0 + 15, 6); P(x0 + 7, y0 + 15, 6)    -- foot
    -- strings: down from the neck until they meet the pillar or soundbox
    local tops = { [2] = 3, [3] = 2, [4] = 2, [5] = 3, [6] = 3, [7] = 2 }
    for k, x in ipairs({ 2, 4, 6 }) do
      local y = y0 + tops[x] + 1
      local v = ((M.frame // 6 + k) % 4 == 0) and 12 or 6     -- strings shimmer
      while y < y0 + 15 and FB.get(x0 + x, y) == 0 do P(x0 + x, y, v); y = y + 1 end
    end
  end
end

function M.draw()
  local page = M.page()
  if page == 2 then
    if not bg2 then draw_bg2() end
    FB.load(bg2)
    for _, c in ipairs(SOON) do
      FB.draw(CLOUD, c[1] - 14, c[2] - 7, false)
      FB.draw(CLOUD, c[1] - 6, c[2] - 2, true)
    end
    -- back up to the caves
    local b = (M.frame // 10) % 2
    for k = 0, 2 do FB.hline(31 - k, 31 + k, 8 + k - b, 12) end
  else
    if not bg then draw_bg() end
    FB.load(bg)
    M.draw_caves()
  end
  M.draw_common(page)
end

function M.draw_caves()
  -- lava river, rolling
  for x = 4, 59 do
    local off = math.floor(1.2 * math.sin(x / 3.0 + M.frame / 10) + 0.5)
    for j, v in ipairs({ 6, 12, 6 }) do
      local vv = v
      if (x + j + M.frame // 3) % 5 == 0 then vv = math.min(15, v + 3) end
      FB.px(x, 56 + j + off, vv)
    end
  end
  -- the spine bridge
  FB.outline(SPINE, 25, 49); FB.draw(SPINE, 25, 49)
  -- glowing window flickers
  if (M.frame // 5) % 7 ~= 0 then FB.px(14, 26, 15) else FB.px(14, 26, 11) end
  -- v1.1: more below (the Dead Lands)
  for j = 0, 3 do FB.hline(29 + j, 35 - j, 110 + j + ((M.frame // 10) % 2), 9) end
end

function M.draw_common(page)
  for _, pl in ipairs(M.PLACES) do if pl.page == page and pl.icon and pl.reveal > 0 then draw_icon(pl) end end
  for _, pl in ipairs(M.PLACES) do
    if pl.page == page then
      if pl.cloud then draw_clouds(pl) end
      if pl.cloud2 then draw_clouds(pl, pl.cloud2) end   -- the tall tower needs a second bank
    end
  end
  -- selection brackets around the chosen place (blinking), when it's in this area
  local pl = M.PLACES[M.sel]
  if pl.page == page and (M.frame // 8) % 2 == 0 then
    local x0, y0, x1, y1
    if pl.box then
      x0, y0, x1, y1 = pl.box[1], pl.box[2], pl.box[3], pl.box[4]
    elseif pl.iat then
      x0, y0, x1, y1 = pl.iat[1] - 2, pl.iat[2] - 2, pl.iat[1] + 12, pl.iat[2] + 16
    elseif pl.icon then
      x0, y0, x1, y1 = pl.cloud[1] - 1, pl.cloud[2] - 14, pl.cloud[1] + 12, pl.cloud[2] + 5
    elseif pl.cloud then
      x0, y0, x1, y1 = pl.cloud[1] - 5, pl.cloud[2] - 5, pl.cloud[1] + 5, pl.cloud[2] + 6
    else
      x0, y0, x1, y1 = 4, 15, 24, 40
    end
    for _, c in ipairs({ { x0, y0, 1, 1 }, { x1, y0, -1, 1 }, { x0, y1, 1, -1 }, { x1, y1, -1, -1 } }) do
      FB.px(c[1], c[2], 15); FB.px(c[1] + c[3], c[2], 15); FB.px(c[1], c[2] + c[4], 15)
    end
  end
  -- the traveller, bobbing while he walks
  local fx, fy = point_at(M.s)
  local bob = (M.walking() and (M.frame // 4) % 2 == 0) and 1 or 0
  local ix, iy = math.floor(fx - 3 + 0.5), math.floor(fy - 9 + 0.5) - bob
  FB.outline(IMP, ix, iy, false)
  FB.draw(IMP, ix, iy, false)
  -- the place name
  local name = (M.msg_t > 0 and M.msg) or pl.name
  FB.px(6, 124, 12); FB.px(7, 123, 12); FB.px(7, 125, 12); FB.px(8, 124, 12)
  FB.text(name, 12, 122, 15)
end

-- grid cell of the imp (for the grid view)
function M.imp_cell()
  local fx, fy = point_at(M.s)
  return math.floor(fx / 8) + 1, math.floor(fy / 8) + 1
end

-- the path points in one area (for the grid view)
function M.path_in(page)
  local t = {}
  for _, pt in ipairs(PATH) do if pt[3] == page then t[#t + 1] = pt end end
  if page == 2 then for _, pt in ipairs(PATH2_ON) do t[#t + 1] = pt end end
  return t
end

-- the first / last place in an area
function M.first_on(page) for i, pl in ipairs(M.PLACES) do if pl.page == page then return i end end end
function M.last_on(page) local k for i, pl in ipairs(M.PLACES) do if pl.page == page then k = i end end return k end

M.PATH = PATH

return M
