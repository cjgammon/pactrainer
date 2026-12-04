local script_directory = arg[0]:match("(.*/)") or ""
package.path = script_directory .. "../?.lua;" .. package.path

local run_timeline = require("pactrainer.run_timeline")

local function build(lines)
	local timeline = run_timeline.new()
	for _, line in ipairs(lines) do
		timeline:add(line)
	end
	return timeline
end

local function pos(y, x)
	return string.format("%03d%03d", y, x)
end

-- position: the ghost Pac-Man
local timeline = build({
	"196128", "196128", "196128",       -- READY: standing still
	"196129",                           -- first move
	"196130",
	"REMARK:Push left until you see 800, then push right",
	"196130",                           -- a stalled frame still counts as a frame
	"------",
	"196132"
})
local function at(elapsed)
	local p = timeline:position(elapsed)
	return p and pos(p.y, p.x)
end
assert(at(nil) == "196128", "before Pac-Man moves the ghost waits at the start")
assert(timeline:start().x == 128, "expose the start position")
assert(at(0) == "196129", "elapsed 0 is the first frame of movement")
assert(at(1) == "196130", "one frame later")
assert(at(2) == "196130", "repeated positions are kept so the timing holds")
assert(at(3) == "196132", "marker lines are not frames")
assert(at(4) == nil, "nothing after the recording ends")

local still = build({"196128", "196128"})
assert(still:position(5).x == 128, "a recording that never moves stays at the start")

-- locate: how early or late the player is
-- a straight run left (x growing) from x=100: elapsed e is at x = 101 + e
local straight = {"196100"}
for x = 101, 160 do straight[#straight + 1] = pos(196, x) end
local run = build(straight)
assert(run:locate(111, 196, 10) == 10, "on the recorded spot at the recorded time")
assert(run:locate(108, 196, 10) == 7, "three frames late: the recording was here at 7")
assert(run:locate(113, 196, 10) == 12, "two frames early")
assert(run:locate(111, 197, 10) == 10, "a pixel off the line still counts")
assert(run:locate(111, 210, 10) == nil, "off the recorded line entirely")
assert(run:locate(111, 196, nil) == nil, "no timing before the player moves")

-- turns and held: which way to press, and on which frame
-- left along y=196 for 5 moves, cut the corner (2 diagonal moves), then down
local corner = {"196100"}
for x = 101, 105 do corner[#corner + 1] = pos(196, x) end    -- elapsed 0..4, moving LEFT
corner[#corner + 1] = pos(197, 106)                           -- elapsed 5, corner: DOWN held
corner[#corner + 1] = pos(198, 107)                           -- elapsed 6
for y = 199, 205 do corner[#corner + 1] = pos(y, 107) end     -- elapsed 7.., moving DOWN
local route = build(corner)
assert(route:held(0) == "LEFT", "x growing is LEFT on screen")
assert(route:held(6) == "DOWN", "y growing is DOWN, held through the whole corner")
local list = route:turns(0, 20)
assert(#list == 1 and list[1].direction == "DOWN", "one turn: the corner")
assert(list[1].at == 4, "press on frame 4, the frame before the corner move at 5")
assert(#route:turns(5, 20) == 0, "a window that starts after the press frame misses it")
assert(#route:turns(0, 3) == 0, "a window that ends before the press frame misses it")
assert(#route:turns(4, 4) == 1, "the window includes both ends")

-- a reversal is a turn too, and stalls don't count as one
local reverse = build({"196100", "196101", "196102", "196102", "196103", "196102", "196101"})
list = reverse:turns(0, 10)
assert(#list == 1 and list[1].direction == "RIGHT" and list[1].at == 3, "reverse after a stalled frame")

-- the tunnel wraps from x=0 to x=255 without looking like a reversal
local tunnel = build({"124003", "124002", "124001", "124000", "124255", "124254"})
assert(#tunnel:turns(0, 10) == 0 and tunnel:held(3) == "RIGHT", "wrapping through the tunnel keeps the direction")

print("run timeline test passed")
