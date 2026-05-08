const std = @import("std");
const Ray = @import("Ray.zig");

const Vector3 = @import("simplevectors").Vector3;
const Color = Vector3;

pub const Material = union (enum) {
	pub const Lambertian = struct {
		albedo: Color,

		pub fn init(albedo: Color) Material {
			return .{
				.lambertian = .{
					.albedo = albedo
				}
			};
		}

		pub const Zon = struct {
			albedo: struct { f32, f32, f32 },
		};

		pub fn fromZon(zon: Lambertian.Zon) Material {
			return .{
				.lambertian = .{
					.albedo = .init(zon.albedo[0], zon.albedo[1], zon.albedo[2])
				}
			};
		}
	};

	pub const Metal = struct {
		albedo: Color,

		pub fn init(albedo: Color) Material {
			return .{
				.metal = .{
					.albedo = albedo
				}
			};
		}

		pub const Zon = struct {
			albedo: struct { f32, f32, f32 },
		};

		pub fn fromZon(zon: Metal.Zon) Material {
			return .{
				.metal = .{
					.albedo = .init(zon.albedo[0], zon.albedo[1], zon.albedo[2])
				}
			};
		}
	};

	pub const FuzzyMetal = struct {
		albedo: Color,
		fuzziness: f32,

		pub fn init(albedo: Color, fuzziness: f32) Material {
			return .{
				.fuzzy_metal= .{
					.albedo = albedo,
					.fuzziness = fuzziness
				}
			};
		}

		pub const Zon = struct {
			albedo: struct { f32, f32, f32 },
			fuzziness: f32,
		};

		pub fn fromZon(zon: FuzzyMetal.Zon) Material {
			return .{
				.fuzzy_metal = .{
					.albedo = .init(zon.albedo[0], zon.albedo[1], zon.albedo[2]),
					.fuzziness = zon.fuzziness
				}
			};
		}
	};

	pub const Dielectric = struct {
		// Refractive index in air or vacuum
		refractive_index: f32,

		pub fn init(refractive_index: f32) Material {
			return .{
				.dielectric = .{
					.refractive_index = refractive_index
				}
			};
		}

		pub fn getReflectance(self: *const Dielectric, cosine: f32) f32 {
			// Uses Christophe Schlick's approximation for reflectance
			var r0 = (1-self.refractive_index) / (1+self.refractive_index);
			r0 = r0*r0;
			return (1-r0)*std.math.pow(f32, 1 - cosine, 5);
		}

		pub const Zon = struct {
			refractive_index: f32,
		};

		pub fn fromZon(zon: Dielectric.Zon) Material {
			return .{
				.dielectric = .{
					.refractive_index = zon.refractive_index
				}
			};
		}
	};

	lambertian: Lambertian,
	metal: Metal,
	fuzzy_metal: FuzzyMetal,
	dielectric: Dielectric,

	pub const default = Lambertian.init(.init(1, 0, 0));

	pub const ZonEntry = struct {
		name: []const u8,
		material: Zon,
	};

	pub const Zon = union(enum) {
		lambertian: Lambertian.Zon,
		metal: Metal.Zon,
		fuzzy_metal: FuzzyMetal.Zon,
		dielectric: Dielectric.Zon,
	};

	pub fn fromZon(zon: Zon) Material {
		return switch (zon) {
			.lambertian => |z| Lambertian.fromZon(z),
			.metal => |z| Metal.fromZon(z),
			.fuzzy_metal => |z| FuzzyMetal.fromZon(z),
			.dielectric => |z| Dielectric.fromZon(z),
		};
	}
};

