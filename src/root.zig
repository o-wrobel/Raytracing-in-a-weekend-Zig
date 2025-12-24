const std = @import("std");

const sqrt = std.math.sqrt;

const bg_color1: Vector3 = .init(1, 1, 1);
const bg_color2: Vector3 = .init(0.5, 0.7, 1);
const bg_center: Vector3 = .init(0, 0, -1);
const sphere_color: Vector3 = .init(1, 0, 0);

const sphere_center: Vector3 = .init(0, 0, -1); // Here was the bug. Was supposed to be -1 not 1
const sphere_radius: f32 = 0.5;

const max_float = 3.0;

var body_array: [2]Sphere = undefined;

const Vector3 = struct {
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
};

const Ray = struct {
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

const Record = struct {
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

const Body = struct {
	// Polymorphic function, to implement later
	// pub fn hit(record: *Record, ray: Ray, t_min: f32, t_max: f32) bool {

	// }
};

const Sphere = struct {
	center: Vector3,
	radius: f32,

	pub fn init(center: Vector3, radius: f32) Sphere {
		return .{
			.center = center,
			.radius = radius
		};
	}

	fn hit(self: *const Sphere, ray: Ray, t_min: f32, t_max: f32) ?Record {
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

fn initSpheres() []Sphere {
	var bodies: [1024]Sphere = undefined;
	bodies[0] = Sphere.init(sphere_center, sphere_radius);
	bodies[1] = .init(
		.init(0, -100.5, -1),
		100
	);
	return bodies[0..1];
}

fn checkSphereHit(ray: Ray, center: Vector3, radius: f32, ) ?f32 {
	// (x - xc)^2 +(y - yc)^2 + (z - zc)^2 = R^2 = dot((p - C), (p - C))
	const distance: Vector3 = .subtract(ray.origin, center);

	// Coefficients of a quadratic equation
	const a = Vector3.dot(ray.direction, ray.direction);
	const b = 2*Vector3.dot(distance, ray.direction);
	const c = Vector3.dot(distance, distance) - radius*radius;
	const discriminant = b*b - 4*a*c;

	return if (discriminant < 0) null
		else (-b - sqrt(discriminant)) / (2*a);
}

fn lerp(color1: Vector3, color2: Vector3, t: f32) Vector3 {
	// Linear interpolation (LERP) between two given colors
	// A lerp is always of the form:
	// 'blended_value = (1-t)*start_value + t*end_value', where t = (0; 1)
	return .add(
		.scale(color1, (1 - t)),
		.scale(color2, t)
	);
}

fn color(ray: Ray, bodies: []Sphere) Vector3 {
	const sphere = bodies[0];
	if (sphere.hit(ray, 0, max_float)) |record| {
		// Sphere
		return .scale(
			.init(record.normal.x + 1, record.normal.y + 1, record.normal.z + 1),
			0.5
		);
	} else {
		// Background
		const normalized_direction: Vector3 = .normalized(ray.direction);
		const t = (normalized_direction.y + 1.0) / 2; // y normalized to (0; 1)
		return lerp(bg_color1, bg_color2, t);
	}

}

pub fn printPPM(comptime resolution_x: u32, comptime resolution_y: u32) !void {
	var file = try std.fs.cwd().createFile("output_image.ppm", .{});

	var writer_buffer: [3 * resolution_x * resolution_y]u8 = undefined;
	var file_writer = file.writer(&writer_buffer);

	try file_writer.interface.print("P3\n{} {}\n255\n", .{resolution_x, resolution_y});
	try file_writer.interface.flush();

	const lower_left: Vector3 = .init(-2, -1.0, -1.0);
	const horizontal: Vector3 = .init(4, 0, 0);
	const vertical: Vector3 = .init(0, 2, 0);
	const origin: Vector3 = .init(0, 0, 0);
	// Initialize Spheres
	// body_array[0] = (sphere_center, sphere_radius);
	body_array[0] = initSpheres()[0];

	for (0..resolution_y) |j| {
		for (0..resolution_x) |i| {
			const rel_j = resolution_y - j;

			const u: f32 = @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(resolution_x));
			const v: f32 = @as(f32, @floatFromInt(rel_j)) / @as(f32, @floatFromInt(resolution_y));

			const ray: Ray = .init(
				origin,
				Vector3.add(
					lower_left,
					.add(.scale(horizontal, u), .scale(vertical, v))
				)
			);

			const col = color(ray, body_array[0..]);
			const ir: i32 = @intFromFloat(255.999 * col.x);
			const ig: i32 = @intFromFloat(255.999 * col.y);
			const ib: i32 = @intFromFloat(255.999 * col.z);

			try file_writer.interface.print("{} {} {}\n", .{ir, ig, ib});
		}
	}

	try file_writer.interface.flush();
}
