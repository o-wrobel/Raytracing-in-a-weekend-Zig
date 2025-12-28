const std = @import("std");

pub const Color = Vector3;

pub const Vector3 = struct {
	x: f32,
	y: f32,
	z: f32,

	pub fn init(x: f32, y: f32, z: f32) Vector3 {
		return .{
			.x = x,
			.y = y,
			.z = z
		};
	}

	pub fn opposite(self: Vector3) Vector3 {
		return .{
			.x = -self.x,
			.y = -self.y,
			.z = -self.z,
		};
	}

	pub fn magnitude(self: Vector3) f32 {
		return std.math.sqrt(
			self.x*self.x +
			self.y*self.y +
			self.z*self.z // HERE was the b u g
		);
	}

	pub fn normalized(v: Vector3) Vector3 {
		const len = v.magnitude();
		return .{
			.x = v.x / len,
			.y = v.y / len,
			.z = v.z / len
		};
	}

	pub fn add(v1: Vector3, v2: Vector3) Vector3 {
		return .{
			.x = v1.x + v2.x,
			.y = v1.y + v2.y,
			.z = v1.z + v2.z,
		};
	}

	pub fn subtract(v1: Vector3, v2: Vector3) Vector3 {
		return .{
			.x = v1.x - v2.x,
			.y = v1.y - v2.y,
			.z = v1.z - v2.z,
		};
	}

	pub fn scale(v: Vector3, s: f32) Vector3 {
		return .{
			.x = v.x * s,
			.y = v.y * s,
			.z = v.z * s
		};
	}

	pub fn dot(v1: Vector3, v2: Vector3) f32 {
		return v1.x*v2.x + v1.y*v2.y + v1.z*v2.z;
	}

	pub fn cross(v1: Vector3, v2: Vector3) Vector3 {
		return .init(
			v1.y * v2.z - v1.z * v2.y,
			v1.z * v2.x - v1.x * v2.z,
			v1.x * v2.y - v1.y * v2.x,
		);
	}

	pub fn reflect(v1: Vector3, v2: Vector3) Vector3 {
		return .subtract(
			v1,
			.scale(v2, 2*dot(v1, v2))
		);
	}
};

pub const Ray = struct {
	origin: Vector3,
	direction: Vector3,

	pub fn init(origin: Vector3, direction: Vector3) Ray {
		return .{
			.origin = origin,
			.direction = direction
		};
	}
	pub fn pointAtLength(self: Ray, length: f32) Vector3 {
		return Vector3.add(self.origin, Vector3.scale(self.direction, length));
	}
};

pub fn randomUnitVector(random: *const std.Random) Vector3 {
	var p: Vector3 = .init(1, 1, 1);
	while (p.magnitude()*p.magnitude() >= 1 or p.magnitude()*p.magnitude() < 1e-160) {
		p = .init(
			2 * random.float(f32) - 1,
			2 * random.float(f32) - 1,
			2 * random.float(f32) - 1,
		);
	}
	return p.normalized();
}

pub fn closeToZero(v: Vector3) bool {
	const s = 1e-8;
	return (@abs(v.x) < s) and (@abs(v.y) < s) and (@abs(v.z) < s);
}

pub fn randomOnHemisphere(normal: Vector3, random: std.Random) Vector3 {
	const tangent_point = randomUnitVector(random);
	return if (Vector3.dot(tangent_point, normal) > 0) tangent_point else .scale(tangent_point, -1);
}

pub fn simplify(a: u32, b: u32) [2]u32 {
	const gcd = std.math.gcd(a , b);
	return .{a/gcd, b/gcd};
}
