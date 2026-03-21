const std = @import("std");
const rt = @import("ray_tracing");

pub fn main() !void {
	var debug_alloc = std.heap.DebugAllocator(.{}).init;
	const allocator = debug_alloc.allocator();
	const config: rt.Config = .{
		.image_width = 400,
		.image_height = 400
	};
	try rt.writeImage("output.png", allocator, config);
}
