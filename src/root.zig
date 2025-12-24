const std = @import("std");
const utils = @import("utils.zig");
const body = @import("body.zig");

const sqrt = std.math.sqrt;
const Vector3 = utils.Vector3;
const Ray = utils.Ray;
const Sphere = body.Sphere;
const Record = body.Sphere;

// Constants
const bg_color1: Vector3 = .init(1, 1, 1);
const bg_color2: Vector3 = .init(0.4, 0.7, 1);
const bg_center: Vector3 = .init(0, 0, -1);

const sphere_center: Vector3 = .init(0, 0, -1); // Here was the bug. Was supposed to be -1 not 1
const sphere_radius: f32 = 0.5;

const max_float = 3.0;

var body_array: [2]Sphere = undefined;

fn initSpheres() []Sphere {
	var bodies: [1024]Sphere = undefined;
	bodies[0] = Sphere.init(.init(0, 0, -1), 0.5);
	bodies[1] = Sphere.init(.init(0, -100, -1), 100);
	return bodies[0..1];
}

fn lerp(color1: Vector3, color2: Vector3, t: f32) Vector3 {
	// Linear interpolation (LERP) between two given colors
	// A lerp is always of the form:
	// 'blended_value = (1-t)*start_value + t*end_value', where t = (0; 1)
	return .add(
		.scale(color1, (1 - t)),
		.scale(color2, t)
	);
}

fn color(ray: Ray, bodies: []Sphere) Vector3 {
	const sphere = bodies[0];
	if (sphere.hit(ray, 0, max_float)) |record| {
		// Sphere
		return .scale(
			.init(record.normal.x + 1, record.normal.y + 1, record.normal.z + 1),
			0.5
		);
	} else {
		// Background
		const normalized_direction: Vector3 = .normalized(ray.direction);
		const t = (normalized_direction.y + 1.0) / 2; // y normalized to (0; 1)
		return lerp(bg_color1, bg_color2, t);
	}

}

pub fn printPPM(comptime resolution_x: u32, comptime resolution_y: u32) !void {
	var file = try std.fs.cwd().createFile("output_image.ppm", .{});

	var writer_buffer: [3 * resolution_x * resolution_y]u8 = undefined;
	var file_writer = file.writer(&writer_buffer);

	try file_writer.interface.print("P3\n{} {}\n255\n", .{resolution_x, resolution_y});
	try file_writer.interface.flush();

	const lower_left: Vector3 = .init(-2, -1.0, -1.0);
	const horizontal: Vector3 = .init(4, 0, 0);
	const vertical: Vector3 = .init(0, 2, 0);
	const origin: Vector3 = .init(0, 0, 0);
	// Initialize Spheres
	// body_array[0] = (sphere_center, sphere_radius);
	body_array[0] = initSpheres()[0];

	for (0..resolution_y) |j| {
		for (0..resolution_x) |i| {
			const rel_j = resolution_y - j;

			const u: f32 = @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(resolution_x));
			const v: f32 = @as(f32, @floatFromInt(rel_j)) / @as(f32, @floatFromInt(resolution_y));

			const ray: Ray = .init(
				origin,
				Vector3.add(
					lower_left,
					.add(.scale(horizontal, u), .scale(vertical, v))
				)
			);

			const col = color(ray, body_array[0..]);
			const ir: i32 = @intFromFloat(255.999 * col.x);
			const ig: i32 = @intFromFloat(255.999 * col.y);
			const ib: i32 = @intFromFloat(255.999 * col.z);

			try file_writer.interface.print("{} {} {}\n", .{ir, ig, ib});
		}
	}

	try file_writer.interface.flush();
}
