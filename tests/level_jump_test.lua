local script_directory = arg[0]:match("(.*/)") or ""
package.path = script_directory .. "../?.lua;" .. package.path

local level_jump = require("pactrainer.level_jump")

local jump = level_jump.new({1, 2, 3, 5}, 3)
local function idle(n, level)
	local action, chosen
	for _ = 1, n do
		action, chosen = jump:update(false, level)
		if action then return action, chosen end
	end
end

-- first press offers the level after the current one
local action, chosen = jump:update(true, 2)
assert(action == "choose" and chosen == 3, "starts at the next level")
assert(jump:update(true, 2) == nil, "holding the key is one press")
assert(idle(2, 2) == nil, "waits for the delay")
action, chosen = idle(1, 2)
assert(action == "load" and chosen == 3, "loads the choice after the delay")
assert(idle(10, 2) == nil, "and only once")

-- further presses step through what exists, skipping gaps and wrapping
jump:update(true, 3); jump:update(false, 3)
action, chosen = jump:update(true, 3)
assert(chosen == 1, "wraps from the last level (5) to the first")
jump:update(false, 3)
action, chosen = jump:update(true, 3)
assert(chosen == 2, "steps on")
action, chosen = idle(3, 3)
assert(action == "load" and chosen == 2, "loads the last choice")

-- a press resets the delay
jump:update(true, 5)
idle(2, 5)
jump:update(true, 5)
assert(idle(2, 5) == nil, "the delay restarts with each press")

-- no states, nothing happens
assert(level_jump.new({}, 3):update(true, 1) == nil, "no levels, no jump")

print("level jump test passed")
