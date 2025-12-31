const std = @import("std");
const utils = @import("utils.zig");
const mt = @import("material.zig");

const sqrt = std.math.sqrt;
const Vector3 = utils.Vector3;
const Color = utils.Color;
const Ray = utils.Ray;
pub const Material = mt.Material;
pub const Body = Sphere;
pub const World = @This();
const MaterialJson = mt.MaterialJson;

pub const SphereJson = struct {
	center: Vector3,
	radius: f32,
	material: []const u8,
};

pub fn buildSphere(sphere_json: SphereJson, material_map: *const std.StringHashMap(*const Material)) !Sphere {
	const mat = material_map.get(sphere_json.material)
		orelse return error.UnknownMaterial;

	return .init(sphere_json.center, sphere_json.radius, mat);
}

pub const test_bodies = blk: {
	const ground_material = Material.Lambertian.init(.init(0.3, 0.9, 0.1));
	const mirror = Material.Metal.init(.init(0.7, 0.7, 0.7));
	const fuzzy_mirror = Material.FuzzyMetal.init(.init(0.7, 0.7, 0.7), 0.3);
	const red_smooth = Material.Lambertian.init(.init(1, 0, 0));
	const red_fuzzy_metal = Material.FuzzyMetal.init(.init(1, 0, 0), 0.4);
	const sky_blue_smooth = Material.Lambertian.init(.init(0.5, 0.5, 1));
	const blue_steel = Material.Metal.init(.init(0.3, 0.3, 1));
	const glass = Material.Dielectric.init(1.5);
	const bubble = Material.Dielectric.init(1.0/1.5);

	_ = mirror;
	_ = red_smooth;
	_ = fuzzy_mirror;

	const ground = Body.init(.init(0, -100.5, -1), 100, &ground_material);
	const sphere2 = Body.init(.init(1, 0, -1.2), 0.5, &red_fuzzy_metal);
	const sphere3 = Body.init(.init(-1.2, 0, -0.9), 0.5, &blue_steel);
	const sphere4 = Body.init(.init(-0.3, 1.6, -5), 2, &sky_blue_smooth);
	const glass_outer = Body.init(.init(0.3, 0.35, -0.8), 0.3, &glass);
	const glass_bubble = Body.init(.init(0.3, 0.35, -0.8), 0.24, &bubble);

	const spheres = [_]Body{
		ground,
		sphere2,
		sphere3,
		sphere4,
		glass_outer,
		glass_bubble
	};
	break :blk &spheres;
};

materials: []Material,
bodies: std.ArrayList(Sphere),

pub fn init(materials: []MaterialJson, bodies: []SphereJson, allocator: std.mem.Allocator) !World {
	var materials_list = try allocator.alloc(Material, materials.len);
	errdefer allocator.free(materials_list);

	var material_map = std.StringHashMap(*const Material).init(allocator);
	defer material_map.deinit();

	for (materials, 0..) |m, i| {
		materials_list[i] = try mt.buildMaterial(m);
		try material_map.put(m.name.?, &materials_list[i]);
	}

	var bodies_list: std.ArrayList(Sphere) = .empty;
	for (bodies) |body| {
		const m = (
			material_map.get(body.material)
			orelse return error.UnknownMaterial
		);
		try bodies_list.append(
			allocator,
			.init(body.center, body.radius, m)
		);
	}

	return .{
		.materials = materials_list,
		.bodies = bodies_list
	};
}

pub fn deinit(self: *World, allocator: std.mem.Allocator) void {
	allocator.free(self.materials);
	self.bodies.deinit(allocator);
}

pub fn hit(world: *const World, ray: Ray, t_min: f32, t_max: f32) ?HitRecord {
	var has_hit_anything = false;
	var current_record: HitRecord = undefined;
	var closest_so_far = t_max;
	for (world.bodies.items) |*sphere| {
		if (hitSphere(sphere, ray, t_min, closest_so_far)) |record| {
			has_hit_anything = true;
			closest_so_far = record.ray_length;
			current_record = record;
		}
	}
	return if (has_hit_anything) current_record else null;
}

pub fn getTestWorld(allocator: std.mem.Allocator) !World {
	return .init(test_bodies, allocator);
}

