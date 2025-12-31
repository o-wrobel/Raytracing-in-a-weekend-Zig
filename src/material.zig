const std = @import("std");
const utils = @import("utils.zig");

const sqrt = std.math.sqrt;
const Vector3 = utils.Vector3;
const Color = utils.Color;
const Ray = utils.Ray;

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
	};

	lambertian: Lambertian,
	metal: Metal,
	fuzzy_metal: FuzzyMetal,
	dielectric: Dielectric,

	pub const default = Lambertian.init(.init(1, 0, 0));
};

pub const MaterialJson = struct {
	name: ?[]const u8,
	type: ?[]const u8,

	albedo: ?Vector3,
	fuzziness: ?f32,
	refractive_index: ?f32,
};

pub fn buildMaterial(material_json: MaterialJson) !Material {
	if (std.mem.eql(u8, material_json.type.?, "lambertian")) {
		return Material.Lambertian.init(
			material_json.albedo
			orelse return error.MissingField,
		);
	}
	if (std.mem.eql(u8, material_json.type.?, "metal")) {
		return Material.Metal.init(
			material_json.albedo
			orelse return error.MissingField
		);
	}
	if (std.mem.eql(u8, material_json.type.?, "fuzzy_metal")) {
		return Material.FuzzyMetal.init(
			material_json.albedo
			orelse return error.MissingField,
			material_json.fuzziness
			orelse return error.MissingField,
		);
	}
	if (std.mem.eql(u8, material_json.type.?, "dielectric")) {
		return Material.Dielectric.init(
			material_json.refractive_index
			orelse return error.MissingField,
		);
	}
	return error.InvalidEnumTag;
}
