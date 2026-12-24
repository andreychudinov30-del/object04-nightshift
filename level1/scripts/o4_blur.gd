extends CompositorEffect
## Смаз движения, как у плёночной камеры: мир тянется вслед за поворотом головы, а руки и оружие остаются чёткими.
## Считается в полном диапазоне яркости, поэтому фонари оставляют светлые росчерки. Когда камера стоит, не стоит ничего.

const SHUTTER := 0.0085 ## сколько секунд открыт затвор
const NEAR_BY := 0.95 ## ближе этого — свои руки, м
const LONGEST := 0.045 ## самый длинный смаз, доля экрана
const CODE := "#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D src;
layout(set = 0, binding = 1) uniform sampler2D deep;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst;
layout(push_constant, std430) uniform P { vec4 r0; vec4 r1; vec4 r2; vec4 lens; vec4 more; } p;
float dist(vec2 uv) {
	float d = textureLod(deep, uv, 0.0).r;
	return p.lens.z * p.lens.w / (d * (p.lens.w - p.lens.z) + p.lens.z);
}
void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(vec2(at), p.more.xy))) return;
	vec2 uv = (vec2(at) + 0.5) / p.more.xy;
	vec4 own = textureLod(src, uv, 0.0);
	float z = p.more.w > 0.5 ? 0.0 : dist(uv);
	if (z < %f) { imageStore(dst, at, own); return; }
	vec4 v = vec4((uv.x * 2.0 - 1.0) / p.lens.x * z, (1.0 - uv.y * 2.0) / p.lens.y * z, -z, 1.0);
	vec3 q = vec3(dot(p.r0, v), dot(p.r1, v), dot(p.r2, v));
	if (q.z > -0.05) { imageStore(dst, at, own); return; }
	vec2 was = vec2(q.x * p.lens.x, q.y * p.lens.y) / -q.z * vec2(0.5, -0.5) + 0.5;
	vec2 go = (uv - was) * p.more.z;
	float len = length(go);
	go *= min(1.0, %f / max(len, 1e-6));
	float px = length(go * p.more.xy);
	if (px < 0.7) { imageStore(dst, at, own); return; }
	int steps = int(clamp(px * 0.6, 4.0, 14.0));
	float rnd = fract(52.9829189 * fract(dot(vec2(at), vec2(0.06711056, 0.00583715))));
	vec4 sum = own;
	float all = 1.0;
	for (int i = 0; i < steps; i++) {
		vec2 t = uv + go * ((float(i) + rnd) / float(steps) - 0.5);
		if (any(lessThan(t, vec2(0.0))) || any(greaterThan(t, vec2(1.0))) || dist(t) < %f) continue;
		sum += min(textureLod(src, t, 0.0), vec4(24.0));
		all += 1.0;
	}
	imageStore(dst, at, sum / all);
}" % [NEAR_BY, LONGEST, NEAR_BY]

var near := 0.02
var far := 420.0
var _rd: RenderingDevice
var _shader: RID
var _pipe: RID
var _soft: RID
var _sharp: RID
var _was := Transform3D.IDENTITY
var _when := 0
var _broken := false

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd:
		for one: RID in [_shader, _soft, _sharp]: # конвейер уходит вместе с шейдером
			if one.is_valid():
				_rd.free_rid(one)

func _build() -> bool:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return false
	var source := RDShaderSource.new()
	source.source_compute = CODE
	var code := _rd.shader_compile_spirv_from_source(source)
	if code.compile_error_compute != "":
		push_warning(code.compile_error_compute)
		return false
	_shader = _rd.shader_create_from_spirv(code)
	_pipe = _rd.compute_pipeline_create(_shader)
	var state := RDSamplerState.new()
	_sharp = _rd.sampler_create(state)
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_soft = _rd.sampler_create(state)
	return true

func _render_callback(_type: int, data: RenderData) -> void:
	if _broken:
		return
	if _rd == null and not _build():
		_broken = true
		return
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	var scene := data.get_render_scene_data() as RenderSceneDataRD
	if buffers == null or scene == null:
		return
	var size := buffers.get_internal_size()
	var here := scene.get_cam_transform()
	var now := Time.get_ticks_usec()
	var gone := (now - _when) * 0.000001
	var move := _was.affine_inverse() * here
	_was = here
	_when = now
	var turn := move.basis.get_rotation_quaternion().get_angle()
	if size.x < 8 or gone > 0.2 or gone <= 0.0 or move.origin.length() > 1.2 or turn > 0.9 or turn + move.origin.length() * 0.3 < 0.0012:
		return
	if not buffers.has_texture(&"o4_blur", &"temp"):
		buffers.create_texture(&"o4_blur", &"temp", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var color := buffers.get_color_layer(0)
	var temp := buffers.get_texture_slice(&"o4_blur", &"temp", 0, 0, 1, 1)
	var lens := scene.get_cam_projection()
	var b := move.basis
	var o := move.origin
	var push := PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, absf(lens.x.x), absf(lens.y.y), near, far, size.x, size.y, clampf(SHUTTER / gone, 0.0, 1.0), 0.0])
	_run(color, temp, buffers.get_depth_layer(0), push, size)
	push[19] = 1.0
	_run(temp, color, buffers.get_depth_layer(0), push, size)

func _run(from: RID, into: RID, deep: RID, push: PackedFloat32Array, size: Vector2i) -> void:
	var a := RDUniform.new()
	a.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	a.binding = 0
	a.add_id(_soft)
	a.add_id(from)
	var d := RDUniform.new()
	d.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	d.binding = 1
	d.add_id(_sharp)
	d.add_id(deep)
	var c := RDUniform.new()
	c.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	c.binding = 2
	c.add_id(into)
	var bytes := push.to_byte_array()
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipe)
	_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_shader, 0, [a, d, c]), 0)
	_rd.compute_list_set_push_constant(list, bytes, bytes.size())
	_rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	_rd.compute_list_end()
