-- The side panel of the "Pac-Man Trainer" layout view (artwork/pacman/default.lay):
-- a timing readout and a four-lane note track.  The layout declares the items;
-- this module feeds them positions, colours and LED states every frame through
-- MAME's item callbacks, so the panel scales with the window and shows up in
-- snapshots.
local segments = require("pactrainer.segments")

local M = {}

M.VIEW = "Pac-Man Trainer"

-- Must match tools/make_layout.py, which writes default.lay (view units).
local G = {
	view_w = 336, view_h = 288,
	lane_x0 = 234, lane_w = 22, lane_step = 25, lane_top = 64,
	arrow = 20, hit_center = 252, notes = 16,
}
M.LANES = {"LEFT", "UP", "DOWN", "RIGHT"}
M.LOOKAHEAD = 90   -- frames of upcoming turns on the track (1.5 s)
M.TRAIL = 6        -- frames a note stays visible after its press frame

local FRAMES_PER_SECOND = 60.606
local SCALE = (G.hit_center - G.lane_top - G.arrow / 2) / M.LOOKAHEAD   -- view units per frame

local function rgba(a, r, g, b) return emu.render_color(a, r, g, b) end
local HIDDEN = {0, 0, 0, 0}
local COLORS = {
	good = {1, 0.2, 1, 0.2}, bad = {1, 1, 0.25, 0.25}, off = {1, 0.45, 0.45, 0.45},
	note_coming = {1, 1, 0.9, 0.1}, note_now = {1, 0.2, 1, 0.2}, note_past = {0.5, 0.6, 0.6, 0.6},
	key_idle = {1, 0.18, 0.18, 0.22}, key_held = {1, 0.2, 0.4, 0.85}, key_pressed = {1, 1, 1, 1},
}

local function bounds(x, y, w, h)
	return emu.render_bounds(x / G.view_w, y / G.view_h, (x + w) / G.view_w, (y + h) / G.view_h)
end

local function lane_index(direction)
	for i, lane in ipairs(M.LANES) do
		if lane == direction then return i end
	end
	return 1
end

-- What the panel shows, as plain data:
--   timing    frames early (-) or late (+), or nil when there's nothing to compare
--   turns     {{in_frames = n, direction = "UP"}, ...}: n frames until the press frame
--   held      direction the recorded run is holding, or nil
--   pressing  {UP = true, ...}: what the player is holding
function M.empty()
	return {turns = {}, pressing = {}}
end

function M.new()
	local contents = M.empty()
	local panel = {}
	local last_view = {}      -- target index -> view name, to spot when the panel view appears
	local previous_view       -- the view to return to when the panel is hidden

	function panel:show(new_contents)
		contents = new_contents
	end

	local function timing_digits()
		local frames = contents.timing
		if not frames then
			return 0, segments.number("", 3), 0, segments.number("", 4), COLORS.off
		end
		local size = math.min(math.abs(frames), 999)
		local ms = math.min(size * 1000 / FRAMES_PER_SECOND, 999.9)
		return segments.sign(frames), segments.number(tostring(size), 3),
			segments.sign(frames), segments.number(string.format("%.1f", ms), 4),
			math.abs(frames) <= 1 and COLORS.good or COLORS.bad
	end

	local function install(view)
		local items = view.items
		local function timing_color() local _, _, _, _, c = timing_digits(); return rgba(table.unpack(c)) end
		local function hook(id, state_fn)
			local item = items[id]
			if item then
				item:set_element_state_callback(state_fn)
				item:set_color_callback(timing_color)
			end
		end
		hook("tp_frames_sign", function() return (timing_digits()) end)
		hook("tp_ms_sign", function() local _, _, s = timing_digits(); return s end)
		for i = 1, 3 do
			hook("tp_frames_" .. i, function() local _, d = timing_digits(); return d[i] end)
		end
		for i = 1, 4 do
			hook("tp_ms_" .. i, function() local _, _, _, d = timing_digits(); return d[i] end)
		end
		for _, id in ipairs({"tp_frames_unit", "tp_ms_unit"}) do
			if items[id] then items[id]:set_color_callback(timing_color) end
		end
		for _, lane in ipairs(M.LANES) do
			local key = items["tp_key_" .. lane]
			if key then
				key:set_color_callback(function()
					local c = contents.pressing[lane] and COLORS.key_pressed
						or contents.held == lane and COLORS.key_held or COLORS.key_idle
					return rgba(table.unpack(c))
				end)
			end
		end
		for n = 1, G.notes do
			local note = items["tp_note_" .. n]
			if note then
				-- the note element's state picks its arrow: the lane's 0-based index
				note:set_element_state_callback(function()
					local turn = contents.turns[n]
					return turn and lane_index(turn.direction) - 1 or 0
				end)
				note:set_bounds_callback(function()
					local turn = contents.turns[n]
					local lane = turn and lane_index(turn.direction) or 1
					local x = G.lane_x0 + (lane - 1) * G.lane_step + (G.lane_w - G.arrow) / 2
					local center = turn and G.hit_center - turn.in_frames * SCALE or G.lane_top
					return bounds(x, center - G.arrow / 2, G.arrow, G.arrow)
				end)
				note:set_color_callback(function()
					local turn = contents.turns[n]
					if not turn then return rgba(table.unpack(HIDDEN)) end
					local c = turn.in_frames == 0 and COLORS.note_now
						or turn.in_frames > 0 and COLORS.note_coming or COLORS.note_past
					return rgba(table.unpack(c))
				end)
			end
		end
	end

	-- Hook the panel items of every render target showing the panel view (the
	-- window, and the hidden one MAME uses for snapshots).  Cheap to call each frame.
	function panel:attach(render)
		for _, target in ipairs(render.targets) do
			local view = target.current_view
			local name = view and view.name
			if name == M.VIEW and last_view[target.index] ~= name then
				install(view)
			end
			last_view[target.index] = name
		end
	end

	function panel:visible(render)
		local view = render.ui_target.current_view
		return view ~= nil and view.name == M.VIEW
	end

	-- Switch the window between the panel view and the view it had before.
	-- Returns false when the layout file isn't installed.
	function panel:toggle(render)
		local target = render.ui_target
		local names = target.view_names
		local panel_index, fallback
		for i, name in ipairs(names) do
			if name == M.VIEW then panel_index = i elseif not fallback then fallback = i end
		end
		if not panel_index then
			return false
		end
		if target.view_index == panel_index then
			target.view_index = previous_view or fallback
		else
			previous_view = target.view_index
			target.view_index = panel_index
		end
		return true
	end

	return panel
end

return M
