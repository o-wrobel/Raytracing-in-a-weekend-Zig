const std = @import("std");
const rt = @import("ray_tracing");

pub fn main() !void {
	const width = 800;
	const height = 600;
	var debug_allocator = std.heap.DebugAllocator(.{}).init;
	var allocator = debug_allocator.allocator();

	var file = try std.fs.cwd().createFile("output_file.bmp", .{});

	const buffer_size = rt.getBufferSize(width, height);
	const buffer = try allocator.alloc(u8, buffer_size);

	var file_writer = file.writer(buffer);

	// try rt.writeBMP(&file_writer.interface, width, height);
	try rt.renderAndWrite(&file_writer.interface, width , height , .bmp);
	file.close();
}
