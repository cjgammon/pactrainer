--Pattern Trainer for Pac-Man
--by Jon Wilson (10yard)
--
--The Pac-Man Trainer is an aid to learning the common patterns for completing boards.  
--You follow an on-screen path through each board.  For the pattern to hold,  you must
--stay on track and turn the corners quickly.  
--
--The HUD shows information which can help during gameplay.  
--On the left of the screen you will see the current level (e.g. "L. 001"),  the current
--pattern (e.g. "P. 1/3"), and the current status (e.g. S. ACE).  The status will change 
--if you start falling behind to "OK" and finally "BAD" based on the number of dropped 
--movements/frames.  It is still possible to complete the board with a "BAD" status but 
--following the path will not guarantee success and you should be more cautious.  
--If you die then the pattern will automatically fail and you will see a blinking "FAIL" 
--message.  You are on your own to complete the board.
--
--Press P2 button to toggle between the currently available pattern sets.
--    
--PACSTRATS set:
--    Use only three patterns to clear boards 1 through 255 and get to the kill screen!
--    Pattern 1 is used on boards 1 through 4
--    Pattern 2 is used on boards 5 through 20
--    Pattern 3 is used on boards 21 through 255
--    All three patterns clear the entire board and get both prizes.
--	
--	  More information about following these patterns in the video at:
--	  https://www.youtube.com/watch?v=wKQy8LTTzC4
--    
--KILLERCLOWN set:
--    Uses 5 patterns but some of them are very similar so should be easier to learn.
--    These patterns are robust until near to the end of each board.  You may need to
--    freestyle to tidy up some remaining pellets on your own.
--    Pattern 1 is for board 1 only.  It's freestyle near the end if you prefer.
--    Pattern 2 is for boards 2 through 4.  It's a slight variation from pattern 1.
--    Pattern 3 if for boards 5 through 16.
--    Pattern 4 is for boards 17, 19 and 20.  You'll need to freestyle near the end.
--    Pattern 5 is for boards 21 through 255
--	
--	  More information about Killerclown's patterns is to be found at
--    https://www.mameworld.info/net/pacman/patterns.html
--
--PERFECT_NRC set:
--    An advanced pattern set for attaining the Perfect Pacman score by NR Chapman
--    There are many patterns.
--
--    The archive web information can be found at
--    https://web.archive.org/web/20061103090947/http://nrchapman.com/pacman/
--
--Minimum start up arguments:
--    mame pacman -plugin pactrainer
--
--Compatible with all MAME versions from at least 0.196
--Works with "pacman" and "puckman" roms only.
-----------------------------------------------------------------------------------------
local exports = {
	name = "pactrainer",
	version = "0.7.0",
	description = "Pac-Man Pattern Trainer with Ghost Pac-Man, Level Replay, Step Rewind and Turn Cues",
	license = "GNU GPLv3",
	author = { name = "Jon Wilson (10yard)" } }

local pactrainer = exports
local replay_module = require("pactrainer.replay")
local step_rewind_module = require("pactrainer.step_rewind")
local run_timeline_module = require("pactrainer.run_timeline")
local tracker_history_module = require("pactrainer.tracker_history")
local track_panel_module = require("pactrainer.track_panel")
local run_log_module = require("pactrainer.run_log")
local level_jump_module = require("pactrainer.level_jump")

