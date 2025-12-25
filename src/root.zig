const std = @import("std");
const utils = @import("utils.zig");
const body = @import("body.zig");

const sqrt = std.math.sqrt;
const Vector3 = utils.Vector3;
const Ray = utils.Ray;
const Sphere = body.Sphere;
const Record = body.Record;
const BodyList = body.BodyList;

// Constants
const bg_color1: Vector3 = .init(1, 1, 1);
const bg_color2: Vector3 = .init(0.4, 0.7, 1);
const bg_center: Vector3 = .init(0, 0, -1);

const antialiasing_sample_count = 50; // Values over 50 seem to make no visual difference
const max_float = 10.0;

// Globals
var my_camera: Camera = undefined;
var my_bodies: BodyList = undefined;

const Camera = struct {
	origin: Vector3,
	lower_left_corner: Vector3,
	horizontal: Vector3,
	vertical: Vector3,

	pub fn init() Camera {
		return .{
			.origin = .init(0, 0, 0),
			.lower_left_corner = .init(-2, -1, -1),
			.horizontal = .init(4, 0, 0),
			.vertical = .init(0, 2, 0)
		};
	}

	pub fn getRay(self: *const Camera, u: f32, v: f32) Ray {
		const temp1: Vector3 = .scale(self.horizontal, u);
		const temp2: Vector3 = .scale(self.vertical, v);

		return Ray.init(
			self.origin,
			.subtract(
				.add(
					.add(temp1, temp2), self.lower_left_corner
				),
				self.origin
			)
		);
	}
};

fn init() !void {
	my_camera = .init();
	my_bodies = .init();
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

fn color(ray: Ray, bodies: *const BodyList) Vector3 {
	if (bodies.hit(ray, 0.0, max_float)) |record| {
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

fn printPixels(writer: *std.Io.Writer, nx: u32, ny: u32, body_list: *const BodyList, camera: *const Camera) !void {
	var seed: u64 = undefined;
	try std.posix.getrandom(std.mem.asBytes(&seed));
	var prng = std.Random.DefaultPrng.init(seed);
	const random = prng.random();

	for (0..ny) |j| {
		for (0..nx) |i| {
			const rel_j = ny - j;
			var col: Vector3 = .init(0, 0, 0);

			for (0..antialiasing_sample_count) |value| {
				_ = value;
				const u: f32 = (@as(f32, @floatFromInt(i)) + random.float(f32)) / @as(f32, @floatFromInt(nx));
				const v: f32 = (@as(f32, @floatFromInt(rel_j)) + random.float(f32)) / @as(f32, @floatFromInt(ny));

				const ray = camera.getRay(u, v);
				// col = color(ray, body_list);
				col = .add(col, color(ray, body_list));
			}
			col = Vector3.scale(col, 1/@as(f32, antialiasing_sample_count));
			const ir: i32 = @intFromFloat(255.999 * col.x);
			const ig: i32 = @intFromFloat(255.999 * col.y);
			const ib: i32 = @intFromFloat(255.999 * col.z);

			try writer.print("{} {} {}\n", .{ir, ig, ib});
		}
	}
}

pub fn getBufferSize(comptime resolution_x: u32, comptime resolution_y: u32) u64 {
	const header_size = 9 + std.math.log10(resolution_x) + std.math.log10(resolution_y);
	const pixel_size = 4*3;
	return header_size + resolution_x*resolution_y * pixel_size;
}

pub fn writePPM(writer: *std.Io.Writer, comptime resolution_x: u32, comptime resolution_y: u32) !void {
	try init();

	std.debug.print("Printing PPM...\n", .{});

	// Print header
	try writer.print("P3\n{} {}\n255\n", .{resolution_x, resolution_y});
	try writer.flush();

	// Print all pixels
	try printPixels(writer, resolution_x, resolution_y, &my_bodies, &my_camera);

	try writer.flush();
	std.debug.print("Printing finished successfully!\n", .{});
}
