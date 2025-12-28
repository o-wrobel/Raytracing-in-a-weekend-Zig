const std = @import("std");
const utils = @import("utils.zig");

const sqrt = std.math.sqrt;
const Vector3 = utils.Vector3;
const Color = utils.Color;
const Ray = utils.Ray;

const HitRecord = struct {
	const FaceDirection = enum {outward, inward};

	hit_point: Vector3,
	normal: Vector3,
	ray_length: f32,

	material: *const Material,
	direction: FaceDirection,


	pub fn init(hit_point: Vector3, outward_normal: Vector3, length: f32, ray: *const Ray, material: *const Material) HitRecord {
		const direction: FaceDirection = if (Vector3.dot(ray.direction, outward_normal) < 0) .outward else .inward;
		const normal = if (direction == .outward) outward_normal else outward_normal.opposite();
		return .{
			.hit_point = hit_point,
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

	pub const FuzzyMetal = struct {
		albedo: Vector3,
		fuzziness: f32,

		pub fn init(albedo: Color, fuzziness: f32) Material {
			return .{
				.fuzzy_metal= .{
					.albedo = albedo,
					.fuzziness = fuzziness
				}
			};
		}
	};

	lambertian: Lambertian,
	metal: Metal,
	fuzzy_metal: FuzzyMetal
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
};

pub const BodyList = struct {
	list: std.ArrayList(*const Sphere),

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

pub fn scatterOnMaterial(material: *const Material, ray_in: Ray, record: HitRecord, random: *const std.Random) ?struct {Ray, Color} {
	var scattered_ray: Ray = undefined;
	var color_attenuation: Color = undefined;

	switch (material.*) {
		.lambertian => |l| {
			var scattered_direction: Vector3 = .add(record.normal, utils.randomUnitVector(random));
			if (utils.closeToZero(scattered_direction)) scattered_direction = record.normal;
			scattered_ray = Ray.init(record.hit_point, scattered_direction);
			color_attenuation = l.albedo;
		},
		.metal => |m| {
			const reflected: Vector3 = .reflect(ray_in.direction, record.normal);
			scattered_ray = Ray.init(record.hit_point, reflected);
			color_attenuation = m.albedo;
		},
		.fuzzy_metal => |f| {
			var reflected: Vector3 = .reflect(ray_in.direction, record.normal);
			reflected = .add(
				reflected.normalized(),
				.scale(utils.randomUnitVector(random), f.fuzziness)
			);
			scattered_ray = Ray.init(record.hit_point, reflected);
			color_attenuation = f.albedo;
		}
	}
	return .{scattered_ray, color_attenuation};
}

pub fn hitSphere(sphere: *const Sphere, ray: Ray, t_min: f32, t_max: f32) ?HitRecord {
	// (x - xc)^2 +(y - yc)^2 + (z - zc)^2 = R^2 = dot((p - C), (p - C))
	const distance: Vector3 = .subtract(ray.origin, sphere.center);

	// Coefficients of a quadratic equation
	const a = Vector3.dot(ray.direction, ray.direction);
	const b = 2*Vector3.dot(distance, ray.direction);
	const c = Vector3.dot(distance, distance) - sphere.radius*sphere.radius;
	const discriminant = b*b - 4*a*c;

	var hit_t = (-b - sqrt(discriminant)) / (2*a);
	if (t_min < hit_t and hit_t < t_max) {
		const p = ray.pointAtLength(hit_t);
		const normal: Vector3 = .scale(.subtract(p, sphere.center), 1/sphere.radius);
		return HitRecord.init(p, normal, hit_t, &ray, sphere.material);
	}
	hit_t = (-b + sqrt(discriminant)) / (2*a);
	if (t_min < hit_t and hit_t < t_max) {
		const p = ray.pointAtLength(hit_t);
		const normal: Vector3 = .scale(.subtract(p, sphere.center), 1/sphere.radius);
		return HitRecord.init(p, normal, hit_t, &ray, sphere.material);
	}
	return null;
}

pub fn hitWorld(world: *const BodyList, ray: Ray, t_min: f32, t_max: f32) ?HitRecord {
	var has_hit_anything = false;
	var current_record: HitRecord = undefined;
	var closest_so_far = t_max;
	for (world.list.items) |sphere| {
		if (hitSphere(sphere, ray, t_min, closest_so_far)) |record| {
			has_hit_anything = true;
			closest_so_far = record.ray_length;
			current_record = record;
		}
	}
	return if (has_hit_anything) current_record else null;
}
