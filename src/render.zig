const std = @import("std");
const utils = @import("utils.zig");
const body = @import("body.zig");

const sqrt = std.math.sqrt;
const getRatio = utils.simplify;

pub const Rgb = [3]u8;
pub const PixelArray = []Rgb;
const Vector3 = utils.Vector3;
const Ray = utils.Ray;
const Sphere = body.Sphere;
const Record = body.Record;
const BodyList = body.BodyList;


const Camera = struct {
	center: Vector3,
	viewport_upper_left: Vector3,
	viewport_u: Vector3,
	viewport_v: Vector3,

	pub fn init(image_width: u32, image_height: u32) Camera {
		const ratio: f32 = @as(f32, @floatFromInt(image_width)) / @as(f32, @floatFromInt(image_height));

		const center: Vector3 = .init(0, 0, 0);

		const focal_length = 1;
		const viewport_height = 2.0;
		const viewport_width = viewport_height * ratio;

		const viewport_u: Vector3 = .init(viewport_width, 0, 0);
		const viewport_v: Vector3 = .init(0, -viewport_height, 0);

		const temp: Vector3 = .scale(.add(viewport_u, viewport_v), 0.5);
		const viewport_upper_left: Vector3 = .subtract(
			.subtract(center, .init(0, 0, focal_length)),
			temp
		);

		return .{
			.center = .init(0, 0, 0),
			.viewport_upper_left = viewport_upper_left,
			.viewport_u = viewport_u,
			.viewport_v = viewport_v
		};
	}

	pub fn getRay(self: *const Camera, u: f32, v: f32) Ray {
		const temp1: Vector3 = .scale(self.viewport_u, u);
		const temp2: Vector3 = .scale(self.viewport_v, v);

		return Ray.init(
			self.center,
			.subtract(
				.add(
					.add(temp1, temp2), self.viewport_upper_left
				),
				self.center
			)
		);
	}
};

pub const Renderer = struct {
	pub const Config = struct {
		image_width: u32,
		image_height: u32,
		samples_per_pixel: u32,
		reflection_depth: u32
	};

	pub const test_config =Renderer.Config {
		.image_width = 300,
		.image_height = 150,
		.samples_per_pixel = 10,
		.reflection_depth = 50,
};

	const bg_color1: Vector3 = .init(1, 1, 1);
	const bg_color2: Vector3 = .init(0.4, 0.7, 1);

	const max_float = 1000000;

	config_data: *const Config,
	camera: Camera,

	pub fn init(config: *const Config) Renderer {
		return .{
			.camera = .init(config.image_width, config.image_height),
			.config_data = config
		};
	}

	fn colorFromRay(ray: Ray, max_depth: u32, current_depth: u32, world: *const BodyList, random: *const std.Random) Vector3 {
		if (current_depth > max_depth) return .init(0, 0, 0);
		if (body.hitWorld(world, ray, 0.001, max_float)) |record| { // Ignore hits close to the intersection point
			if (body.scatterOnMaterial(record.material, ray, record, random)) |temp| {
				const refracted_ray = temp[0];
				const color_attenuation = temp[1];

				const color_from_ray = colorFromRay(
					refracted_ray,
					max_depth,
					current_depth + 1,
					world,
					random
				);
				return .{
					.x = color_from_ray.x * color_attenuation.x,
					.y = color_from_ray.y * color_attenuation.y,
					.z = color_from_ray.z * color_attenuation.z,
				};
			}
			const direction: Vector3 = .add(record.normal, utils.randomUnitVector(random));
			return .scale(
				colorFromRay(
					.init(record.hit_point, direction),
					max_depth,
					current_depth + 1,
					world,
					random
				),
				0.5
			);
		} else {
			// Background
			const normalized_direction: Vector3 = .normalized(ray.direction);
			const t = (normalized_direction.y + 1.0) / 2; // y normalized to (0; 1)
			return lerp(bg_color1, bg_color2, t);
		}
	}

	pub fn render(self: *const Renderer, buffer: PixelArray, seed: u64, world: *const BodyList) !void {
		var prng = std.Random.DefaultPrng.init(seed);
		const random = prng.random();

		const nx = self.config_data.image_width;
		const ny = self.config_data.image_height;
		const sample_count = self.config_data.samples_per_pixel;

		var pixel_index: u64 = 0;
		for (0..ny) |j| {
			for (0..nx) |i| {
				var color: Vector3 = .init(0, 0, 0);

				for (0..self.config_data.samples_per_pixel) |_| {
					const u: f32 = (@as(f32, @floatFromInt(i)) + random.float(f32)) / @as(f32, @floatFromInt(nx));
					const v: f32 = (@as(f32, @floatFromInt(j)) + random.float(f32)) / @as(f32, @floatFromInt(ny));

					const ray = self.camera.getRay(u, v);
					color = .add(color, colorFromRay(ray, self.config_data.reflection_depth, 0, world, &random));
				}
				color = .scale(color, 1/@as(f32, @floatFromInt(sample_count)));

				const r = linearToGamma(color.x);
				const g = linearToGamma(color.y);
				const b = linearToGamma(color.z);

				const rgb = toRGB(.init(r, g, b));
				buffer[pixel_index] = rgb;
				pixel_index += 1;
			}
		}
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

	fn toRGB(color: Vector3) [3]u8 {
		return .{
			@intFromFloat(color.x * 255.999),
			@intFromFloat(color.y * 255.999),
			@intFromFloat(color.z * 255.999),
		};
	}

	fn linearToGamma(linear_component: f32) f32 {
		return if (linear_component > 0) sqrt(linear_component) else 0;
	}
};
