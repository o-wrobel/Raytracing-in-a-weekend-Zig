const std = @import("std");
const utils = @import("utils.zig");

const sqrt = std.math.sqrt;
const Vector3 = utils.Vector3;
const Color = utils.Color;
const Ray = utils.Ray;

pub const Record = struct {
	const FaceDirection = enum {outward, inward};

	hit_point: Vector3,
	normal: Vector3,
	ray_length: f32,

	material: *const Material,
	direction: FaceDirection,


	pub fn init(hit_point: Vector3, outward_normal: Vector3, length: f32, ray: *const Ray, material: *const Material) Record {
		const direction: FaceDirection = if (Vector3.dot(ray.direction, outward_normal) < 0) .outward else .inward;
		const normal = if (direction == .outward) outward_normal else outward_normal.opposite();
		return .{
			.hit_point = hit_point,
			// .normal = outward_normal,
			.ray_length = length,
			.material = material,
			.direction = direction,
			.normal = normal
		};
	}
};

pub const Material = union (enum) {
	pub const Lambertian = struct {
		albedo: Vector3,

		pub fn init(albedo: Color) Material {
			return .{
				.lambertian = .{
					.albedo = albedo
				}
			};
		}
	};

	pub const Metal = struct {
		albedo: Vector3,

		pub fn init(albedo: Color) Material {
			return .{
				.metal = .{
					.albedo = albedo
				}
			};
		}
	};

	const ScatterReturn = struct {
		scatterred_ray: Ray,
		color_attenuation: Color
	};

	lambertian: Lambertian,
	metal: Metal,

	pub fn scatter(self: *const Material, ray_in: Ray, record: Record, random: *const std.Random) ?ScatterReturn {
		var scattered_ray: Ray = undefined;
		var color_attenuation: Color = undefined;

		switch (self.*) {
			.lambertian => |material| {
				var scattered_direction: Vector3 = .add(record.normal, utils.randomUnitVector(random));
				if (utils.closeToZero(scattered_direction)) scattered_direction = record.normal;
				color_attenuation = material.albedo;
				scattered_ray = Ray.init(record.hit_point, scattered_direction);
			},
			.metal => |material| {
				const reflected: Vector3 = .reflect(ray_in.direction, record.normal);
				color_attenuation = material.albedo;
				scattered_ray = Ray.init(record.hit_point, reflected);
			}
		}
		return .{
			.scatterred_ray = scattered_ray,
			.color_attenuation = color_attenuation
		};
	}
};

pub const Sphere = struct {
	center: Vector3,
	radius: f32,
	material: *const Material,

	pub fn init(center: Vector3, radius: f32, material: *const Material) Sphere {
		return .{
			.center = center,
			.radius = radius,
			.material = material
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

		var hit_t = (-b - sqrt(discriminant)) / (2*a);
		if (t_min < hit_t and hit_t < t_max) {
			const p = ray.pointAtLength(hit_t);
			const normal: Vector3 = .scale(.subtract(p, self.center), 1/self.radius);
			return Record.init(p, normal, hit_t, &ray, self.material);
		}
		hit_t = (-b + sqrt(discriminant)) / (2*a);
		if (t_min < hit_t and hit_t < t_max) {
			const p = ray.pointAtLength(hit_t);
			const normal: Vector3 = .scale(.subtract(p, self.center), 1/self.radius);
			return Record.init(p, normal, hit_t, &ray, self.material);
		}
		return null;
	}
};

pub const BodyList = struct {
	list: std.ArrayList(*const Sphere),

	pub fn hit(self: *const BodyList, ray: Ray, t_min: f32, t_max: f32) ?Record {
		var has_hit_anything = false;
		var current_record: Record = undefined;
		var closest_so_far = t_max;
		for (self.list.items) |sphere| {
			if (sphere.hit(ray, t_min, closest_so_far)) |record| {
				has_hit_anything = true;
				closest_so_far = record.ray_length;
				current_record = record;
			}
		}
		return if (has_hit_anything) current_record else null;
	}

	pub fn init(init_list: []const *const Sphere, allocator: std.mem.Allocator) !BodyList {
		var list: std.ArrayList(*const Sphere) = .empty;
		for (init_list) |body| {
			try list.append(allocator, body);
		}

		return .{
			.list = list
		};
	}

	pub fn deinit(self: *BodyList, allocator: std.mem.Allocator) void {
		self.list.deinit(allocator);
	}
};
