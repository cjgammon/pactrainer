local script_directory = arg[0]:match("(.*/)") or ""
package.path = script_directory .. "../?.lua;" .. package.path

local step_rewind = require("pactrainer.step_rewind")

-- Run the controller for a number of frames, storing a label for each capture.
local function run(controller, frames, playing)
	for _ = 1, frames do
		local action = controller:update(playing ~= false, true, false)
		if action == "capture" then
			controller:store("state" .. controller:count() + 1)
		end
	end
end

local rewinder = step_rewind.new({interval = 30, capacity = 4, min_age = 15})

assert(rewinder:update(true, true, true) == "empty", "nothing to rewind before any capture")
rewinder:update(true, true, false)

rewinder = step_rewind.new({interval = 30, capacity = 4, min_age = 15})
assert(rewinder:update(false, true, false) == nil, "do not capture outside gameplay")
assert(rewinder:update(true, true, false) == "capture", "capture as soon as gameplay starts")
rewinder:store("state1")
run(rewinder, 29)
assert(rewinder:count() == 1, "wait a full interval between captures")
run(rewinder, 1)
assert(rewinder:count() == 2, "capture again after the interval")

-- snapshots now at ticks 2 (state1) and 32 (state2); now = 32
run(rewinder, 10) -- now = 42, state2 is only 10 frames old
local action, data, seconds = rewinder:update(true, true, true)
assert(action == "rewind" and data == "state1", "skip snapshots newer than the minimum age")
assert(math.abs(seconds - 41 / 60) < 1e-9, "report how far back the rewind went")
assert(rewinder:count() == 1, "discard the abandoned future")

assert(rewinder:update(true, true, true) == nil, "held key does not repeat")
assert(rewinder:update(true, true, false) == nil, "no capture straight after a rewind")
assert(rewinder:update(true, true, true) == "empty", "nothing older than the first snapshot")
rewinder:update(true, true, false)

-- paused frames do not advance time, so a paused press can't reach a too-recent snapshot
local paused = step_rewind.new({interval = 30, capacity = 4, min_age = 15})
paused:update(true, true, false)
paused:store("only")
for _ = 1, 100 do paused:update(true, false, false) end
assert(paused:update(true, false, true) == "empty", "paused time does not age snapshots")

-- repeated presses step further back, one snapshot each
local stepper = step_rewind.new({interval = 30, capacity = 10, min_age = 15})
run(stepper, 121) -- captures at ticks 1, 31, 61, 91, 121
assert(stepper:count() == 5, "five captures")
action, data = stepper:update(true, true, true)
assert(data == "state4", "first press goes to the newest snapshot old enough")
stepper:update(true, true, false) -- one frame runs after the rewind
action, data, seconds = stepper:update(true, true, true)
assert(data == "state3", "next press steps one snapshot further back")
assert(math.abs(seconds - 63 / 60) < 1e-9, "accumulate rewound time across presses")
stepper:update(true, true, false)
run(stepper, 40)
assert(stepper:count() == 4, "recording resumes on the new timeline")
action, data, seconds = stepper:update(true, true, true)
assert(math.abs(seconds - 42 / 60) < 1e-9, "a capture starts a new rewind session")

-- capacity evicts the oldest snapshots
local bounded = step_rewind.new({interval = 30, capacity = 3, min_age = 15})
run(bounded, 200)
assert(bounded:count() == 3, "keep at most capacity snapshots")

bounded:clear()
assert(bounded:count() == 0, "clear drops all snapshots")
assert(bounded:update(true, true, false) == "capture", "capture immediately after clear")

print("step rewind test passed")
