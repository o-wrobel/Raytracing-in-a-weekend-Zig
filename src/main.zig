const std = @import("std");
const rt = @import("ray_tracing");

pub fn main() !void {
	var debug_alloc = std.heap.DebugAllocator(.{}).init;
	const allocator = debug_alloc.allocator();
	try rt.writeImage("output.png", allocator);
}
