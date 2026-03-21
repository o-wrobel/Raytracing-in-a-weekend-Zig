const std = @import("std");
const Vector3 = @import("simplevectors").Vector3;
const Pixel = Vector3; //0..255
const Bitmap = []Pixel;

pub fn writePPMTo(filename: []const u8, allocator: std.mem.Allocator) !void {
	// _=filename;
	const file = try std.fs.cwd().createFile(filename, .{});
	defer file.close();

	const buffer = try allocator.alloc(u8, 2000);

	// var stdout = std.fs.File.stdout().writer(buffer);
	var file_writer = file.writer(buffer);
	const writer = &file_writer.interface;
	try writePixels(writer);
}

fn writePixels(writer: *std.Io.Writer) !void {
	const width = 200;
	const height = 200;
	try writer.print("P3\n{} {}\n255\n", .{width, height});
	try writer.flush();

	const width_f: f32 = @floatFromInt(width);
	const height_f: f32 = @floatFromInt(height);
	for (0..height) |y| {
		for (0..width) |x| {
			const yf: f32 = @floatFromInt(y);
			const xf: f32 = @floatFromInt(x);

			const r = xf/(height_f-1);
			const g = yf/(width_f-1);
			const b: f32 = 0;

			const ir: u8 = @intFromFloat(r * 255.999);
			const ig: u8 = @intFromFloat(g * 255.999);
			const ib: u8 = @intFromFloat(b * 255.999);

			try writer.print("{} {} {}\n", .{ir, ig, ib});
		}
	}
	try writer.flush();
}
