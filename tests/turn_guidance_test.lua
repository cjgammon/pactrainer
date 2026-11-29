local script_directory = arg[0]:match("(.*/)") or ""
package.path = script_directory .. "../?.lua;" .. package.path

local guidance = require("pactrainer.turn_guidance")
local points = {
	{x = 128, y = 196},
	{x = 129, y = 196},
	{x = 130, y = 196},
	{x = 131, y = 196},
	{x = 132, y = 196},
	{x = 133, y = 196},
	{x = 134, y = 196},
	{x = 135, y = 196},
	{x = 136, y = 196},
	{x = 136, y = 195}
}

local function point_at(index)
	return points[index + 1]
end

local direction, next_turn, distance = guidance.find_next_turn(point_at, 0, 20)
assert(direction == "RIGHT", "identify the current path direction at level start")
assert(next_turn == "UP", "identify the next turn direction")
assert(distance == 9, "report pixels remaining until the turn")

direction, next_turn, distance = guidance.find_next_turn(point_at, 5, 20)
assert(direction == "RIGHT", "retain the current direction before a turn")
assert(next_turn == "UP" and distance == 4, "update the cue as Pac-Man approaches the turn")

direction, next_turn, distance = guidance.find_next_turn(point_at, 9, 20)
assert(direction == "UP", "identify the new direction after turning")
assert(next_turn == nil and distance == nil, "return no next turn when the route stays straight")

print("turn guidance test passed")
