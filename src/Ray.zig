pub const Ray = @This();

const std = @import("std");
const sv = @import("simplevectors");
const Vector3 = sv.Vector3;

origin: Vector3,
direction: Vector3,

pub fn init(origin: Vector3, direction: Vector3) Ray {
	return .{
		.origin = origin,
		.direction = direction
	};
}

pub fn atLength(self: Ray, length: f32) Vector3 {
	return .add(self.origin, .scale(self.direction, length));
}
