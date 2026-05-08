pub const Scene = @This();

const std = @import("std");
pub const World = @import("World.zig");
pub const Camera = @import("Camera.zig");

const Vector3 = @import("simplevectors").Vector3;

camera: Camera,
world: World,
background_color1: Vector3 = .init(1, 1, 1),
background_color2: Vector3 = .init(0.3, 0.5, 1),

pub fn init(world: World, camera: Camera) Scene {
	return .{
		.world = world,
		.camera = camera
	};
}

pub fn deinit(self: *Scene, allocator: std.mem.Allocator) void {
	self.world.deinit(allocator);
}

pub fn loadFromFile(filename: []const u8, io: std.Io, allocator: std.mem.Allocator) !Scene {
	const content = try std.Io.Dir.cwd().readFileAlloc(io, filename, allocator, .unlimited);
	defer allocator.free(content);
	std.log.info("Loading scene - {s}...", .{filename});

	var diag = std.zon.parse.Diagnostics{};
	defer diag.deinit(allocator);

	const sentinel_string = try allocator.dupeSentinel(u8, content, 0);
	defer allocator.free(sentinel_string);

	const zon = std.zon.parse.fromSliceAlloc(Zon, allocator, sentinel_string, &diag, .{}) catch |err| switch (err) {
		error.ParseZon => {
			std.log.err("failed to parse '{s}':", .{filename});
			var errors = diag.iterateErrors();
			while (errors.next()) |parse_err| {
				const loc = parse_err.getLocation(&diag);
				std.log.err("  {d}:{d}: error: {f}", .{
					loc.line + 1,
					loc.column + 1,
					parse_err.fmtMessage(&diag),
				});
				var notes = parse_err.iterateNotes(&diag);
				while (notes.next()) |note| {
					const note_loc = note.getLocation(&diag);
					std.log.err("  {d}:{d}: note: {f}", .{
						note_loc.line + 1,
						note_loc.column + 1,
						note.fmtMessage(&diag),
					});
				}
			}
			return error.ParseZon;
		},
		else => |e| return e,
	};
	std.log.info("Parsed Zon!", .{});

	const scene = Scene{
		.camera = Camera.getFromZon(zon.camera),
		.world = try World.getFromZon(zon.world, allocator),
	};

	for (zon.world.materials) |m| {
		allocator.free(m.name);
	}
	for (zon.world.bodies) |b| {
		allocator.free(b.material);
	}
	allocator.free(zon.world.materials);
	allocator.free(zon.world.bodies);

	std.log.info("Scene loaded successfully!", .{});
	return scene;
}

const Zon = struct {
	background1: struct {f32, f32, f32} = .{1, 1, 1},
	background2: struct {f32, f32, f32} = .{0.3, 0.5, 1},
	camera: Camera.Zon,
	world: World.Zon,
};
