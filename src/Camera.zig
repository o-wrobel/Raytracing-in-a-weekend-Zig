pub const Camera = @This();

const std = @import("std");
const Vector3 = @import("simplevectors").Vector3;
const Ray = @import("Ray.zig");
const World = @import("World.zig");

const Sphere = World.Sphere;
const Material = World.Material;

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
	const v_up: Vector3 = .init(0, 1, 0);
	const w = Vector3.sub(config.look_from, config.look_at).norm();
	const u = Vector3.cross(v_up, w).norm();
	const v = Vector3.cross(w, u);

	const defocus_radius = (
		config.focus_distance *
		@tan(std.math.degreesToRadians(config.defocus_angle/2))
	);
	const defocus_disk_u: Vector3 = .scale(u, defocus_radius);
	const defocus_disk_v: Vector3 = .scale(v, defocus_radius);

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

pub fn getDefocusDiskSample(self: *const Camera, random: std.Random) Vector3 { //Change this to point
	//Returns a random point in the camera defocus disk
	const p = Vector3.randomOnUnitDisk(random);
	return .add(
		.add(
			self.center_position,
			.scale(self.defocus_disk_u, p.x())
		),
		.scale(self.defocus_disk_v, p.y())
	);
}

pub fn getFromZon(zon_config: Zon) Camera {
	const config: Camera.Config = .{
		.look_from = .init(zon_config.center_point[0], zon_config.center_point[1], zon_config.center_point[2]),
		.defocus_angle = zon_config.defocus_angle,
		.focus_distance = zon_config.focus_distance.?,
		.look_at = .init(zon_config.focus_point[0], zon_config.focus_point[1], zon_config.focus_point[2]),
		.vertical_fov = zon_config.vertical_fov,
	};
	return .init(config);
}

pub const Zon = struct {
	center_point: struct {f32, f32, f32} = .{0, 0, 0},
	focus_point: struct {f32, f32, f32} = .{1, 1, 1},
	focus_distance: ?f32 = null,
	vertical_fov: f32 = 90,
	defocus_angle: f32 = 1
};
