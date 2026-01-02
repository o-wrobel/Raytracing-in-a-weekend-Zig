const std = @import("std");
const Vector3 = @import("Vector3.zig");
const Color = Vector3.Color;

pub fn lerp(color1: Color, color2: Color, t: f32) Color {
	// Linear interpolation (LERP) between two given colors
	// A lerp is always of the form:
	// 'blended_value = (1-t)*start_value + t*end_value', where t = (0; 1)
	return .add(
		&.scale(&color1, (1 - t)),
		&.scale(&color2, t)
	);
}

pub fn toRGB(color: Color) [3]u8 {
	return .{
		@intFromFloat(color.r() * 255.999),
		@intFromFloat(color.g() * 255.999),
		@intFromFloat(color.b() * 255.999),
	};
}

pub fn linearToGamma(linear_component: f32) f32 {
	return if (linear_component > 0) std.math.sqrt(linear_component) else 0;
}
