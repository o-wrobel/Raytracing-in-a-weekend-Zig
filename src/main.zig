const std = @import("std");
const rt = @import("ray_tracing");

const Args = struct { // Add file format parsing
	output_filename: []const u8,
	render_config: rt.RenderArgs,
	world_filename: ?[]const u8
};

fn parseArgs(args: std.process.Args, allocator: std.mem.Allocator) !Args {
	var iterator = try args.iterateAllocator(allocator);
	defer iterator.deinit();
	_ = iterator.next();

	const filename = iterator.next() orelse return error.MissingFilename;

	var values: [4]u32 = undefined;
	for (&values) |*value| {
		const arg = iterator.next() orelse
			return error.InvalidArgument;
			value.* = try std.fmt.parseUnsigned(u32, arg, 10);
	}
	const config: rt.RenderArgs = .{
		.image_width = values[0],
		.image_height = values[1],
		.reflection_depth = values[2],
		.samples_per_pixel = values[3]
	};

	var world_filename: ?[]const u8 = null;
	while (iterator.next()) |arg| {
		if (std.mem.eql(u8, arg, "-w")) {
			world_filename = iterator.next() orelse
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

pub fn main(init: std.process.Init) !void {
	var debug_allocator = std.heap.DebugAllocator(.{}).init;
	defer _ = debug_allocator.deinit();
	const allocator = debug_allocator.allocator();

	const args = try parseArgs(init.minimal.args, allocator);
	const output_filename = args.output_filename;
	const scene_filename = args.world_filename orelse "example_scene.json";

	const config = args.render_config;

	var scene: rt.Scene = try .loadFromFile(scene_filename, init.io, allocator);
	defer scene.deinit(allocator);

	try rt.renderToFile(
		output_filename,
		&scene,
		.{
			.format = .bmp,
			.render_config = config
		},
		init.io,
		allocator
	);

}
