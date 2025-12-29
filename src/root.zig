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
pub const CameraConfig = render.Camera.Config;
pub const Body = body.Sphere;
pub const World = body.BodyList;
pub const Material = body.Material;
pub const Camera = render.Camera;
pub const Scene = render.Scene;

pub var output_directory = std.fs.cwd();

const ImageFormat = enum {
	bmp,
	ppm,
};

const ImageFile = union (ImageFormat) {
	pub const Bmp = struct {
		image_width: u32,
		image_height: u32,
		pixels: PixelArray,

		pub fn init(pixels: PixelArray, width: u32, height: u32) ImageFile {
			return .{
				.bmp = .{
					.image_width = width,
					.image_height = height,
					.pixels = pixels
				}
			};
		}

		pub fn write(self: *const Bmp, writer: *std.Io.Writer) !void {
			const res_x = self.image_width;
			const res_y = self.image_height;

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
			try self.writePixels(writer);
			try writer.flush();
		}

		fn writePixels(self: *const Bmp, writer: *std.Io.Writer) !void {
			const width = self.image_width;
			const height = self.image_height;
			const pixels = self.pixels;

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
	};

	pub const Ppm = struct {
		image_width: usize,
		image_height: usize,
		pixels: PixelArray,

		pub fn init(image_width: usize, image_height: usize, pixels: PixelArray) ImageFile {
			return .{
				.ppm = .{
					.image_width = image_width,
					.image_height = image_height,
					.pixels = pixels
				}
			};
		}

		pub fn write(self: *const Ppm, writer: *std.Io.Writer) !void {
			try writer.print("P3\n{} {}\n255\n", .{self.image_width, self.image_height});
			try self.writePixelsPPM(writer);
		}

		fn writePixelsPPM(self: *const Ppm, writer: *std.Io.Writer) !void {
			const pixels = self.pixels;
			for (pixels) |pixel| {
				try writer.print("{} {} {}\n", .{pixel[0], pixel[1], pixel[2]});
			}
		}
	};

	bmp: Bmp,
	ppm: Ppm,


	pub fn write(self: *const ImageFile, writer: *std.Io.Writer) !void {
		switch (self.*) {
			.bmp => |*temp| {
				try temp.write(writer);
			},
			.ppm => |*temp| {
				try temp.write(writer);
			}
		}
	}
};

pub fn setOutputDirectory(directory_in_cwd: []const u8) Dir.OpenError!void { // TODO: change this cuz tests don't work
	output_directory = try output_directory.openDir(directory_in_cwd, .{});
}

pub fn getWriterBufferSize(resolution_x: u32, resolution_y: u32) u64 { // TODO: needs to be changed
	const header_size = 9 + std.math.log10(resolution_x) + std.math.log10(resolution_y);
	const pixel_size = 4*3;
	return header_size + resolution_x*resolution_y * pixel_size;
}

pub fn writeImage(writer: *std.Io.Writer, pixel_array: PixelArray, res_x: u32, res_y: u32, format: ImageFormat) !void {
	switch (format) {
		.bmp => {
			var bmp_file: ImageFile = ImageFile.Bmp.init(pixel_array, res_x, res_y);
			try bmp_file.write(writer);
		},
		.ppm => {
			const ppm_file = ImageFile.Ppm.init(res_x, res_y, pixel_array);
			try ppm_file.write(writer);
		},
	}
	try writer.flush();
}

pub fn renderWorld(render_config: *const RenderConfig, scene: *const Scene, allocator: std.mem.Allocator) !PixelArray {
	const renderer: Renderer = .init(render_config);

	var seed: u64 = undefined;
	try std.posix.getrandom(std.mem.asBytes(&seed));

	const res_x = render_config.image_width;
	const res_y = render_config.image_height;
	const pixel_count = 3 * res_x * res_y;
	const pixel_buffer = try allocator.alloc(Rgb, pixel_count);

	try renderer.render(scene, pixel_buffer, seed);
	return pixel_buffer;
}

pub fn renderToFile(filename: []const u8, render_config: *const RenderConfig, scene: *const Scene, allocator: std.mem.Allocator, format: ImageFormat) !void {
	std.log.info("Rendering Image...", .{});
	const image = try renderWorld(render_config, scene, allocator);
	defer allocator.free(image);
	std.log.info("Image rendered successfully!", .{});

	std.log.info("Saving render file...", .{});
	var file = try output_directory.createFile(filename, .{});

	const buffer_size = getWriterBufferSize(render_config.image_width, render_config.image_height);

	const writer_buffer = try allocator.alloc(u8, buffer_size);
	defer allocator.free(writer_buffer);

	var file_writer = file.writer(writer_buffer);

	// Write
	switch (format) {
		.bmp => {
			var bmp_file: ImageFile = ImageFile.Bmp.init(
				image,
				render_config.image_width,
				render_config.image_height
			);
			try bmp_file.write(&file_writer.interface);
		},
		.ppm => {
			const ppm_file = ImageFile.Ppm.init(
				render_config.image_width,
				render_config.image_height,
				image
			);
			try ppm_file.write(&file_writer.interface);
		},
	}
	try file_writer.interface.flush();
	std.log.info("File Saved!", .{});
}

test "BMP test" {
	const test_allocator = std.testing.allocator;

	var world = try World.getTestWorld(test_allocator);
	defer world.deinit(test_allocator);

	const config = render.Renderer.test_config;
	const camera_config: RayTracer.Camera.Config = .test_config;
	const camera = RayTracer.Camera.init(config.image_width, config.image_height, &camera_config);

	const temp: Scene = .init(&world, &camera);
	_ = temp;

	var scene: Scene = try .getExampleScene(test_allocator, config.image_width, config.image_height);
	defer scene.deinit(test_allocator);

	try RayTracer.setOutputDirectory("output/test-output");
	try renderToFile("test_output_image.bmp", &render.Renderer.test_config, &scene, test_allocator, .bmp);
}

test "PPM test" {
	const test_allocator = std.testing.allocator;

	const config = render.Renderer.test_config;

	var scene: Scene = try .getExampleScene(test_allocator, config.image_width, config.image_height);
	defer scene.deinit(test_allocator);

	try RayTracer.setOutputDirectory("output/test-output");
	try renderToFile("test_output_image.ppm", &render.Renderer.test_config, &scene, test_allocator, .ppm);
}
