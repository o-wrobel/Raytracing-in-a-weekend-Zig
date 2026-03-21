const std = @import("std");
const Vector3 = @import("simplevectors").Vector3;
const zmg = @import("zigimg");
const Pixel = Vector3; //0..255
const Bitmap = []Pixel;

const width = 200;
const height = 200;

fn render(allocator: std.mem.Allocator) ![]u8 {
	const buffer = try allocator.alloc(u8, width*height * 3);
	var i: usize = 0;

	const width_f: f32 = @floatFromInt(width);
	const height_f: f32 = @floatFromInt(height);

	for (0..height) |y| {
		for (0..width) |x| {
			const yf: f32 = @floatFromInt(y);
			const xf: f32 = @floatFromInt(x);

			const r = xf / (height_f - 1);
			const g = yf / (width_f - 1);
			const b: f32 = 0;

			const ir: u8 = @intFromFloat(r * 255.999);
			const ig: u8 = @intFromFloat(g * 255.999);
			const ib: u8 = @intFromFloat(b * 255.999);

			buffer[i]     = ir;
			buffer[i + 1] = ig;
			buffer[i + 2] = ib;

			i += 3;
		}
	}
	return buffer;
}

pub fn writeImage(filename: []const u8, allocator: std.mem.Allocator) !void {
	const file = try std.fs.cwd().createFile(filename, .{});
	defer file.close();

	const raw_pixels = try render(allocator);
	defer allocator.free(raw_pixels);

	var image = try zmg.Image.fromRawPixels(allocator, width, height, raw_pixels, .rgb24);
	defer image.deinit(allocator);

	var write_buffer: [zmg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
	try image.writeToFile(allocator, file, &write_buffer, .{ .png = .{} });
}
