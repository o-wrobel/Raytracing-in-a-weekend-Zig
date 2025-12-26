const std = @import("std");
const rt = @import("ray_tracing");

pub fn main() !void {
	var debug_allocator = std.heap.DebugAllocator(.{}).init;
	const allocator = debug_allocator.allocator();

	try rt.renderAndWriteTo("output_file.bmp", allocator, 1600, 800, .bmp);
}
