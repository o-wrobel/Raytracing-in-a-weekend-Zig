pub const Scene = @This();

const std = @import("std");
const utils = @import("utils.zig");
pub const World = @import("World.zig");

const Vector3 = utils.Vector3;
const Ray = utils.Ray;
const Sphere = World.Sphere;
const Material = World.Material;

camera: Camera,
world: World,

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

pub const Camera = struct {
	// Config
	center_position: Vector3,
	focus_point: Vector3,
	vertical_fov: f32,
	defocus_angle: f32,
	focus_distance: f32,

	// Camera view basis vectors:
	u: Vector3,
	v: Vector3,
	w: Vector3,

	defocus_disk_u: Vector3,
	defocus_disk_v: Vector3,

	pub const Config = struct {
		look_from: Vector3,
		look_at: Vector3,
		vertical_fov: f32,
		defocus_angle: f32,
		focus_distance: f32,
	};

	pub fn init(config: Config) Camera {
		const focal_length = Vector3.subtract(&config.look_from, &config.look_at).magnitude();

		const v_up: Vector3 = .init(0, 1, 0);
		const w = Vector3.subtract(&config.look_from, &config.look_at).normalized();
		const u = Vector3.cross(&v_up, &w);
		const v = Vector3.cross(&w, &u);

		const defocus_radius = (
			focal_length *
			@tan(std.math.degreesToRadians(config.defocus_angle/2))
		);
		const defocus_disk_u: Vector3 = .scale(&u, defocus_radius);
		const defocus_disk_v: Vector3 = .scale(&v, defocus_radius);

		return .{
			.center_position = config.look_from,
			.focus_point = config.look_at,
			.focus_distance = config.focus_distance,
			.vertical_fov = config.vertical_fov,
			.defocus_angle = config.defocus_angle,

			.u = u,
			.v = v,
			.w = w,
			.defocus_disk_u = defocus_disk_u,
			.defocus_disk_v = defocus_disk_v,
		};
	}

	pub fn getExampleCamera(aspect_ratio: f32) Camera {
		return .init(
			.{
				.look_from = .init(-1.7, 1, 0.5),
				.look_at = .init(0.7, 0, -1.8),
				.vertical_fov = 60,
				.defocus_angle = 1,
				.focus_distance = 3
			},
			aspect_ratio
		);
	}

	// TODO: handle errors
	pub fn getFromJson(json_config: Json) !Camera {
		const config: Camera.Config = .{
			.look_from = json_config.center_point,
			.defocus_angle = json_config.defocus_angle,
			.focus_distance = json_config.focus_distance.?, //TODO: Remove the ?
			.look_at = json_config.focus_point,
			.vertical_fov = json_config.vertical_fov
		};
		return .init(config);
	}

	pub fn getFocusDistance(self: *const Camera) f32 {
		return Vector3.subtract(&self.center_position, &self.focus_point).magnitude();
	}

	pub fn getDefocusDiskSample(self: *const Camera, random: std.Random) Vector3 { //Change this to point
		//Returns a random point in the camera defocus disk
		const p = utils.randomOnUnitDisk(random);
		return .add(
			&.add(
				&self.center_position,
				&.scale(&self.defocus_disk_u, p.x())
			),
			&.scale(&self.defocus_disk_v, p.y())
		);
	}

	const Json = struct {
		center_point: Vector3 = .init(0, 0, 0),
		focus_point: Vector3 = .init(1, 1, 1),
		focus_distance: ?f32 = null,
		vertical_fov: f32 = 90,
		defocus_angle: f32 = 1
	};
};

const SceneJson = struct {
	camera: Camera.Json,
	materials: []Material.Json,
	bodies: []Sphere.Json
};
