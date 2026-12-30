-- KOReader user patch: while reading, only long deliberate swipes count.
-- Menus, dialogs and the file browser are not affected.
local MIN_X = 0.50      -- sideways swipe: at least 50% of the screen width
local MIN_Y = 0.35      -- up/down swipe: at least 35% of the screen height
local MIN_MS, MAX_MS = 80, 1500  -- allowed duration
local MIN_POINTS = 6    -- a real finger leaves a dense trail
local MAX_JUMP = 0.25   -- ghost touches jump: largest step allowed
local PAUSE_MS = 400    -- minimum time between two accepted swipes

local Event = require("ui/event")
local GD = require("device/gesturedetector")
local Geom = require("ui/geometry")
local UIManager = require("ui/uimanager")
local time = require("ui/time")
local abs, max, sqrt = math.abs, math.max, math.sqrt
local tracks, last_ok = {}, nil

local function reader()
    local R = package.loaded["apps/reader/readerui"]
    local ui = R and R.instance
    if not ui then return end
    local stack = UIManager._window_stack
    for i = #stack, 1, -1 do
        local w = stack[i].widget
        if not w.invisible and not w.toast then
            return w == ui and ui or nil
        end
    end
end

local function track(tev, ui, W, H)
    local t = tracks[tev.slot]
    if tev.id == -1 then
        tracks[tev.slot] = nil
    elseif tev.x and tev.y and (not t or t.id ~= tev.id) then
        tracks[tev.slot] = { id = tev.id, ui = ui, x0 = tev.x, y0 = tev.y,
            x = tev.x, y = tev.y, t0 = tev.timev, n = 1, len = 0, jump = 0 }
        return
    end
    if not t or not tev.x or not tev.y then return end
    local dx, dy = tev.x - t.x, tev.y - t.y
    if dx ~= 0 or dy ~= 0 then
        t.n = t.n + 1
        t.len = t.len + sqrt(dx * dx + dy * dy)
        t.jump = max(t.jump, abs(dx) / W, abs(dy) / H)
        t.x, t.y = tev.x, tev.y
    end
    return tev.id == -1 and t or nil
end

local function swipeFrom(t, now, W, H)
    local dx, dy = t.x - t.x0, t.y - t.y0
    local ax, ay = abs(dx), abs(dy)
    local dist = sqrt(dx * dx + dy * dy)
    if t.len > dist * 1.25 then return end
    local dir
    if ax >= MIN_X * W and ay <= 0.35 * ax then
        dir = dx < 0 and "west" or "east"
    elseif ay >= MIN_Y * H and ax <= 0.35 * ay then
        dir = dy < 0 and "north" or "south"
    else
        return
    end
    return { ges = "swipe", direction = dir, distance = dist, time = now,
        pos = Geom:new{ x = t.x0, y = t.y0, w = 0, h = 0 },
        end_pos = Geom:new{ x = t.x, y = t.y, w = 0, h = 0 } }
end

local feedEvent = GD.feedEvent
function GD:feedEvent(tevs)
    local ui = reader()
    local W, H = self.screen:getWidth(), self.screen:getHeight()
    if self.screen:getTouchRotation() % 2 == 1 then W, H = H, W end
    local done, now
    for _, tev in ipairs(tevs) do
        local t = track(tev, ui, W, H)
        if t then
            local ms = time.to_ms(tev.timev - t.t0)
            if ui and t.ui == ui and t.n >= MIN_POINTS and t.jump <= MAX_JUMP
                and ms >= MIN_MS and ms <= MAX_MS then
                done, now = t, tev.timev
            end
        end
    end
    local out = feedEvent(self, tevs)
    if not ui then return out end
    if not done or (last_ok and abs(time.to_ms(now - last_ok)) < PAUSE_MS) then return {} end
    local ges = swipeFrom(done, now, W, H)
    if not ges and done.len >= MIN_X * W then -- L-shaped gestures and the like
        for _, g in ipairs(out) do
            if g.ges == "multiswipe" then ges = g end
        end
    end
    if not ges then return {} end
    last_ok, ges.deliberate = now, true
    return { ges }
end

-- Also catches holds and taps, which KOReader emits from timers.
local adjust = GD.adjustGesCoordinate
function GD:adjustGesCoordinate(ges)
    local ui = reader()
    if ui and not ges.deliberate then
        return { ges = "blocked", pos = ges.pos, time = ges.time }
    end
    ges = adjust(self, ges)
    -- Guaranteed way into the menu: long swipe down from the top.
    if ui and ges.ges == "swipe" and ges.direction == "south"
        and ges.pos.y < 0.2 * self.screen:getHeight() then
        UIManager:nextTick(function() ui:handleEvent(Event:new("ShowMenu")) end)
        return { ges = "blocked", pos = ges.pos, time = ges.time }
    end
    return ges
end
