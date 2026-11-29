local M = {}

local function direction_between(from, to)
	if from.x == to.x and from.y ~= to.y then
		return to.y > from.y and "DOWN" or "UP"
	end
	if from.y == to.y and from.x ~= to.x then
		return to.x > from.x and "RIGHT" or "LEFT"
	end
end

function M.find_next_turn(point_at, sequence, lookahead)
	local previous
	for index = sequence - 1, math.max(0, sequence - 80), -1 do
		previous = point_at(index)
		if previous then
			break
		end
	end

	local current_index = sequence
	local current
	while current_index <= sequence + lookahead do
		current = point_at(current_index)
		if current then
			break
		end
		current_index = current_index + 1
	end
	if not current then
		return nil
	end

	local current_direction = previous and direction_between(previous, current)
	if not current_direction then
		previous = current
		current_index = current_index + 1
		while current_index <= sequence + lookahead do
			current = point_at(current_index)
			if current then
				current_direction = direction_between(previous, current)
				if current_direction then
					break
				end
				previous = current
			end
			current_index = current_index + 1
		end
	end
	if not current_direction then
		return nil
	end

	previous = current
	for index = current_index + 1, sequence + lookahead do
		local next_point = point_at(index)
		if next_point then
			local next_direction = direction_between(previous, next_point)
			if next_direction then
				if next_direction ~= current_direction then
					return current_direction, next_direction, index - sequence
				end
				previous = next_point
			end
		end
	end

	return current_direction
end

return M
