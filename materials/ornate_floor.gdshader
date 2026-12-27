shader_type spatial;
// Stone floor: cut-corner tiles with an engraved motif, a framed border, and
// arches along the sides. The two tile colours keep rolling speed easy to read.
// world_space = true for static floors (tiles line up across pieces);
// false for moving platforms (tiles stick to the platform).

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 tile_color_a : source_color = vec4(0.87, 0.9, 0.95, 1.0);
uniform vec4 tile_color_b : source_color = vec4(0.6, 0.73, 0.92, 1.0);
// Diamonds between the tiles, joints and motifs.
uniform vec4 accent_color : source_color = vec4(0.3, 0.45, 0.76, 1.0);
uniform vec4 trim_color : source_color = vec4(0.93, 0.78, 0.45, 1.0);
uniform vec4 side_color : source_color = vec4(0.42, 0.52, 0.76, 1.0);
uniform int motif : hint_enum("Compass star", "Gear", "Rose window", "Gothic cross", "Magic circle", "Snowflake", "Flame", "Leaf") = 0;
uniform float tile_size : hint_range(0.25, 8.0) = 2.0;
uniform float trim_width : hint_range(0.0, 1.0) = 0.16;
uniform bool rivets = false;
uniform bool world_space = true;
// Half the size of the box; StagePiece sets it. A very long z leaves out the
// border at the ends, for pieces that continue without a break.
instance uniform vec3 half_size = vec3(1000.0);

varying vec3 local_position;
varying vec3 local_normal;
varying vec3 tile_position;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
	// Moving platforms count their tiles from a corner, so they fit the edges.
	tile_position = world_space ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX + half_size;
}

vec3 draw_top() {
	vec2 p = tile_position.xz / tile_size;
	float pixel = length(fwidth(p)) * 0.7;
	vec2 cell = floor(p);
	vec2 q = fract(p) - 0.5;
	bool is_light = mod(cell.x + cell.y, 2.0) < 0.5;
	vec3 tile = is_light ? tile_color_a.rgb : tile_color_b.rgb;
	vec3 color = tile;
	// Fine detail fades out before it is too small to draw cleanly.
	float detail = 1.0 - smoothstep(0.06, 0.25, pixel);
	if (is_light) {
		color = mix(color, mix(tile, accent_color.rgb, 0.55), fill(motif_shape(motif, q, 0.3), pixel) * detail);
	} else {
		vec2 a = abs(q);
		float inner = max(max(a.x, a.y) - 0.38, (a.x + a.y) - 0.62);
		color = mix(color, mix(tile, tile_color_a.rgb, 0.55), fill(abs(inner) - 0.012, pixel) * detail);
	}
	vec2 to_edge = 0.5 - abs(q);
	color = mix(color, accent_color.rgb, fill(min(to_edge.x, to_edge.y) - 0.01, pixel) * detail * 0.7);
	float diamond = (to_edge.x + to_edge.y - 0.19) * 0.7071;
	color = mix(color, tile_color_a.rgb, fill(diamond - 0.02, pixel));
	color = mix(color, accent_color.rgb, fill(diamond, pixel));

	vec2 to_border = half_size.xz - abs(local_position.xz);
	float border = min(to_border.x, to_border.y);
	float metres = pixel * tile_size;
	color = mix(color, accent_color.rgb, fill(border - trim_width * 1.45, metres));
	color = mix(color, trim_color.rgb, fill(border - trim_width, metres));
	if (rivets) {
		float along = to_border.x < to_border.y ? local_position.z : local_position.x;
		vec2 rivet = vec2(fract(along * 2.0) * 0.5 - 0.25, border - trim_width * 0.5);
		color = mix(color, side_color.rgb, fill(length(rivet) - trim_width * 0.24, metres) * detail);
	}
	return color;
}

vec3 draw_side() {
	float along = abs(local_normal.x) > 0.5 ? local_position.z : local_position.x;
	float down = half_size.y - local_position.y;
	float pixel = length(fwidth(vec2(along, down))) * 0.7;
	vec3 color = side_color.rgb;
	float space = half_size.y * 2.0 - 0.2;
	if (space > 0.5) {
		float half_width = min(0.3, space * 0.32);
		float spacing = half_width * 2.9;
		vec2 p = vec2((fract(along / spacing) - 0.5) * spacing, 0.0);
		p.y = 0.2 + half_width * 1.5 - down;
		float arch = pointed_arch(p, half_width, 100.0);
		color = mix(color, side_color.rgb * 0.62, fill(arch, pixel));
	}
	color = mix(color, side_color.rgb * 0.62, fill(down - 0.15, pixel));
	return mix(color, trim_color.rgb, fill(down - 0.11, pixel));
}

void fragment() {
	if (local_normal.y > 0.5) {
		ALBEDO = draw_top();
	} else if (local_normal.y > -0.5) {
		ALBEDO = draw_side();
	} else {
		ALBEDO = side_color.rgb * 0.62;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
