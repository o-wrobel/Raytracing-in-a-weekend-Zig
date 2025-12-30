const std = @import("std");
const utils = @import("utils.zig");
const body = @import("body.zig");
const mat = @import("material.zig");

const sqrt = std.math.sqrt;
const getRatio = utils.simplify;

const Vector3 = utils.Vector3;
const Ray = utils.Ray;
const Sphere = body.Sphere;
const World = body.BodyList;
const Material = mat.Material;


// TODO: turn this file into the Scene struct

pub const Camera = struct {
	pub const Config = struct {
		center_position: Vector3,
		focus_point: Vector3,
		vertical_fov: f32,
		defocus_angle: f32,
		focus_distance: ?f32
	};

	// Config
	center_position: Vector3,
	focus_point: Vector3,
	vertical_fov: f32,
	defocus_angle: f32,

	// Camera frame vectors
	viewport_u: Vector3,
	viewport_v: Vector3,

	// Camera view basis vectors:
	u: Vector3,
	v: Vector3,
	w: Vector3,
	defocus_disk_u: Vector3,
	defocus_disk_v: Vector3,

	pub fn init(config: Config, aspect_ratio: f32) Camera {
		var focal_length: f32 = undefined;
		if (config.focus_distance) |distance| {
			focal_length = distance;
		} else {
			focal_length = Vector3.subtract(&config.center_position, &config.focus_point).magnitude();
		}
		const theta = std.math.degreesToRadians(config.vertical_fov);
		const h = @tan(theta/2);

		const viewport_height = 2*h*focal_length;
		const viewport_width = viewport_height * aspect_ratio;

		const v_up: Vector3 = .init(0, 1, 0);
		const w = Vector3.subtract(&config.center_position, &config.focus_point).normalized();
		const u = Vector3.cross(&v_up, &w);
		const v = Vector3.cross(&w, &u);

		const viewport_u: Vector3 = .scale(&u, viewport_width);
		const viewport_v: Vector3 = .scale(&v, -viewport_height);

		const defocus_radius = (
			focal_length *
			@tan(std.math.degreesToRadians(config.defocus_angle/2))
		);
		const defocus_disk_u: Vector3 = .scale(&u, defocus_radius);
		const defocus_disk_v: Vector3 = .scale(&v, defocus_radius);

		return .{
			.center_position = config.center_position,
			.focus_point = config.focus_point,
			.vertical_fov = config.vertical_fov,
			.defocus_angle = config.defocus_angle,

			.viewport_u = viewport_u,
			.viewport_v = viewport_v,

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
				.center_position = .init(-1.7, 1, 0.5),
				.focus_point = .init(0.7, 0, -1.8),
				.vertical_fov = 60,
				.defocus_angle = 1,
				.focus_distance = 3
			},
			aspect_ratio
		);
	}
	// TODO: handle errors
	pub fn getFromJson(json_config: CameraJson, image_width: u32, image_height: u32) !Camera {
		const config: Camera.Config = .{
			.center_position = json_config.center_point,
			.defocus_angle = json_config.defocus_angle,
			.focus_distance = null,
			.focus_point = json_config.focus_point,
			.vertical_fov = json_config.vertical_fov
		};
		const aspect_ratio: f32 = @as(f32, @floatFromInt(image_width)) / @as(f32, @floatFromInt(image_height));

		return .init(config, aspect_ratio);
	}

	fn getFocusDistance(self: *const Camera) f32 {
		return Vector3.subtract(&self.center_position, &self.focus_point).magnitude();
	}

	pub fn getViewportUpperLeft(self: *const Camera) Vector3 {
		const temp: Vector3 = .scale(&.add(&self.viewport_u, &self.viewport_v), 0.5);
		const viewport_upper_left: Vector3 = .subtract(
			&.subtract(&self.center_position, &.scale(&self.w, self.getFocusDistance())),
			&temp
		);
		return viewport_upper_left;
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
};

pub const Scene = struct {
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

	pub fn getExampleScene(image_width: u32, image_height: u32, allocator: std.mem.Allocator) !Scene {
		const world = try World.getTestWorld(allocator);
		const aspect_ratio: f32 = @as(f32, @floatFromInt(image_width)) / @as(f32, @floatFromInt(image_height));
		return .{
			.camera = Camera.getExampleCamera(aspect_ratio),
			.world = world
		};
	}

	pub fn loadFromFile(filename: []const u8, image_width: u32, image_height: u32, allocator: std.mem.Allocator) !Scene {
		const file = try std.fs.cwd().openFile(filename, .{});
		const file_size = (try file.stat()).size;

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

		const bodies_json = parsed.value.bodies;
		const spheres = try initSpheresJson(bodies_json, allocator);
		const world = try World.init(spheres, allocator);
		// defer world.deinit(allocator);

		// const world = try World.getTestWorld(allocator);
		const camera = try Camera.getFromJson(parsed.value.camera, image_width, image_height);
		return .{
			.camera = camera,
			.world = world
		};
	}
};

const SceneJson = struct {
	camera: CameraJson,
	bodies: []SphereJson
};

const SphereJson = struct {
	center: Vector3,
	radius: f32
};

const BodiesJson = struct {
	bodies: []body.Body
};

const CameraJson = struct {
	center_point: Vector3 = .init(0, 0, 0),
	focus_point: Vector3 = .init(1, 1, 1),
	vertical_fov: f32 = 90,
	defocus_angle: f32 = 1
};

fn initSpheresJson(bodies: []SphereJson, allocator: std.mem.Allocator) ![]Sphere {
	const buffer = try allocator.alloc(Sphere, bodies.len);
	for (bodies, 0..) |sphere_json, i| {
		const center = sphere_json.center;
		const radius = sphere_json.radius;
		buffer[i] = Sphere.init(center, radius, &Material.default);
	}
	return buffer;
}

test "JSON test" {
	const test_allocator = std.testing.allocator;
	const camera = try Camera.getFromJson("camera.json", 100, 50, test_allocator);
	std.debug.print("{any}", .{camera});
}
