local script_directory = arg[0]:match("(.*/)") or ""
package.path = script_directory .. "../?.lua;" .. package.path

local segments = require("pactrainer.segments")

local function same(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do if a[i] ~= b[i] then return false end end
	return true
end

assert(same(segments.number("3", 3), {0, 0, 0x4f}), "right-aligned, blank cells unlit")
assert(same(segments.number("120", 3), {0x06, 0x5b, 0x3f}), "three digits")
assert(same(segments.number("49.5", 4), {0, 0x66, 0x6f + 0x80, 0x6d}), "the decimal point lights on the digit before it")
assert(same(segments.number("0.0", 4), {0, 0, 0x3f + 0x80, 0x3f}), "zero milliseconds")
assert(same(segments.number("1234", 3), {0x5b, 0x4f, 0x66}), "too many digits keeps the low ones")
assert(segments.sign(3) == 0x3c0, "late is a plus")
assert(segments.sign(-2) == 0x0c0, "early is a minus")
assert(segments.sign(0) == 0, "on time has no sign")

print("segments test passed")
