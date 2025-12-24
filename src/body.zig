const std = @import("std");
const utils = @import("utils.zig");

const sqrt = std.math.sqrt;
const Vector3 = utils.Vector3;
const Ray = utils.Ray;

const sphere_amount = 3;

pub const Record = struct {
	hit_point: Vector3,
	normal: Vector3,
	time: f32,

	pub fn init(hit_point: Vector3, normal: Vector3, time: f32) Record {
		return .{
			.hit_point = hit_point,
			.normal = normal,
			.time = time
		};
	}
};

pub const Body = struct {
	// Polymorphic function, to implement later
	// pub fn hit(record: *Record, ray: Ray, t_min: f32, t_max: f32) bool {

	// }
};

pub const Sphere = struct {
	center: Vector3,
	radius: f32,

	pub fn init(center: Vector3, radius: f32) Sphere {
		return .{
			.center = center,
			.radius = radius
		};
	}

	pub fn hit(self: *const Sphere, ray: Ray, t_min: f32, t_max: f32) ?Record {
		// (x - xc)^2 +(y - yc)^2 + (z - zc)^2 = R^2 = dot((p - C), (p - C))
		const distance: Vector3 = .subtract(ray.origin, self.center);

		// Coefficients of a quadratic equation
		const a = Vector3.dot(ray.direction, ray.direction);
		const b = 2*Vector3.dot(distance, ray.direction);
		const c = Vector3.dot(distance, distance) - self.radius*self.radius;
		const discriminant = b*b - 4*a*c;

		var hit_try = (-b - sqrt(discriminant)) / (2*a);
		if (t_min < hit_try and hit_try < t_max) {
			const t = hit_try;
			const p = ray.pointAtLength(hit_try);
			const normal: Vector3 = .scale(.subtract(p, self.center), 1/self.radius);
			return Record.init(p, normal, t);
		}
		hit_try = (-b + sqrt(discriminant)) / (2*a);
		if (t_min < hit_try and hit_try < t_max) {
			const t = hit_try;
			const p = ray.pointAtLength(hit_try);
			const normal: Vector3 = .scale(.subtract(p, self.center), 1/self.radius);
			return Record.init(p, normal, t);
		}
		return null;
	}
};

pub const BodyList = struct {
	items: [sphere_amount]Sphere,

	pub fn hit(self: *const BodyList, ray: Ray, t_min: f32, t_max: f32) ?Record {
		var has_been_hit = false;
		var current_record: Record = undefined;
		for (self.items) |sphere| {
			if (sphere.hit(ray, t_min, t_max)) |record| {
				has_been_hit = true;
				current_record = record;
			}
		}
		return if (has_been_hit) current_record else null;
	}

	pub fn init(comptime amount: u32) BodyList {
		var bodies: [amount]Sphere = undefined;
		bodies[0] = Sphere.init(.init(0, -100, -1), 100);
		bodies[1] = Sphere.init(.init(0, 0, -1), 0.5);
		bodies[2] = Sphere.init(.init(1, 0.3, -1), 0.2);
		return .{
			.items = bodies
		};
	}
};
