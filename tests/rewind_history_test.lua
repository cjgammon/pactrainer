local script_directory = arg[0]:match("(.*/)") or ""
package.path = script_directory .. "../?.lua;" .. package.path

local history = require("pactrainer.tracker_history").new(4)
for frame = 100, 105 do
	history:record(frame, {seq = frame - 80})
end

local restored = history:restore(102)
assert(restored and restored.seq == 22, "restore tracker state at the rewound frame")
assert(history:restore(105) == nil, "discard tracker history from the abandoned future")

history:record(103, {seq = 99})
assert(history:restore(103).seq == 99, "record the new timeline after rewind")
assert(history:restore(100) == nil, "evict tracker history older than capacity")

history:clear()
assert(history:restore(103) == nil, "clear tracker history on machine reset")

print("rewind tracker history test passed")
