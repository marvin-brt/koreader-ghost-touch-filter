-- KOReader user patch: ghost touch gatekeeper.
-- Works together with 2-dpad-l-gestures.lua, which must be enabled:
-- https://github.com/Alanrds10/koreader-ghost-touch-dpad (MIT, Alan Rodrigues)
-- Every contact is recorded on its own; only clean, deliberate swipes and
-- L gestures are handed on. Everything else is dropped.
local READ_X = 0.50     -- in a book, sideways: at least 50% of the screen width
local READ_Y = 0.35     -- in a book, up/down: at least 35% of the screen height
local MENU = 0.33       -- in menus: at least 33% of the screen width
local L_LEG = 0.22      -- L gesture: each leg at least 22% of the screen width
local MIN_MS, MAX_MS = 60, 2000  -- allowed duration
local MIN_POINTS = 6    -- a real finger leaves a dense trail
local MAX_JUMP = 0.20   -- largest single step, fraction of the screen width
local PAUSE_MS = 300    -- minimum time between two accepted gestures
-- Contacts starting in these areas are ignored. Empty by default, because the
-- noisy spots differ on every device (see README on how to find yours).
-- Format: x1, y1, x2, y2 as fractions of the screen, for example
--     { 0.035, 0.645, 0.145, 0.690 },
local ZONES = {
}

local GD = require("device/gesturedetector")
local UIManager = require("ui/uimanager")
local time = require("ui/time")
local abs, sqrt = math.abs, math.sqrt

local dpad = GD.feedEvent
if not debug.getinfo(dpad, "S").source:find("dpad-l-gestures", 1, true) then
    error("2-dpad-l-gestures.lua is not enabled")
end

local tracks, last_ok = {}, nil

local function inBook()
    local R = package.loaded["apps/reader/readerui"]
    local stack = UIManager._window_stack
    for i = #stack, 1, -1 do
        local w = stack[i].widget
        if not w.invisible and not w.toast then
            return R ~= nil and R.instance ~= nil and w == R.instance
        end
    end
end

local function inZone(x, y)
    for _, z in ipairs(ZONES) do
        if x >= z[1] and x <= z[3] and y >= z[2] and y <= z[4] then return true end
    end
end

local function deliberate(t, now, W, H)
    local ms = time.to_ms(now - t.t0)
    if t.bad or #t < MIN_POINTS or ms < MIN_MS or ms > MAX_MS then return end
    if last_ok and abs(time.to_ms(now - last_ok)) < PAUSE_MS then return end
    local book = inBook()
    if book ~= t.book then return end
    local dx, dy = t[#t].x - t[1].x, t[#t].y - t[1].y
    local ax, ay = abs(dx), abs(dy)
    if dy >= L_LEG * W and ax >= L_LEG * W then
        return t.len <= 1.3 * (ax + ay) -- L shape, checked in detail later
    end
    if t.len > 1.25 * sqrt(dx * dx + dy * dy) then return end
    if ay <= 0.35 * ax then return ax >= (book and READ_X or MENU) * W end
    if ax <= 0.35 * ay then return ay >= (book and READ_Y * H or MENU * W) end
end

function GD:feedEvent(tevs)
    local s = self.screen
    local W, H, rot = s:getWidth(), s:getHeight(), s:getTouchRotation()
    for _, tev in ipairs(tevs) do
        local slot, t = tev.slot, tracks[tev.slot]
        if tev.x and tev.y then
            local x, y = tev.x, tev.y
            local bad = inZone(x / (rot % 2 == 1 and H or W), y / (rot % 2 == 1 and W or H))
            if rot == 1 then x, y = W - y, x
            elseif rot == 2 then x, y = W - x, H - y
            elseif rot == 3 then x, y = y, H - x end
            if not t and tev.id ~= -1 then
                t = { t0 = tev.timev, len = 0, bad = bad, book = inBook(), { x = x, y = y } }
                tracks[slot] = t
            elseif t then
                local p = t[#t]
                local step = sqrt((x - p.x) ^ 2 + (y - p.y) ^ 2)
                if step > MAX_JUMP * W then t.bad = true end
                if step >= 2 and #t < 2000 then
                    t.len = t.len + step
                    t[#t + 1] = { x = x, y = y }
                end
            end
        end
        if tev.id == -1 then
            tracks[slot] = nil
            if t and deliberate(t, tev.timev, W, H) then
                last_ok = tev.timev
                -- Replay the clean trail as a single finger.
                for _, p in ipairs(t) do
                    dpad(self, { { slot = 0, id = 0, x = p.x, y = p.y } })
                end
                dpad(self, { { slot = 0, id = -1 } })
            end
        end
    end
    return {}
end
