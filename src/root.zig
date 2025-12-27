const std = @import("std");
const utils = @import("utils.zig");
const body = @import("body.zig");
const render = @import("render.zig");

const Color = [3]u8;
const PixelArray = []Color;

const BodyList = body.BodyList;
const Renderer = render.Renderer;

const ImageFormat = enum {
	ppm,
	bmp,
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

pub fn renderAndWrite(writer: *std.io.Writer, allocator: std.mem.Allocator, width: u32, height: u32, aa_sample_count: u32, format: ImageFormat) !void {
	const renderer: Renderer = .init(width, height, aa_sample_count);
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
	allocator.free(pixel_buffer);
	try writer.flush();
	std.log.info("Writing finished successfully!", .{});
}

pub fn renderAndWriteTo(filename: []const u8, allocator: std.mem.Allocator, width: u32, height: u32, aa_sample_count: u32, format: ImageFormat) !void {
	var file = try std.fs.cwd().createFile(filename, .{});

	const buffer_size = getBufferSize(width, height);
	const buffer = try allocator.alloc(u8, buffer_size);
	var file_writer = file.writer(buffer);

	try renderAndWrite(&file_writer.interface, allocator, width, height, aa_sample_count, format);

	allocator.free(buffer);
}

test "BMP test" {
	const test_allocator = std.testing.allocator;

	try renderAndWriteTo("test_output_image.bmp", test_allocator, 400, 300, 50, .bmp);
}

test "PPM test" {
	const test_allocator = std.testing.allocator;

	try renderAndWriteTo("test_output_image.ppm", test_allocator, 100, 50, 20, .ppm);
}
