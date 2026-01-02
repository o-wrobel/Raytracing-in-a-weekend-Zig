pub const Ray = @This();

const Vector3 = @import("Vector3.zig");

origin: Vector3,
direction: Vector3,

pub fn init(origin: Vector3, direction: Vector3) Ray {
	return .{
		.origin = origin,
		.direction = direction
	};
}
pub fn pointAtLength(self: *const Ray, length: f32) Vector3 {
	return Vector3.add(&self.origin, &Vector3.scale(&self.direction, length));
}
