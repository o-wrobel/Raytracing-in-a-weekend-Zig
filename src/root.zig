const RayTracer = @This();
const std = @import("std");
const utils = @import("utils.zig");
const body = @import("body.zig");
const render = @import("render.zig");
const Dir = std.fs.Dir;

const Rgb = render.Rgb;
const PixelArray = render.PixelArray;

const BodyList = body.BodyList;
const Renderer = render.Renderer;

pub const RenderConfig = render.Renderer.Config;
pub const Body = body.Sphere;
pub const World = body.BodyList;
pub const Material = body.Material;

pub var output_directory = std.fs.cwd();

pub const test_render_config = RenderConfig{
	.image_width = 300,
	.image_height = 150,
	.samples_per_pixel = 10,
	.reflection_depth = 50,
};

const test_bodies = blk: {

	const ground = body.Material.Lambertian.init(.init(0.3, 0.9, 0.1));
	const mirror = body.Material.Metal.init(.init(0.7, 0.7, 0.7));
	const fuzzy_mirror = body.Material.FuzzyMetal.init(.init(0.7, 0.7, 0.7), 0.3);
	const red_smooth = body.Material.Lambertian.init(.init(1, 0, 0));
	const sky_blue_smooth = body.Material.Lambertian.init(.init(0.5, 0.5, 1));
	const blue_steel = body.Material.Metal.init(.init(0.3, 0.3, 1));
	const glass = body.Material.Dielectric.init(1.5);
	const bubble = body.Material.Dielectric.init(1.0/1.5);

	_ = mirror;
	_ = red_smooth;

	const sphere1 = Body.init(.init(0, -100.5, -1), 100, &ground);
	const sphere2 = Body.init(.init(1, 0, -1.2), 0.5, &fuzzy_mirror);
	const sphere3 = Body.init(.init(-1.2, 0, -0.9), 0.5, &blue_steel);
	const sphere4 = Body.init(.init(-0.3, 1.6, -5), 2, &sky_blue_smooth);
	const sphere5 = Body.init(.init(0.3, 0.35, -0.8), 0.3, &glass);
	const glass_bubble = Body.init(.init(0.3, 0.35, -0.8), 0.2, &bubble);

	const spheres = [_]*const Body{
		&sphere1,
		&sphere2,
		&sphere3,
		&sphere4,
		&sphere5,
		&glass_bubble
	};
	break :blk &spheres;
};

const ImageFormat = enum {
	ppm,
	bmp,
};

pub fn setOutputDirectory(directory_in_cwd: []const u8) Dir.OpenError!void {
	output_directory = try output_directory.openDir(directory_in_cwd, .{});
}

pub fn getTestWorld(allocator: std.mem.Allocator) !World {
	return World.init(test_bodies, allocator);
}

pub fn getBufferSize(resolution_x: u32, resolution_y: u32) u64 {
	const header_size = 9 + std.math.log10(resolution_x) + std.math.log10(resolution_y);
	const pixel_size = 4*3;
	return header_size + resolution_x*resolution_y * pixel_size;
}

fn writePixelsPPM(writer: *std.Io.Writer, pixels: PixelArray) !void {
	for (pixels) |pixel| {
		try writer.print("{} {} {}\n", .{pixel[0], pixel[1], pixel[2]});
	}
}

fn writePixelsBMP(writer: *std.Io.Writer, pixels: PixelArray, width: u32, height: u32) !void {
	const row_bytes = width * 3;
	const padding = (4 - (row_bytes % 4)) % 4;
	var pad: Rgb = .{0, 0, 0};

	for (1..height) |rev_y| {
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

pub fn renderWorld(world: *const World, render_config: *const RenderConfig, allocator: std.mem.Allocator) !PixelArray {
	const renderer: Renderer = .init(render_config);

	var seed: u64 = undefined;
	try std.posix.getrandom(std.mem.asBytes(&seed));

	const res_x = render_config.image_width;
	const res_y = render_config.image_height;
	const pixel_count = 3 * res_x * res_y;
	const pixel_buffer = try allocator.alloc(Rgb, pixel_count);

	try renderer.render(pixel_buffer, seed, world);
	return pixel_buffer;
}

pub fn writeRender(writer: *std.Io.Writer, allocator: std.mem.Allocator, pixel_array: PixelArray, res_x: u32, res_y: u32, format: ImageFormat) !void {
	switch (format) {
		.bmp => {
			const bitmap_size = 3*res_y*(res_x + 1); // + 1 to account for padding

			const tag: [2]u8 = .{'B', 'M'}; // "BM" tag
			var header = [_]u32{
				0x00, // File size, to be updated

				0x00, // Unused
				0x36, // Byte offset of pixel data
				0x28, // Header size
				res_x, res_y, // Image dimensions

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
			try writePixelsBMP(writer, pixel_array, res_x, res_y);
		},
		.ppm => {
			try writer.print("P3\n{} {}\n255\n", .{res_x, res_y});

			// Write pixels
			try writePixelsPPM(writer, pixel_array);
		},
	}
	allocator.free(pixel_array);
	try writer.flush();
}

pub fn renderToFile(filename: []const u8, allocator: std.mem.Allocator,  render_config: *const RenderConfig, world: *const World, format: ImageFormat) !void {
	std.log.info("Rendering Image...", .{});
	const image = try renderWorld(world, render_config, allocator);
	std.log.info("Image rendered successfully!", .{});

	std.log.info("Saving render file...", .{});
	var file = try output_directory.createFile(filename, .{});

	const buffer_size = getBufferSize(render_config.image_width, render_config.image_height);

	const writer_buffer = try allocator.alloc(u8, buffer_size);
	defer allocator.free(writer_buffer);

	var file_writer = file.writer(writer_buffer);

	try writeRender(&file_writer.interface, allocator, image, render_config.image_width, render_config.image_height, format);
	std.log.info("File Saved!", .{});
}

test "BMP test" {
	const test_allocator = std.testing.allocator;

	var world = try getTestWorld(test_allocator);
	defer world.deinit(test_allocator);

	try RayTracer.setOutputDirectory("output/test-output");
	try renderToFile("test_output_image.bmp", test_allocator, &test_render_config, &world, .bmp);
}

test "PPM test" {
	const test_allocator = std.testing.allocator;

	var world = try getTestWorld(test_allocator);
	defer world.deinit(test_allocator);

	try RayTracer.setOutputDirectory("output/test-output");
	try renderToFile("test_output_image.ppm", test_allocator, &test_render_config, &world, .ppm);
}
