const std = @import("std");
const utils = @import("utils.zig");
const body = @import("body.zig");
const scn = @import("scene.zig");

const sqrt = std.math.sqrt;
const getRatio = utils.simplify;

pub const Rgb = [3]u8;
pub const Camera = scn.Camera;
pub const Scene = scn.Scene;
const Vector3 = utils.Vector3;
const Color = utils.Color;
const Ray = utils.Ray;
const World = body.BodyList;

pub const Renderer = struct {
	pub const Config = struct {
		image_width: u32,
		image_height: u32,
		samples_per_pixel: u32,
		reflection_depth: u32
	};

	pub const test_config = Renderer.Config {
		.image_width = 300,
		.image_height = 150,
		.samples_per_pixel = 10,
		.reflection_depth = 50,
	};

	const bg_color1: Color = .init(1, 1, 1);
	const bg_color2: Color = .init(0.4, 0.7, 1);

	const max_float = 1000000;

	config_data: Config,

	pub fn init(config: Config) Renderer {
		return .{
			.config_data = config
		};
	}

	pub fn render(self: *const Renderer, scene: *const Scene, buffer: []Rgb, seed: u64) !void {
		var prng = std.Random.DefaultPrng.init(seed);
		const random = prng.random();

		const nx = self.config_data.image_width;
		const ny = self.config_data.image_height;
		const sample_count = self.config_data.samples_per_pixel;

		const camera = scene.camera;
		const world = scene.world;

		var pixel_index: u64 = 0;
		for (0..ny) |j| {
			for (0..nx) |i| {
				var color: Vector3 = .init(0, 0, 0);

				for (0..self.config_data.samples_per_pixel) |_| {
					const u: f32 = (@as(f32, @floatFromInt(i)) + random.float(f32)) / @as(f32, @floatFromInt(nx));
					const v: f32 = (@as(f32, @floatFromInt(j)) + random.float(f32)) / @as(f32, @floatFromInt(ny));

					const ray = castRay(&camera, u, v, random);
					color = .add(&color, &colorFromRay(ray, self.config_data.reflection_depth, 0, &world, &random));
				}
				color = .scale(&color, 1/@as(f32, @floatFromInt(sample_count)));

				const r = linearToGamma(color.x());
				const g = linearToGamma(color.y());
				const b = linearToGamma(color.z());

				const rgb = toRGB(.init(r, g, b));
				buffer[pixel_index] = rgb;
				pixel_index += 1;
			}
		}
	}

	fn colorFromRay(ray: Ray, max_depth: u32, current_depth: u32, world: *const World, random: *const std.Random) Color {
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
				return Vector3.multiply(&color_from_ray, &color_attenuation);
			}
			const direction: Vector3 = .add(&record.normal, &utils.randomUnitVector(random));
			return .scale(
				&colorFromRay(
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
			const t = (normalized_direction.y() + 1.0) / 2; // y normalized to (0; 1)
			return lerp(bg_color1, bg_color2, t);
		}
	}

	fn castRay(camera: *const Camera, u: f32, v: f32, random: std.Random) Ray {
		// Construct ray originating from the defocus disk pointing at random sample point
		const temp1: Vector3 = .scale(&camera.viewport_u, u);
		const temp2: Vector3 = .scale(&camera.viewport_v, v);

		const origin = if (camera.defocus_angle < 0) camera.center_position else camera.getDefocusDiskSample(random);
		return Ray.init(
			origin,
			.subtract(
				&.add(
					&.add(&temp1, &temp2),
					&camera.getViewportUpperLeft()
				),
				&camera.center_position
			)
		);
	}
};

fn lerp(color1: Vector3, color2: Vector3, t: f32) Vector3 {
	// Linear interpolation (LERP) between two given colors
	// A lerp is always of the form:
	// 'blended_value = (1-t)*start_value + t*end_value', where t = (0; 1)
	return .add(
		&.scale(&color1, (1 - t)),
		&.scale(&color2, t)
	);
}

fn toRGB(color: Vector3) [3]u8 {
	return .{
		@intFromFloat(color.r() * 255.999),
		@intFromFloat(color.g() * 255.999),
		@intFromFloat(color.b() * 255.999),
	};
}

fn linearToGamma(linear_component: f32) f32 {
	return if (linear_component > 0) sqrt(linear_component) else 0;
}
