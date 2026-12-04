-- The recorded run of one level: where Pac-Man was on every frame.
--
-- Pattern files hold one "yyyxxx" position per frame, mixed with marker lines
-- (REMARK, ------, ++++++, ######) that are not frames.  "elapsed" counts frames
-- from the first frame Pac-Man moves away from his start position, so the
-- recording lines up with the player whatever the length of the READY pause.
--
-- Screen directions: x grows to the LEFT and y grows DOWN.
local M = {}

local LOCATE_WINDOW = 180   -- frames either side of the expected frame to search
local LOCATE_SLACK = 2      -- pixels off the recorded line still counted as on it

local function wrap(delta)
	if delta > 128 then return delta - 256 end
	if delta < -128 then return delta + 256 end
	return delta
end

local function axis_direction(dx, dy)
	if dx ~= 0 then
		return dx > 0 and "LEFT" or "RIGHT", "x"
	end
	return dy > 0 and "DOWN" or "UP", "y"
end

function M.new()
	local frames = {}
	local first_move
	local intents  -- intents[i]: direction the joystick must hold for the move into frame i
	local timeline = {}

	function timeline:add(line)
		if not string.match(line, "^%d%d%d%d%d%d$") then
			return
		end
		local point = {
			y = tonumber(string.sub(line, 1, 3)),
			x = tonumber(string.sub(line, 4, 6))
		}
		frames[#frames + 1] = point
		intents = nil
		if not first_move and #frames > 1 and (point.x ~= frames[1].x or point.y ~= frames[1].y) then
			first_move = #frames
		end
	end

	-- A straight step holds its own direction.  A diagonal step is Pac-Man cutting a
	-- corner, which means the direction across the last straight run is already
	-- held.  A stalled frame keeps whatever was held before.
	local function build_intents()
		intents = {}
		local held, straight_axis
		for i = 2, #frames do
			local dx = wrap(frames[i].x - frames[i - 1].x)
			local dy = wrap(frames[i].y - frames[i - 1].y)
			if dx ~= 0 and dy ~= 0 then
				held = straight_axis == "x" and axis_direction(0, dy) or axis_direction(dx, 0)
			elseif dx ~= 0 or dy ~= 0 then
				held, straight_axis = axis_direction(dx, dy)
			end
			intents[i] = held
		end
	end

	local function index_of(elapsed)
		return first_move and elapsed and first_move + elapsed
	end

	function timeline:start()
		return frames[1]
	end

	-- Where the recorded run was.  Before Pac-Man moves (elapsed nil) that is the
	-- start position; after the recording ends it is nil.
	function timeline:position(elapsed)
		if elapsed == nil or not first_move then
			return frames[1]
		end
		return frames[first_move + elapsed]
	end

	-- When the recorded run was at (x, y), as an elapsed frame count, choosing the
	-- moment nearest to `elapsed`.  The player's timing error is elapsed minus this.
	-- nil when the player is off the recorded line.
	function timeline:locate(x, y, elapsed)
		local expected = index_of(elapsed)
		if not expected then
			return nil
		end
		local best, best_score
		for i = math.max(first_move, expected - LOCATE_WINDOW), math.min(#frames, expected + LOCATE_WINDOW) do
			local p = frames[i]
			local off = math.abs(wrap(p.x - x)) + math.abs(wrap(p.y - y))
			if off <= LOCATE_SLACK then
				local score = off * 1000 + math.abs(i - expected)
				if not best_score or score < best_score then
					best, best_score = i, score
				end
			end
		end
		return best and best - first_move
	end

	-- The direction the recorded run was holding at `elapsed`.
	function timeline:held(elapsed)
		local i = index_of(elapsed)
		if not i then
			return nil
		end
		if not intents then
			build_intents()
		end
		return intents[i]
	end

	-- Every change of direction the recorded run pressed between two elapsed
	-- frames (inclusive), in order, as {at = <elapsed>, direction = "LEFT"}.
	-- `at` is the frame to press on: the move it steers happens on the next frame.
	function timeline:turns(from, to)
		local list = {}
		if not first_move then
			return list
		end
		if not intents then
			build_intents()
		end
		for k = math.max(3, first_move + from + 1), math.min(#frames, first_move + to + 1) do
			local before, now = intents[k - 1], intents[k]
			if before and now and before ~= now then
				list[#list + 1] = {at = k - 1 - first_move, direction = now}
			end
		end
		return list
	end

	return timeline
end

return M
