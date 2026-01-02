pub const Scene = @This();

const std = @import("std");
pub const World = @import("World.zig");
pub const Camera = @import("Camera.zig");

const Vector3 = @import("Vector3.zig");
const Ray = @import("Ray.zig");
const Color = Vector3.Color;

const Sphere = World.Sphere;
const Material = World.Material;

camera: Camera,
world: World,
background_color1: Color = .init(1, 1, 1),
background_color2: Color = .init(0.3, 0.5, 1),

pub fn init(world: World, camera: Camera) Scene {
	return .{
		.world = world,
		.camera = camera
	};
}

pub fn deinit(self: *Scene, allocator: std.mem.Allocator) void {
	self.world.deinit(allocator);
}

pub fn loadFromFile(filename: []const u8, allocator: std.mem.Allocator) !Scene {
	const file = try std.fs.cwd().openFile(filename, .{});
	const file_size = (try file.stat()).size;

	std.log.info("Loading scene - {s}...", .{filename});
	const content = try allocator.alloc(u8, file_size);
	defer allocator.free(content);

	var reader = file.reader(content);
	try reader.interface.fill(file_size);

	const parsed = try std.json.parseFromSlice(
		SceneJson,
		allocator,
		content,
		.{}
	);
	defer parsed.deinit();

	const world = try World.init(
		parsed.value.materials,
		parsed.value.bodies,
		allocator);
	const camera = try Camera.getFromJson(parsed.value.camera);

	std.log.info("Scene {s} loaded successfully!", .{filename});
	return .{
		.camera = camera,
		.world = world
	};
}


const SceneJson = struct {
	camera: Camera.Json,
	materials: []Material.Json,
	bodies: []Sphere.Json
};