function pactrainer.startplugin()
	local GREEN, YELLOW, RED = 0xff00ff00, 0xffffff00, 0xffff0000
	local GHOST_LINE, GHOST_FILL = 0xd0ffffff, 0x60ffff00
	local TIMING_GOOD, TIMING_BAD, TIMING_OFF = 0xff00ff00, 0xffff3030, 0xff909090
	local FRAMES_PER_SECOND = 60.606
	local SETS = {"pacstrats", "killerclown", "perfect_nrc"}
	local LAG_PIXELS_DEFAULT = 5
	local LEVEL_REPLAY_FILENAME = "pactrainer_level_start.sta"
	local TRACKER_HISTORY_CAPACITY = 3600
	local STEP_REWIND_INTERVAL = 30   -- capture a rewind point every half second
	local STEP_REWIND_CAPACITY = 40   -- keep 20 seconds of rewind points (~0.8 MB each)
	local STEP_REWIND_MIN_AGE = 15    -- each step lands at least a quarter second back
	local RUN_LOG_MAX_AGE = 24 * 60 * 60   -- run logs are deleted a day after they were written
	local LEVEL_JUMP_DELAY = 90            -- frames after the last J press before the chosen level loads
	local SLOW_RATE = 0.5                  -- emulation speed for a slow-motion replay (S)

	local mac, cpu, mem, scr
	local plugin_path
	local replay_controller = replay_module.new()
	local tracker_history = tracker_history_module.new(TRACKER_HISTORY_CAPACITY)
	local replay_hotkey
	local replay_filename
	local step_rewinder = step_rewind_module.new({
		interval = STEP_REWIND_INTERVAL,
		capacity = STEP_REWIND_CAPACITY,
		min_age = STEP_REWIND_MIN_AGE })
	local step_rewind_hotkey
	local direction_inputs, direction_was_pressed = {}, false   -- {name = "UP", seq = <input seq>}
	local ghost_hotkey, ghost_key_was_pressed = nil, false
	local ghost_enabled = false
	local track_hotkey, track_key_was_pressed = nil, false
	local track_panel = track_panel_module.new()
	local track_at      -- last elapsed frame the player was located on the recorded run
	local timing        -- frames late (+) or early (-) against the recorded run this frame, nil off the line
	local worst_timing  -- largest |timing| this life: the pattern only holds while it stays within a frame
	local run_log, run_log_dir, run_state_file   -- per-attempt logs in <plugin>/runs (see run_log.lua)
	local run_state_pending   -- path to save the level start to on the next frame
	local plugin_absolute     -- plugin_path made absolute (MAME saves/loads relative paths in its state folder)
	local level_jumper, jump_hotkey, level_states = nil, nil, {}   -- level select (J), level_states[n] = path
	local slow_hotkey, speed = nil, 1.0     -- S: replay the level in slow motion; speed is the current rate
	local path_hotkey, path_key_was_pressed = nil, false
	local path_enabled = true               -- H hides or shows the path guide
	local ghost_anchor  -- frame number when Pac-Man first moved this level
	local timelines = {}
	local step_rewind_supported = true
	local step_rewind_pause_pending, step_rewind_paused = false, false
	local step_rewind_pending_load
	local previous_mode
	local patx, paty, pacx, pacy, oldpacx, oldpacy, lagx, lagy
	local mode, level, patid, patgroup, state, pills, oldstate, folder
	local seq, switch = 0, 0
	local pattern, group, info = {}, {}, {}
	local loaded, valid, failed, adjusted, lagging, ignore, freestyle, perfect = false, false, false, false, false, false, false, false
	local lag_pixels = LAG_PIXELS_DEFAULT
	
	info["pacstrats"] = "Uses only 3 patterns to clear boards 1 through 255."
	info["killerclown"] = "Uses 5 similar patterns that should be easier to learn."
	info["perfect_nrc"] = "An advanced pattern set for attaining a perfect score."
	
	function get_next(table, id)
		local found = false
		nextid = "pacstrats" -- default
		for k, v in ipairs(table) do
			if found then
				nextid = v
				break
			end
			if v == id then found = true end
		end		
		return nextid
	end
	
	function pactrainer_initialize()
		replay_controller:reset()
		tracker_history:clear()
		step_rewinder:clear()
		step_rewind_pause_pending, step_rewind_paused = false, false
		step_rewind_pending_load = nil
		previous_mode = nil
		if type(manager.machine) == "userdata" then
			mac = manager.machine
			plugin_path = manager.plugins["pactrainer"].directory
		else
			mac = manager:machine()
			plugin_path = manager:options().entries["pluginspath"]:value().."/pactrainer"
		end	
		if mac then
			if emu.romname() == "pacman" or emu.romname() == "puckman" then
				cpu = mac.devices[":maincpu"]
				mem = cpu.spaces["program"]
				scr = mac.screens[":screen"]
				replay_hotkey = mac.input:seq_from_tokens("KEYCODE_R NOT KEYCODE_LSHIFT NOT KEYCODE_RSHIFT NOT KEYCODE_LALT NOT KEYCODE_RALT NOT KEYCODE_LCONTROL NOT KEYCODE_RCONTROL")
				replay_filename = string.format("%s_%s", emu.romname(), LEVEL_REPLAY_FILENAME)
				direction_inputs = {}
				for _, name in ipairs({"Up", "Down", "Left", "Right"}) do
					local ok, seq = pcall(function() return mac.ioport.ports[":IN0"].fields["P1 " .. name]:input_seq("standard") end)
					if ok and seq then
						direction_inputs[#direction_inputs + 1] = {name = string.upper(name), seq = seq}
					end
				end
				track_hotkey = mac.input:seq_from_tokens("KEYCODE_K NOT KEYCODE_LSHIFT NOT KEYCODE_RSHIFT NOT KEYCODE_LALT NOT KEYCODE_RALT NOT KEYCODE_LCONTROL NOT KEYCODE_RCONTROL")
				ghost_hotkey = mac.input:seq_from_tokens("KEYCODE_G NOT KEYCODE_LSHIFT NOT KEYCODE_RSHIFT NOT KEYCODE_LALT NOT KEYCODE_RALT NOT KEYCODE_LCONTROL NOT KEYCODE_RCONTROL")
				step_rewind_hotkey = mac.input:seq_from_tokens("KEYCODE_B NOT KEYCODE_LSHIFT NOT KEYCODE_RSHIFT NOT KEYCODE_LALT NOT KEYCODE_RALT NOT KEYCODE_LCONTROL NOT KEYCODE_RCONTROL")
				if not plugin_path then
					plugin_path = "plugins/pactrainer"
				end
				slow_hotkey = mac.input:seq_from_tokens("KEYCODE_S NOT KEYCODE_LSHIFT NOT KEYCODE_RSHIFT NOT KEYCODE_LALT NOT KEYCODE_RALT NOT KEYCODE_LCONTROL NOT KEYCODE_RCONTROL")
				path_hotkey = mac.input:seq_from_tokens("KEYCODE_H NOT KEYCODE_LSHIFT NOT KEYCODE_RSHIFT NOT KEYCODE_LALT NOT KEYCODE_RALT NOT KEYCODE_LCONTROL NOT KEYCODE_RCONTROL")
				jump_hotkey = mac.input:seq_from_tokens("KEYCODE_J NOT KEYCODE_LSHIFT NOT KEYCODE_RSHIFT NOT KEYCODE_LALT NOT KEYCODE_RALT NOT KEYCODE_LCONTROL NOT KEYCODE_RCONTROL")
				run_log_setup()
				level_jump_setup()
			--Suppress the error print as we may enable the plugin universally
			--else
			--	print("The Pac-Man trainer works only with 'pacman' and 'puckman' roms.")
			end
		end
	end
	
	-- Run logs live in <plugin>/runs.  MAME saves states relative to its own state
	-- folder unless given an absolute path, so the folder is made absolute.
	function plugin_directory()
		if not plugin_absolute then
			if plugin_path:match("^/") or plugin_path:match("^%a:") then
				plugin_absolute = plugin_path
			else
				local pwd = io.popen("pwd")
				local cwd = pwd and pwd:read("*l")
				if pwd then pwd:close() end
				plugin_absolute = cwd and (cwd .. "/" .. plugin_path)
			end
		end
		return plugin_absolute
	end

	-- Level select (J): genuine level start states in <plugin>/levels, made by playing up
	-- through every level so each has its real difficulty.
	function level_jump_setup()
		if level_jumper or not plugin_directory() then
			return
		end
		local available = {}
		for l = 1, 256 do
			local path = string.format("%s/levels/level_%02d.sta", plugin_directory(), l)
			local fh = io.open(path, "rb")
			if fh then
				fh:close()
				level_states[l] = path
				available[#available + 1] = l
			end
		end
		level_jumper = level_jump_module.new(available, LEVEL_JUMP_DELAY)
	end

	function run_log_setup()
		if run_log or not plugin_directory() then
			return
		end
		local dir = plugin_directory() .. "/runs"
		local probe = io.open(dir .. "/index.txt", "a")
		if not probe then
			os.execute('mkdir -p "' .. dir .. '"')
			probe = io.open(dir .. "/index.txt", "a")
		end
		if not probe then
			print("Pac-Man trainer: can't write run logs to " .. dir)
			return
		end
		probe:close()
		run_log_dir = dir
		run_log = run_log_module.new({dir = dir, max_age = RUN_LOG_MAX_AGE})
		run_log:purge()
	end

	-- The joystick as the game reads it (active low), whatever device drives it.
	local function held_directions()
		local held = ""
		local port = mac.ioport.ports[":IN0"]
		local value = port and port:read()
		for _, name in ipairs({"Up", "Down", "Left", "Right"}) do
			local field = port and port.fields["P1 " .. name]
			if field and value & field.mask == 0 then
				held = held .. string.sub(name, 1, 1)
			end
		end
		return held == "" and "-" or held
	end

	-- Start logging a level attempt.  `fresh` saves the level start as a state file too.
	local function run_log_begin(fresh)
		if not run_log then
			return
		end
		local base = run_log:name(level)
		if fresh then
			-- MAME keeps only the last save requested in a frame, and this frame's is the
			-- R replay point, so the log's copy is saved on the next frame
			run_state_file = base .. ".sta"
			run_state_pending = run_log_dir .. "/" .. run_state_file
			run_log:track(run_state_file)
		end
		run_log:start(base, {
			string.format("level %d, %s pattern %d (%d_%d.dat)", level, folder, patgroup or 0, patid or 0, patgroup or 0),
			(fresh and "level start" or "replay of the level start") .. (speed < 1 and string.format(", slow motion at %d%%", speed * 100) or ""),
			"start state: " .. (run_state_file or "none") .. " (saved one frame after the level start)",
			"timing: + late, - early, '-' off the recorded line; held: directions pressed (U D L R)"})
	end

	local function run_log_frame(elapsed)
		if not (run_log and run_log:active()) then
			return
		end
		local r = function(address) return mem:read_u8(address) end
		run_log:frame({
			scr:frame_number(), elapsed or "-", level, state, pills, pacx, pacy,
			r(0x4d01), r(0x4d00), r(0x4d03), r(0x4d02), r(0x4d05), r(0x4d04), r(0x4d07), r(0x4d06),
			held_directions(), timing or "-"})
	end

	function pactrainer_patterns()
		local content, file, prev_line
				
		-- look for the active pattern folder
		if not folder then
			file = io.open(plugin_path.."/patterns/active.dat", "r")
			if file then
				folder = file:read("*all")
				file:close()
			end
		end
		if not folder or #folder <= 2 then
			folder = get_next(SETS)
		end
														
		-- Each level can have a pattern but we want as few patterns as possible to help with learning
		-- If a pattern is not found then the previous level patterns is used.  This allows patterns to be grouped.
		-- Typically there will only be a few patterns like 1,2,3,4 are similar,  5-20 are all the same,  21+ are all the same		
		pattern = {}
		group = {}
		timelines = {}
		for l=1, 256 do
			for g=1, 21 do
				file = io.open(plugin_path.."/patterns/"..folder.."/"..tostring(l).."_"..tostring(g)..".dat", "r")
				if file then
					valid = true
					-- store the starting level and group associated with the level
					group[l] = {l, g}

					local _i = 0
					local timeline = run_timeline_module.new()
					timelines[l] = timeline
					for line in file:lines() do 
						timeline:add(line)
						if line ~= prev_line then
							pattern[_i + (l * 100000)] = line
							_i = _i + 1
							prev_line = line
						end
					end				
					file:close()
					break
				end
			end
			if group[l] == nil then 
				group[l] = group[l - 1]  -- use previous pattern for this level
			end
		end
		perfect = string.find(folder, "perfect") ~= nil
		lag_pixels = LAG_PIXELS_DEFAULT + (perfect and 1 or 0)
		loaded = true				
	end
	
	function pattern_toggle()
		-- Check for pattern change when P2 key press is detected
		if mode == 1 then
			if info[folder] then
				mac:popmessage(string.upper(folder).." patterns:\n"..info[folder].."\n(Push P2 to toggle)")		
			else
				mac:popmessage(string.upper(folder).." patterns\n(Push P2 to toggle)")		
			end
		end
		if scr:frame_number() > switch + 30 and string.sub(integer_to_binary(mem:read_u8(0x5040)), 2, 2) == "0" then
			folder = get_next(SETS, folder)
			pactrainer_patterns()
			if not(mode == 1 and state == 0) then
				mac:popmessage(string.upper(folder).." patterns will be active at next level start.")
			end
			switch = scr:frame_number()
			
			-- save as default
			file = io.open(plugin_path.."/patterns/active.dat", "w")
			if file then
				file:write(folder)
				file:close()
			end
		end
	end
	
	function reset()
		seq = 0
		ghost_anchor = nil
		track_at = nil
		timing, worst_timing = nil, nil
		failed, lagging, ignore, freestyle = false, false, false, false
	end

	function record_tracker_state()
		tracker_history:record(scr:frame_number(), {
			seq = seq,
			failed = failed,
			lagging = lagging,
			ignore = ignore,
			freestyle = freestyle,
			adjusted = adjusted,
			oldpacx = oldpacx,
			oldpacy = oldpacy,
			oldstate = oldstate,
			lagx = lagx,
			lagy = lagy,
			ghost_anchor = ghost_anchor,
			worst_timing = worst_timing,
			folder = folder,
			switch = switch
		})
	end

	function restore_tracker_state()
		local saved = tracker_history:restore(scr:frame_number())
		if not saved then
			reset()
			oldstate = nil
			oldpacx = nil
			oldpacy = nil
			return
		end

		if saved.folder ~= folder then
			folder = saved.folder
			pactrainer_patterns()
		end
		seq = saved.seq
		failed = saved.failed
		lagging = saved.lagging
		ignore = saved.ignore
		freestyle = saved.freestyle
		adjusted = saved.adjusted
		oldpacx = saved.oldpacx
		oldpacy = saved.oldpacy
		oldstate = saved.oldstate
		lagx = saved.lagx
		lagy = saved.lagy
		ghost_anchor = saved.ghost_anchor
		worst_timing = saved.worst_timing
		switch = saved.switch
	end

	function ghost_toggle()
		local pressed = ghost_hotkey ~= nil and mac.input:seq_pressed(ghost_hotkey)
		if pressed and not ghost_key_was_pressed then
			ghost_enabled = not ghost_enabled
			mac:popmessage(ghost_enabled and "Ghost Pac-Man on: follow the recorded run's timing. (G)" or "Ghost Pac-Man off. (G)")
		end
		ghost_key_was_pressed = pressed
	end

	function path_toggle()
		local pressed = path_hotkey ~= nil and mac.input:seq_pressed(path_hotkey)
		if pressed and not path_key_was_pressed then
			path_enabled = not path_enabled
			mac:popmessage(path_enabled and "Path guide on. (H)" or "Path guide off. (H)")
		end
		path_key_was_pressed = pressed
	end

	-- Emulation speed as a fraction of normal (1.0).  Older MAME versions may not allow it.
	local function set_speed(rate)
		if pcall(function() mac.video.throttle_rate = rate end) then
			speed = rate
			return true
		end
		return false
	end

	function track_toggle()
		local pressed = track_hotkey ~= nil and mac.input:seq_pressed(track_hotkey)
		if pressed and not track_key_was_pressed then
			if not track_panel:toggle(mac.render) then
				mac:popmessage("Key track needs artwork/pacman/default.lay in the MAME folder. (K)")
			end
		end
		track_key_was_pressed = pressed
	end

	function update_ghost_anchor()
		-- the recording's clock starts on the first frame Pac-Man moves away from the start
		local timeline = timelines[patid]
		local start = timeline and timeline:start()
		local from_start = start and math.abs(pacx - start.x) + math.abs(pacy - start.y)
		if not ghost_anchor and from_start and from_start > 0 and from_start <= 3 then
			ghost_anchor = scr:frame_number()
		end
	end

	-- Drawing.  Everything below runs every frame, paused or not, from the state the
	-- game logic left behind, so the overlay stays up while the game is paused.

	local function draw_path()
		local first_dot = true
		local color = freestyle and YELLOW or lagging and RED or GREEN
		for _f = seq + 80, seq, -1 do
			local data = pattern[(patid * 100000) + _f]
			local y, x = data and tonumber(string.sub(data, 1, 3)), data and tonumber(string.sub(data, 4, 6))
			if y and x and (seq - _f) % 5 == 0 then
				scr:draw_box(y + 15, x - 15, y + 16, x - 16, color, color)
				if first_dot then
					scr:draw_box(y + 14, x - 14, y + 17, x - 17, color, color)
					first_dot = false
				end
			end
		end
	end

	local function draw_ghost(timeline, elapsed)
		local point = timeline:position(elapsed)
		if point then
			local cx, cy = point.y + 15.5, point.x - 15.5
			scr:draw_box(cx - 6.5, cy - 6.5, cx + 6.5, cy + 6.5, GHOST_LINE, GHOST_FILL)
		end
	end

	-- Frames early or late against the recorded run, top-right: + is late, - is early.
	-- Green within a frame (1 pixel off reads 0 and 1 by turns), red beyond, grey "--" off the recorded line.  Only used
	-- when the side panel (which has its own readout) is hidden.
	local function draw_timing(elapsed, at)
		local text, color
		if not elapsed then
			return
		elseif not at then
			text, color = "--", TIMING_OFF
		else
			local frames = elapsed - at
			text = string.format("%+df %+.1fms", frames, frames * 1000 / FRAMES_PER_SECOND)
			color = math.abs(frames) <= 1 and TIMING_GOOD or TIMING_BAD
		end
		mac.render.ui_container:draw_text("right", 0, text, color, 0xff000000)
	end

	-- What the side panel shows this frame: timing, upcoming turns and the keys.
	local function track_contents(timeline, elapsed, at)
		local contents = track_panel_module.empty()
		for _, input in ipairs(direction_inputs) do
			contents.pressing[input.name] = mac.input:seq_pressed(input.seq)
		end
		if not timeline then
			return contents
		end
		contents.timing = at and elapsed - at
		track_at = at or track_at       -- off the line: hold the track where it was
		if track_at then
			contents.held = timeline:held(track_at)
			for _, turn in ipairs(timeline:turns(track_at - track_panel_module.TRAIL, track_at + track_panel_module.LOOKAHEAD)) do
				contents.turns[#contents.turns + 1] = {in_frames = turn.at - track_at, direction = turn.direction}
			end
		end
		return contents
	end

	function draw_overlay()
		if not (mem and loaded) then
			return
		end
		track_panel:attach(mac.render)
		local playing = mode == 3 and state == 3 and not failed and patid
		local timeline = playing and timelines[patid]
		local elapsed = timeline and ghost_anchor and scr:frame_number() - ghost_anchor
		local at = elapsed and timeline:locate(pacx, pacy, elapsed)
		track_panel:show(track_contents(timeline, elapsed, at))
		if not playing then
			return
		end
		if path_enabled then
			draw_path()
		end
		if timeline and ghost_enabled then
			draw_ghost(timeline, elapsed)
		end
		if not track_panel:visible(mac.render) then
			draw_timing(elapsed, at)
		end
	end

	function write_bytes(address, b1, b2, b3, b4, b5)
		--write 5 bytes to video memory at starting address
		--horizontal text if offset by -0x20, vertical by 0x01
		if loaded then
			for k, v in ipairs({b1, b2, b3, b4, b5}) do
				if v then
					mem:write_u8(address - ((k - 1) * 0x20), v)
				end
			end
		end
	end
	
	function integer_to_binary(x)
		local ret = ""
		while x~=1 and x~=0 do
			ret = tostring(x%2) .. ret
			x=math.modf(x/2)
		end
		return string.format("%08d", tostring(x)..ret)
    end
	
	function display_status()
		if loaded then
			local _sub = string.sub
			local _lev = string.format("%03d", level)
			local _grp = string.format("%02d", patgroup)
			local _lag, _s3, _s4, _s5

			--level info
			write_bytes(0x43ac, 0x4c, 0x25, tonumber(_sub(_lev, 1, 1)) + 0x30, tonumber(_sub(_lev, 2, 2)) + 0x30, tonumber(_sub(_lev, 3, 3)) + 0x30)
			--pattern info
			write_bytes(0x43b2, 0x50, 0x25, tonumber(_sub(_grp, 1, 1)) + 0x30, tonumber(_sub(_grp, 2, 2)) + 0x30, 0x40)	
			--status info
			if mem:read_u8(0x40cc) ~= 0x53 then
				write_bytes(0x40cc, 0x53, 0x25, 0x41, 0x43, 0x45)
			end
			if lagx or lagy or failed or worst_timing then
				if lagging or failed then
					_s3, _s4, _s5 = 0x42, 0x41, 0x44
				elseif worst_timing then
					-- graded on the worst timing this life: ACE within a frame, OK at 2, BAD beyond.
					-- 1 pixel off the recording reads 0 and 1 frame by turns, so 1 counts as on time.
					if worst_timing <= 1 then
						_s3, _s4, _s5 = 0x41, 0x43, 0x45
					elseif worst_timing == 2 then
						_s3, _s4, _s5 = 0x4f, 0x4b, 0x40
					else
						_s3, _s4, _s5 = 0x42, 0x41, 0x44
					end
				else
					if lagx > lagy then _lag = lagx else _lag = lagy end
					if _lag <= 1 then
						_s3, _s4, _s5 = 0x41, 0x43, 0x45
					else
						_s3, _s4, _s5 = 0x4f, 0x4b, 0x40
					end
				end
				if scr:frame_number() % 30 == 0 then
					write_bytes(0x40cc, 0x53, 0x25, _s3, _s4, _s5)
				end
			end
			-- freestyle time or failed (flash on fail)
			if freestyle then
				write_bytes(0x40cc, 0x53, 0x25, 0x46, 0x3a, 0x53)
				write_bytes(0x40b2, 0x46, 0x52, 0x45, 0x45)
			elseif failed then
				if scr:frame_number() % 40 < 20 then
					write_bytes(0x40b2, 0x46, 0x41, 0x49, 0x4c)
				else
					write_bytes(0x40b2, 0x40, 0x40, 0x40, 0x40)
				end
			end			
		end
	end
	
	function step_rewind_update()
		-- Runs every frame, paused or not, so the rewind key also works while paused.
		if not (mem and loaded and step_rewind_supported and step_rewind_hotkey) then
			return false
		end
		local running = not mac.paused
		if step_rewind_pending_load and running then
			-- Loading a state while paused hangs MAME, so a rewind requested while paused
			-- unpauses first and loads here, on the next running frame.
			local data = step_rewind_pending_load
			step_rewind_pending_load = nil
			mac:buffer_load(data)
			step_rewind_pause_pending = true
			return true
		end
		local current_mode = mem:read_u8(0x4e00)
		if current_mode == 3 and previous_mode == 2 then
			-- a new game has started: forget the previous game's rewind points
			step_rewinder:clear()
		end
		previous_mode = current_mode

		if step_rewind_pause_pending and running then
			-- the rewound frame has been emulated and drawn; hold it so the player can get ready
			step_rewind_pause_pending = false
			step_rewind_paused = true
			emu.pause()
			read_game()   -- the main loop skips paused frames, so read the frame being held
		elseif not mac.paused then
			step_rewind_paused = false
		end

		-- While held after a rewind, a fresh direction press resumes play (with that direction held).
		local direction_pressed = false
		for _, input in ipairs(direction_inputs) do
			if mac.input:seq_pressed(input.seq) then
				direction_pressed = true
				break
			end
		end
		if step_rewind_paused and mac.paused and direction_pressed and not direction_was_pressed then
			step_rewind_paused = false
			emu.unpause()
			mac:popmessage()
		end
		direction_was_pressed = direction_pressed

		local action, data, seconds = step_rewinder:update(
			current_mode == 3,
			running,
			mac.input:seq_pressed(step_rewind_hotkey))
		if action == "capture" then
			local ok, state = pcall(function() return mac:buffer_save() end)
			if ok and type(state) == "string" then
				step_rewinder:store(state)
			else
				step_rewind_supported = false
				print("Pac-Man trainer: step rewind is not supported by this MAME version.")
			end
		elseif action == "rewind" then
			-- loading is immediate; the post-load notifier restores the trainer's progress
			step_rewind_paused = false
			if mac.paused then
				step_rewind_pending_load = data
				emu.unpause()
			else
				mac:buffer_load(data)
				step_rewind_pause_pending = true
			end
			mac:popmessage(string.format("Rewound %.1fs. B: back further. Press a direction to play.", seconds))
			return true
		elseif action == "empty" then
			mac:popmessage("No earlier rewind point recorded.")
		end
		return false
	end

	-- The game's state as the trainer sees it.  Also read straight after a state load,
	-- because a rewind holds the game paused and the overlay must not show the old frame.
	function read_game()
		mode = mem:read_u8(0x4e00)
		state = mem:read_u8(0x4e04)
		pacx = mem:read_u8(0x4d09)
		pacy = mem:read_u8(0x4d08)
		level = mem:read_u8(0x4e13) + 1
		pills = mem:read_u8(0x4e0e)
	end

	function pactrainer_main()
		if step_rewind_update() then
			return
		end
		if mem and not mac.paused then									
			if not loaded then
				if  scr:frame_number() > 300 then
					-- Load patterns after pacman has fully booted
					pactrainer_patterns()
					if not valid then
						print("Patterns are not found")
						mac:exit()
					end
				end
			else				
				read_game()
				if run_state_pending then
					mac:save(run_state_pending)
					run_state_pending = nil
				end

				-- R replays the level start at full speed, S replays it in slow motion
				local slow_pressed = slow_hotkey ~= nil and mac.input:seq_pressed(slow_hotkey)
				local replay_action = replay_controller:update(
					mode,
					state,
					level,
					pills,
					(replay_hotkey and mac.input:seq_pressed(replay_hotkey)) or slow_pressed)
				if replay_action == "save" then
					mac:save(replay_filename)
					mac:popmessage(string.format("Level %03d replay point saved. Press R to replay.", level))
					patid, patgroup = group[level][1], group[level][2]
					run_log_begin(true)
				elseif replay_action == "load" then
					if slow_pressed and set_speed(SLOW_RATE) then
						mac:popmessage(string.format("Replaying Level %03d in slow motion (%d%%). R: full speed.", level, SLOW_RATE * 100))
					else
						set_speed(1.0)
						mac:popmessage(string.format("Replaying Level %03d.", level))
					end
					step_rewinder:clear()
					mac:load(replay_filename)
					run_log_begin(false)
					return
				elseif replay_action == "unavailable" then
					mac:popmessage("Level replay is available after the level start is captured.")
				end

				local jump_action, jump_level
				if level_jumper then
					jump_action, jump_level = level_jumper:update(
						jump_hotkey ~= nil and mac.input:seq_pressed(jump_hotkey), mode == 3 and level or 0)
				end
				if jump_action == "choose" then
					mac:popmessage(string.format("Jump to level %d.  J: next level.", jump_level))
				elseif jump_action == "load" then
					-- a fresh start: rewind points, trainer history and the R replay point belong to the old game
					mac:popmessage(string.format("Level %d.", jump_level))
					set_speed(1.0)
					step_rewinder:clear()
					tracker_history:clear()
					replay_controller:reset()
					if run_log then run_log:stop() end
					mac:load(level_states[jump_level])
					return
				end

				pattern_toggle()	
				ghost_toggle()
				path_toggle()
				track_toggle()
									
				if mode == 3 then
					patid, patgroup = group[level][1], group[level][2]
					
					if (state == 3 and oldstate ~= 3) or state == 36 then
						reset()
					end

					if state == 3 then
						if seq == 0 and pills > 0 then
							failed = true
							seq = 99999
						end
					end

					if not failed then
						adjusted = false
						
						data = pattern[(patid * 100000) + seq]
						
						--Debugging---------
						--print(data)
						--ignore = true
						--print(pacy, pacx)
						--------------------
						
						-- Perfect pattern folders should include the term perfect
						-- We won't adjust the path as all ghosts are intended to be eaten
						if perfect then
							ignore = true
						end						
						
						if not (state > 12 and state < 36) then
						
							if data == "------" then
								-- Ignore lagging behind when turning back on self
								ignore = true
								data = nil
							elseif data == "++++++" then
								-- Reactivate lagging
								ignore = false
								data = nil
							elseif data == "######" then
								-- For partial patterns, turn the path yellow to indicate freestyle to complete the board													
								freestyle = true
								data = nil
							elseif data and #data > 6 and string.sub(data, 1, 6) == "REMARK" then
								-- Display an instruction to assist at current pattern position
								mac:popmessage(string.sub(data, 8, #data))
								data = nil
							end
							
							for _f = seq + 80, seq, -1 do
								local data = pattern[(patid * 100000) + _f]																					
								if data then
									paty, patx = tonumber(string.sub(data, 1, 3)), tonumber(string.sub(data, 4, 6))
									if paty and patx then
										if not ignore and state == 3 and patx == pacx and paty == pacy and _f - seq > 0 then
											-- Pacman has speeded ahead of pattern (by eating a ghost).  Make an adjustment.
											seq = seq + (_f - seq)
											adjusted = true
										end
									end
								end
							end
						
							if state == 3 and (pacx ~= oldpacx or pacy ~= oldpacy) then
								seq = seq + 1
							end
						
							if state == 3 and paty and patx then
								if state == 3 and (not adjusted and not ignore) or perfect then									
									-- Are we behind the pattern?
									lagx = math.abs(patx - pacx)
									lagy = math.abs(paty - pacy)
									if (lagx >= lag_pixels and lagx < 100) or lagy >= lag_pixels then
										lagging = true
									end
								end
							end
						
							oldpacx, oldpacy = pacx, pacy
						end
					end
		
					display_status()
					local elapsed
					if state == 3 and not failed then
						update_ghost_anchor()
						local timeline = timelines[patid]
						elapsed = timeline and ghost_anchor and scr:frame_number() - ghost_anchor
						local at = elapsed and timeline:locate(pacx, pacy, elapsed)
						timing = at and elapsed - at
						if timing then
							worst_timing = math.max(worst_timing or 0, math.abs(timing))
						end
					else
						timing = nil
					end
					if run_log and run_log:active() then
						if oldstate == 3 and state ~= 3 then
							run_log:event(string.format("%s at frame %d", pills >= 244 and "level cleared" or "died", scr:frame_number()))
							if pills >= 244 then run_log:stop() end
						end
						run_log_frame(elapsed)
					end
				else
					if run_log and run_log:active() then
						run_log:event("game over at frame " .. scr:frame_number())
						run_log:stop()
					end
					reset()
				end
				oldstate = state
				record_tracker_state()
			end
		end
		draw_overlay()
	end

	if emu.app_version() >= "0.256" then	
		pactrainer_postload = emu.add_machine_post_load_notifier(function()
			if scr then
				restore_tracker_state()
				read_game()
				track_at = nil
				if run_log and run_log:active() then
					run_log:event(string.format("state loaded (rewind or replay): now at frame %d", scr:frame_number()))
				end
			else
				reset()
			end
		end)
		pactrainer_initialize = emu.add_machine_reset_notifier(pactrainer_initialize)
	else
		emu.register_start(function() reset() end)
		emu.register_prestart(function() pactrainer_initialize() end)		
	end
		
	emu.register_frame_done(function() pactrainer_main() end)
	
end
return exports