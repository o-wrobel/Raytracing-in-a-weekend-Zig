const std = @import("std");
const RayTracer = @import("ray_tracing");

pub fn main() !void {
	var debug_allocator = std.heap.DebugAllocator(.{}).init;
	const allocator = debug_allocator.allocator();

	const config: RayTracer.RenderConfig = .{
		.image_width = 200,
		.image_height = 100,
		.reflection_depth = 50,
		.samples_per_pixel = 200
	};

	var world =  try RayTracer.getTestWorld(allocator);
	defer world.deinit(allocator);

	try RayTracer.setOutputDirectory("output");

	try RayTracer.renderToFile("test.bmp", allocator, &config, &world, .bmp);
}
