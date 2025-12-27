const std = @import("std");
const rt = @import("ray_tracing");

pub fn main() !void {
	var debug_allocator = std.heap.DebugAllocator(.{}).init;
	const allocator = debug_allocator.allocator();

	const config: rt.RenderConfig = .{
		.image_width = 800,
		.image_height = 450,
		.reflection_depth = 50,
		.samples_per_pixel = 200
	};

	var world = try rt.initWorld(&rt.test_world, allocator);
	defer rt.deinitWorld(&world, allocator);

	try rt.renderToFile("output_image.bmp", allocator, &config, &world, .bmp);
}
