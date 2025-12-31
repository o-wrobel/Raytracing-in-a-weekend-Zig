pub const Renderer = @This();

const std = @import("std");
const utils = @import("utils.zig");
pub const Scene = @import("Scene.zig");
pub const World = Scene.World;

const sqrt = std.math.sqrt;
const getRatio = utils.simplify;
const max_float = 1000000;

pub const Rgb = [3]u8;
pub const Camera = Scene.Camera;
const Vector3 = utils.Vector3;
const Color = utils.Color;
const Ray = utils.Ray;

// Move this as a scene variable
const bg_color1: Color = .init(1, 1, 1);
const bg_color2: Color = .init(0.4, 0.7, 1);

pub const Config = struct {
	image_width: u32,
	image_height: u32,
	samples_per_pixel: u32,
	reflection_depth: u32
};

const Viewport = struct {
	frame_u: Vector3,
	frame_v: Vector3,
	upper_left_corner: Vector3,

	pub fn init(camera: *const Camera, aspect_ratio: f32) Viewport {
		const theta = std.math.degreesToRadians(camera.vertical_fov);
		const h = @tan(theta/2);

		const viewport_height = 2*h*camera.focus_distance;
		const viewport_width = viewport_height * aspect_ratio;

		const viewport_u: Vector3 = .scale(&camera.u, viewport_width);
		const viewport_v: Vector3 = .scale(&camera.v, -viewport_height);

		// const temp: Vector3 = .scale(&.add(viewport_u, viewport_v), 0.5);
		const viewport_upper_left: Vector3 = .subtract(
			&.subtract(&camera.center_position, &.scale(&camera.w, camera.getFocusDistance())),
			&.scale(&.add(&viewport_u, &viewport_v), 0.5)
		);

		return .{
			.frame_u= viewport_u,
			.frame_v= viewport_v,
			.upper_left_corner = viewport_upper_left
		};
	}
};

pub const test_config = Renderer.Config {
	.image_width = 300,
	.image_height = 150,
	.samples_per_pixel = 10,
	.reflection_depth = 50,
};

config_data: Config,

pub fn init(config: Config) Renderer {
	return .{
		.config_data = config
	};
}

pub fn render(self: *const Renderer, scene: *const Scene, buffer: []Rgb, seed: u64) !void {
	var prng = std.Random.DefaultPrng.init(seed);
	const random = prng.random();
	const aspect_ratio: f32 = (
		@as(f32, @floatFromInt(self.config_data.image_width)) /
		@as(f32, @floatFromInt(self.config_data.image_height))
	);

	const nx = self.config_data.image_width;
	const ny = self.config_data.image_height;
	const sample_count = self.config_data.samples_per_pixel;

	const world = scene.world;
	const camera = scene.camera;
	const viewport: Viewport = .init(&camera, aspect_ratio);

	var pixel_index: u64 = 0;
	for (0..ny) |j| {
		std.log.info("Scanlines remaining: {}", .{ny - j});
		for (0..nx) |i| {
			var color: Vector3 = .init(0, 0, 0);

			for (0..self.config_data.samples_per_pixel) |_| {
				const u: f32 = (@as(f32, @floatFromInt(i)) + random.float(f32)) / @as(f32, @floatFromInt(nx));
				const v: f32 = (@as(f32, @floatFromInt(j)) + random.float(f32)) / @as(f32, @floatFromInt(ny));

				const ray = castRay(&camera, &viewport, u, v, random);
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
	if (World.hit(world, ray, 0.001, max_float)) |record| { // Ignore hits close to the intersection point
		if (World.scatterOnMaterial(record.material, ray, record, random)) |temp| {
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

fn castRay(camera: *const Camera, viewport: *const Viewport, u: f32, v: f32, random: std.Random) Ray {
	// Construct ray originating from the defocus disk pointing at random sample point
	const temp1: Vector3 = .scale(&viewport.frame_u, u);
	const temp2: Vector3 = .scale(&viewport.frame_v, v);

	const origin = (
		if (camera.defocus_angle < 0) camera.center_position
		else camera.getDefocusDiskSample(random)
	);

	return Ray.init(
		origin,
		.subtract(
			&.add(
				&.add(&temp1, &temp2),
				&viewport.upper_left_corner
			),
			&camera.center_position
		)
	);
}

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
