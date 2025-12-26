const std = @import("std");
const utils = @import("utils.zig");
const body = @import("body.zig");

const sqrt = std.math.sqrt;
const getRatio = utils.simplify;
const Color = [3]u8;
const PixelArray = []Color;
const Vector3 = utils.Vector3;
const Ray = utils.Ray;
const Sphere = body.Sphere;
const Record = body.Record;
const BodyList = body.BodyList;

const ImageFormat = enum {
	ppm,
	bmp,
};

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

const Renderer = struct {
	const bg_color1: Vector3 = .init(1, 1, 1);
	const bg_color2: Vector3 = .init(0.4, 0.7, 1);

	const antialiasing_sample_count = 10; // Over 50 makes no visual difference at 200, 100

	const max_float = 10.0;

	nx: u32,
	ny: u32,
	camera: Camera,

	pub fn init(image_width: u32, image_height: u32) Renderer {
		return .{
			.camera = .init(image_width, image_height),
			.nx = image_width,
			.ny = image_height
		};
	}

	pub fn render(self: *const Renderer, buffer: PixelArray, seed: u64, world: *const BodyList) !void {
		var prng = std.Random.DefaultPrng.init(seed);
		const random = prng.random();

		var n: u64 = 0;
		for (0..self.ny) |j| {
			for (0..self.nx) |i| {
				var color: Vector3 = .init(0, 0, 0);

				for (0..antialiasing_sample_count) |value| {
					_ = value;
					const u: f32 = (@as(f32, @floatFromInt(i)) + random.float(f32)) / @as(f32, @floatFromInt(self.nx));
					const v: f32 = (@as(f32, @floatFromInt(j)) + random.float(f32)) / @as(f32, @floatFromInt(self.ny));

					const ray = self.camera.getRay(u, v);
					color = .add(color, colorFromRay(ray, world));
				}
				color = .scale(color, 1/@as(f32, antialiasing_sample_count));

				const rgb = toRGB(color);
				// try writer.print("{} {} {}\n", .{rgb[0], rgb[1], rgb[2]});
				buffer[n] =rgb;
				n += 1;
			}
		}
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

	fn getPixelDelta(width: u32, height: u32) [2]Vector3 {
		const delta_u: Vector3 = .init(width, 0, 0);
		const delta_v: Vector3 = .init(0, -height, 0);
		return .{delta_u, delta_v};
	}

	fn toRGB(color: Vector3) [3]u8 {
		return .{
			@intFromFloat(color.x * 255.999),
			@intFromFloat(color.y * 255.999),
			@intFromFloat(color.z * 255.999),
		};
	}

	fn colorFromRay(ray: Ray, world: *const BodyList) Vector3 {
		if (world.hit(ray, 0.0, max_float)) |record| {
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
};

pub fn getBufferSize(resolution_x: u32, resolution_y: u32) u64 {
	const header_size = 9 + std.math.log10(resolution_x) + std.math.log10(resolution_y);
	const pixel_size = 4*3;
	return header_size + resolution_x*resolution_y * pixel_size;
}

fn writePixelsPPM(writer: *std.io.Writer, pixels: PixelArray) !void {
	for (pixels) |pixel| {
		try writer.print("{} {} {}\n", .{pixel[0], pixel[1], pixel[2]});
	}
}

fn writePixelsBMP(writer: *std.io.Writer, pixels: PixelArray, width: u32, height: u32) !void {
	const row_bytes = width * 3;
	const padding = (4 - (row_bytes % 4)) % 4;
	var pad: Color = .{0, 0, 0};

	for (0..height) |rev_y| {
		const y = height - rev_y;
		const row_start = y * width;
		const row = pixels[row_start..row_start + width];

		// Write pixels
		for (row) |pixel| {
			try writer.writeAll(&[_]u8{
				pixel[2],
				pixel[1],
				pixel[0]
			});
		}

		// Row padding
		try writer.writeAll(pad[0..padding]);
	}

	for (pixels) |pixel| {
		const bitmap = [_]u8{
			pixel[2], // Blue
			pixel[1], // Green
			pixel[0], // Red
		};
		_ = try writer.write(&bitmap);
	}
}

pub fn renderAndWrite(writer: *std.io.Writer, allocator: std.mem.Allocator, width: u32, height: u32, format: ImageFormat) !void {
	const renderer: Renderer = .init(width, height);
	const world: BodyList = .init();

	var seed: u64 = undefined;
	try std.posix.getrandom(std.mem.asBytes(&seed));

	const pixel_count = 3 * height * width;
	const pixel_buffer = try allocator.alloc(Color, pixel_count);

	std.log.info("Rendering image...", .{});
	try renderer.render(pixel_buffer, seed, &world);

	switch (format) {
		.bmp => {
			const bitmap_size = 3 * height * (width + 1); // + 1 to account for padding

			const tag: [2]u8 = .{'B', 'M'}; // "BM" tag
			var header = [_]u32{
				0x00, // File size, to be updated

				0x00, // Unused
				0x36, // Byte offset of pixel data
				0x28, // Header size
				width, height, // Image dimensions

				0x18_00_01, // 24 bits/pixel, 1 color plane (in 4 bytes to fit in this array)
				0, // BI_RGB no compression
				0, // Pixel data size in bytes
				0x00_23_23, 0x00_23_23, // Print resolution

				0, 0, // No color palette
			};

			// Set correct file size
			header[0] = @sizeOf(@TypeOf(tag)) + @sizeOf(@TypeOf(header)) + bitmap_size;

			// BMP Header
			try writer.writeAll(&tag); // "BM" tag
			for (header) |item| {
				try writer.writeInt(u32, item, .little);
			}
			// Write pixels
			try writePixelsBMP(writer, pixel_buffer, width, height);
		},
		.ppm => {
			std.log.info("Writing to file...", .{});
			try writer.print("P3\n{} {}\n255\n", .{width, height});

			// Write pixels
			try writePixelsPPM(writer, pixel_buffer);
		},
	}
	try writer.flush();
	std.log.info("Writing finished successfully!", .{});
}

pub fn renderAndWriteTo(filename: []const u8, allocator: std.mem.Allocator, width: u32, height: u32, format: ImageFormat) !void {
	var file = try std.fs.cwd().createFile(filename, .{});

	const buffer_size = getBufferSize(width, height);
	const buffer = try allocator.alloc(u8, buffer_size);
	var file_writer = file.writer(buffer);

	try renderAndWrite(&file_writer.interface, allocator, width, height, format);

	allocator.free(buffer);
}
