const std = @import("std");
const rt = @import("ray_tracing");

pub fn main() !void {
	var debug_allocator = std.heap.DebugAllocator(.{}).init;
	var alloc = debug_allocator.allocator();

	var file = try std.fs.cwd().createFile("output_file.ppm", .{});

	const buffer_length = rt.getBufferSize(200, 100);
	const writer_buffer = try alloc.alloc(u8, buffer_length);
	defer alloc.free(writer_buffer);

	var file_writer = file.writer(writer_buffer);

	try rt.writePPM(&file_writer.interface, 200, 100);
}
