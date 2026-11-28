local script_directory = arg[0]:match("(.*/)") or ""
package.path = script_directory .. "../?.lua;" .. package.path

local replay = require("pactrainer.replay")
local controller = replay.new()
local inactive_controller = replay.new()

assert(inactive_controller:update(0, 3, 1, 0, false) == nil, "do not capture outside Pac-Man gameplay")
assert(inactive_controller:update(3, 2, 1, 0, false) == nil, "do not capture outside active play")
assert(inactive_controller:update(3, 3, 1, 0, false) == "save", "capture once gameplay becomes active")

assert(controller:update(3, 3, 1, 1, true) == "unavailable", "replay should be unavailable before a level start is captured")
assert(controller:update(3, 3, 1, 1, true) == nil, "held replay input should not retrigger")
controller:update(3, 3, 1, 1, false)

assert(controller:update(3, 3, 1, 0, false) == "save", "capture the first active frame with no pellets eaten")
assert(controller:update(3, 3, 1, 0, false) == nil, "capture a level start only once")
assert(controller:update(3, 3, 1, 0, true) == "load", "replay the captured level start on a fresh key press")
assert(controller:update(3, 3, 1, 0, true) == nil, "held replay input should not reload repeatedly")
controller:update(3, 3, 1, 0, false)
assert(controller:update(3, 3, 1, 0, true) == "load", "allow replay again after the key is released")

assert(controller:update(3, 3, 2, 0, false) == "save", "capture a new level start")
assert(controller:update(3, 3, 2, 0, false) == nil, "capture a new level only once")

controller:reset()
assert(controller:update(3, 3, 2, 0, false) == "save", "reset should allow the next active level start to be captured")

print("level replay state test passed")