const HitRecord = struct {
	const FaceDirection = enum {outward, inward};

	hit_point: Vector3,
	normal: Vector3,
	ray_length: f32,

	material: *const Material,
	direction: FaceDirection,


	pub fn init(hit_point: Vector3, outward_normal: Vector3, length: f32, ray: *const Ray, material: *const Material) HitRecord {
		const direction: FaceDirection = if (Vector3.dot(&ray.direction, &outward_normal) < 0) .outward else .inward;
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

fn refract(uv: Vector3, n: Vector3, eta_i_over_eta_t: f32) Vector3 {
	const cos_theta = @min(
		Vector3.dot(&uv.opposite(), &n),
		1.0
	);
	const r_out_perpendicular: Vector3 = .scale(
		&.add(&uv, &.scale(&n, cos_theta)),
		eta_i_over_eta_t
	);
	const r_out_parallel: Vector3 = .scale(
		&n,
		-sqrt(@abs(1 - r_out_perpendicular.magnitude()*r_out_perpendicular.magnitude()))
	);
	return .add(&r_out_parallel, &r_out_perpendicular);
}

pub fn scatterOnMaterial(material: *const Material, ray_in: Ray, record: HitRecord, random: *const std.Random) ?struct {Ray, Color} {
	var scattered_ray: Ray = undefined;
	var color_attenuation: Color = undefined;

	switch (material.*) {
		.lambertian => |m| {
			var scattered_direction: Vector3 = .add(&record.normal, &utils.randomUnitVector(random));
			if (utils.closeToZero(&scattered_direction)) scattered_direction = record.normal;
			scattered_ray = Ray.init(record.hit_point, scattered_direction);
			color_attenuation = m.albedo;
		},
		.metal => |m| {
			const reflected: Vector3 = .reflect(&ray_in.direction, &record.normal);
			scattered_ray = Ray.init(record.hit_point, reflected);
			color_attenuation = m.albedo;
		},
		.fuzzy_metal => |m| {
			var reflected: Vector3 = .reflect(&ray_in.direction, &record.normal);
			reflected = .add(
				&reflected.normalized(),
				&.scale(&utils.randomUnitVector(random), m.fuzziness)
			);
			scattered_ray = Ray.init(record.hit_point, reflected);
			color_attenuation = m.albedo;
		},
		.dielectric => |m| {
			color_attenuation = .init(1, 1, 1);
			const index = if (record.direction == .outward) 1/m.refractive_index
				else m.refractive_index;
			const normalized_direction = ray_in.direction.normalized();

			const cos_theta = @min(
				Vector3.dot(&normalized_direction.opposite(), &record.normal),
				1.0
			);
			const sin_theta = sqrt(1 - cos_theta*cos_theta);
			const cannot_refract = index * sin_theta > 1.0;
			var direction: Vector3 = undefined;

			if (cannot_refract or (m.getReflectance(cos_theta) > random.float(f32))) {
				direction = .reflect(&normalized_direction, &record.normal);
			} else {
				direction = refract(normalized_direction, record.normal, index);
			}

			scattered_ray = .init(record.hit_point, direction);
		}
	}
	return .{scattered_ray, color_attenuation};
}

pub fn hitSphere(sphere: *const Sphere, ray: Ray, t_min: f32, t_max: f32) ?HitRecord {
	// (x - xc)^2 +(y - yc)^2 + (z - zc)^2 = R^2 = dot((p - C), (p - C))
	const distance: Vector3 = .subtract(&ray.origin, &sphere.center);

	// Coefficients of a quadratic equation
	const a = Vector3.dot(&ray.direction, &ray.direction);
	const b = 2*Vector3.dot(&distance, &ray.direction);
	const c = Vector3.dot(&distance, &distance) - sphere.radius*sphere.radius;
	const discriminant = b*b - 4*a*c;

	var hit_t = (-b - sqrt(discriminant)) / (2*a);
	if (t_min < hit_t and hit_t < t_max) {
		const p = ray.pointAtLength(hit_t);
		const normal: Vector3 = .scale(&.subtract(&p, &sphere.center), 1/sphere.radius);
		return HitRecord.init(p, normal, hit_t, &ray, sphere.material);
	}
	hit_t = (-b + sqrt(discriminant)) / (2*a);
	if (t_min < hit_t and hit_t < t_max) {
		const p = ray.pointAtLength(hit_t);
		const normal: Vector3 = .scale(
			&.subtract(&p, &sphere.center),
			1/sphere.radius
		);
		return HitRecord.init(p, normal, hit_t, &ray, sphere.material);
	}
	return null;
}
