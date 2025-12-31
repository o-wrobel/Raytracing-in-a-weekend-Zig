const std = @import("std");
const RayTracer = @import("ray_tracing");

const Args = struct { // Add file format parsing
	output_filename: []const u8,
	render_config: RayTracer.RenderConfig,
	world_filename: ?[]const u8
};

fn parseArgs(allocator: std.mem.Allocator) !Args {
	var args = try std.process.argsWithAllocator(allocator);
	defer args.deinit();

	_ = args.next();

	const filename = args.next() orelse @panic("Invalid filename!");

	var values: [4]u32 = undefined;
	for (&values) |*value| {
		const arg = args.next() orelse
			return error.InvalidArgument;
			value.* = try std.fmt.parseUnsigned(u32, arg, 10);
	}
	const config: RayTracer.RenderConfig = .{
		.image_width = values[0],
		.image_height = values[1],
		.reflection_depth = values[2],
		.samples_per_pixel = values[3]
	};

	var world_filename: ?[]const u8 = null;
	while (args.next()) |arg| {
		if (std.mem.eql(u8, arg, "-w")) {
			world_filename = args.next() orelse
				return error.MissingWorldFilename;
		} else {
			return error.UnknownArgument;
		}
	}

	return .{
		.output_filename = filename,
		.render_config = config,
		.world_filename = world_filename
	};
}

pub fn main() !void {
	var debug_allocator = std.heap.DebugAllocator(.{}).init;
	defer _ = debug_allocator.deinit();
	const allocator = debug_allocator.allocator();

	const args = try parseArgs(allocator);
	const output_filename = args.output_filename;
	const scene_filename = args.world_filename orelse "example_scene.json";

	const config = args.render_config;

	var scene: RayTracer.Scene = try .loadFromFile(scene_filename, allocator);
	defer scene.deinit(allocator);

	try RayTracer.renderToFile(
		output_filename,
		&scene,
		.{
			.format = .bmp,
			.render_config = config
		},
		allocator
	);

}
