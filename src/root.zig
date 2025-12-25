const std = @import("std");
const utils = @import("utils.zig");
const body = @import("body.zig");

const sqrt = std.math.sqrt;
const getRatio = utils.simplify;
const Vector3 = utils.Vector3;
const Ray = utils.Ray;
const Sphere = body.Sphere;
const Record = body.Record;
const BodyList = body.BodyList;

// Constants
const bg_color1: Vector3 = .init(1, 1, 1);
const bg_color2: Vector3 = .init(0.4, 0.7, 1);
const bg_center: Vector3 = .init(0, 0, -1);

const antialiasing_sample_count = 10; // Over 50 makes no visual difference at 200, 100
const max_float = 10.0;

// Globals
var my_camera: Camera = undefined;
var my_bodies: BodyList = undefined;

const Camera = struct {
	center: Vector3,
	viewport_upper_left: Vector3,
	horizontal_axis: Vector3,
	vertical_axis: Vector3,

	pub fn init(viewport_width: u32, viewport_height: u32) Camera {
		const ratio = getRatio(viewport_width, viewport_height);
		const h: f32 = @floatFromInt(ratio[0]);
		const v: f32 = @floatFromInt(ratio[1]);

		return .{
			.center = .init(0, 0, 0),
			.viewport_upper_left = .init(-h, 3, -1),
			.horizontal_axis = .init(2*h, 0, 0),
			.vertical_axis = .init(0, -2*v, 0)
		};
	}

	pub fn getRay(self: *const Camera, u: f32, v: f32) Ray {
		const temp1: Vector3 = .scale(self.horizontal_axis, u);
		const temp2: Vector3 = .scale(self.vertical_axis, v);

		return Ray.init(
			self.center,
			.subtract(
				.add(
					.add(temp1, temp2), self.viewport_upper_left
				),
				self.center
			)
		);
	}
};

fn getPixelDelta(width: u32, height: u32) [2]Vector3 {
	const delta_u: Vector3 = .init(width, 0, 0);
	const delta_v: Vector3 = .init(0, -height, 0);
	return .{delta_u, delta_v};
}

fn fullRGB(color: Vector3) [3]u8 {
	return .{
		@intFromFloat(color.x * 255.999),
		@intFromFloat(color.y * 255.999),
		@intFromFloat(color.z * 255.999),
	};
}

pub fn getBufferSize(comptime resolution_x: u32, comptime resolution_y: u32) u64 {
	const header_size = 9 + std.math.log10(resolution_x) + std.math.log10(resolution_y);
	const pixel_size = 4*3;
	return header_size + resolution_x*resolution_y * pixel_size;
}

fn init(resolution_x: u32, resolution_y: u32) !void {
	my_camera = .init(resolution_x, resolution_y);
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

fn colorFromRay(ray: Ray, bodies: *const BodyList) Vector3 {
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

fn render(writer: *std.Io.Writer, nx: u32, ny: u32, body_list: *const BodyList, camera: *const Camera) !void {
	var seed: u64 = undefined;
	try std.posix.getrandom(std.mem.asBytes(&seed));
	var prng = std.Random.DefaultPrng.init(seed);
	const random = prng.random();

	for (0..ny) |j| {
		for (0..nx) |i| {
			var color: Vector3 = .init(0, 0, 0);

			for (0..antialiasing_sample_count) |value| {
				_ = value;
				const u: f32 = (@as(f32, @floatFromInt(i)) + random.float(f32)) / @as(f32, @floatFromInt(nx));
				const v: f32 = (@as(f32, @floatFromInt(j)) + random.float(f32)) / @as(f32, @floatFromInt(ny));

				const ray = camera.getRay(u, v);
				color = .add(color, colorFromRay(ray, body_list));
			}
			color = .scale(color, 1/@as(f32, antialiasing_sample_count));

			const rgb = fullRGB(color);
			try writer.print("{} {} {}\n", .{rgb[0], rgb[1], rgb[2]});
		}
	}
}

pub fn writePPM(writer: *std.Io.Writer, comptime resolution_x: u32, comptime resolution_y: u32) !void {
	try init(resolution_x, resolution_y);
	const aspect_ratio = utils.simplify(resolution_x, resolution_y);
	_ = aspect_ratio;

	std.log.info("Printing PPM...", .{});

	// Print header
	try writer.print("P3\n{} {}\n255\n", .{resolution_x, resolution_y});
	try writer.flush();

	// Print all pixels
	try render(writer, resolution_x, resolution_y, &my_bodies, &my_camera);

	try writer.flush();
	std.log.info("Printing finished successfully!", .{});
}
