const std = @import("std");
const rt = @import("ray_tracing");

pub fn main() !void {
	try rt.printPPM(200, 100);
}
