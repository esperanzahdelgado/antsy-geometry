shader_type sky;
render_mode use_half_res_pass;

group_uniforms clouds;

uniform sampler2D cloud_shape_sampler : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloud_noise_sampler : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloud_curves;

uniform int clouds_samples : hint_range(8, 32, 8) = 16;
uniform int shadow_sample : hint_range(1, 4, 1) = 4;

uniform float clouds_density : hint_range(0.0, 1.0, 0.1) = 0.5;
uniform float clouds_scale : hint_range(0.5, 1.5, 0.1) = 1.0;
uniform float clouds_smoothness : hint_range(0.01, 0.1, 0.01) = 0.035;
uniform float clouds_shadow_intensity : hint_range(0.1, 10.0, 0.1) = 1.0;
uniform vec3 clouds_light_color : source_color;

group_uniforms sky;

uniform vec3 sky_top_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 sky_bot_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 sun_scattering_color : source_color = vec3(1.0, 1.0, 1.0);

group_uniforms stars;

uniform float stars_intensity : hint_range(0.0, 5.0, 0.1) = 1;

// hash: posiciones de las estrellas
vec3 hash(vec3 x) {
	x = vec3(dot(x, vec3(127.1, 311.7, 74.7)),
				dot(x, vec3(269.5, 183.3, 246.1)),
				dot(x, vec3(113.5, 271.9, 124.6)));
	return fract(sin(x) * 43758.5453123);
}

// voronoi: patron a partir de las posiciones de las estrellas
vec3 voronoi(in vec3 x) {
	vec3 p = floor(x);
	vec3 f = fract(x);

	float id = 0.0;
	vec2 res = vec2(100.0);
	for(int k=-1; k<=1; k++)
		for(int j=-1; j<=1; j++)
			for(int i=-1; i<=1; i++) {
				vec3 b = vec3(float(i), float(j), float(k));
				vec3 r = vec3(b) - f + hash(p + b);
				float d = dot(r, r);
				if(d < res.x) {
					id = dot(p + b, vec3(1.0, 57.0, 113.0));
					res = vec2(d, res.x);
				} else if(d < res.y) {
					res.y = d;
				}
			}
	return vec3(sqrt(res), abs(id));
}

float cloud_density(vec3 p, float progress){
	float mov_t = TIME * 0.001;
	float mov_t_fast = TIME * -0.005;
	float noise = texture(cloud_noise_sampler, p.xy * 4.0 + mov_t_fast).x * 0.1 + 0.9;
	float clouds_shape = texture(cloud_shape_sampler, (p.xy + mov_t) * clouds_scale).x;
	float height_curve = texture(cloud_curves, vec2(progress, 0.0)).x;
	float base_density = 1.0 - clouds_density;
	float density = smoothstep(
		base_density - clouds_smoothness, base_density + clouds_smoothness, clouds_shape * noise * height_curve);
	return density;
}

vec2 cloud_ray_march(vec3 dir, vec3 sun_dir){
	float density = 0.0;
	float light = 0.0;
	float height = 0.03;
	vec3 sample_point = vec3(0.0, 0.0, 2.0);

	int loop_offset = clouds_samples * 3;
	
	for (int i = loop_offset; i < clouds_samples + loop_offset; i++) {
		float progress = float(i) / float(clouds_samples);
		sample_point = dir * height * progress;
		float point_density = cloud_density(sample_point, progress);
		density += point_density;
		float point_light = 0.0;
		for(int j = 0; j < shadow_sample; j++){
			float shadow_progress = float(j) / float(shadow_sample);
			vec3 shadow_offset = sun_dir * height * shadow_progress;
			point_light += cloud_density(sample_point + shadow_offset, progress);
		}
		light += point_light;
	}
	return vec2(density, light / float(shadow_sample * clouds_samples));
}

void sky() {
	float horizon_mask = abs(EYEDIR.y);
	float bot_mask = smoothstep(0.5, 0.45, SKY_COORDS.y);

	vec3 sky_gradient = mix(sky_bot_color.rgb, sky_top_color.rgb, clamp(EYEDIR.y, 0.0, 1.0));
	vec3 sunset_color = sun_scattering_color * (1.0 - horizon_mask);
	vec3 sky_color = clamp(sky_gradient + sunset_color, 0.0, 1.0);

	// estrellas
	if(stars_intensity > 0.0){
		vec2 stars = voronoi(EYEDIR * 25.0).xz;
		sky_color += smoothstep(0.025 + ((1.0 + sin(TIME + stars.y)) / 2.0) * 0.05, 0.0, stars.x) * stars_intensity;
	}

	// nubes volumetricas
	if (AT_HALF_RES_PASS){
		vec3 clouds_dir = vec3(EYEDIR.xz / clamp(EYEDIR.y, 0.0, 1.0), 1.0) * 0.25 + TIME * 0.001;
		// se calculan las nubes volumetricas, si el rayo apunta hacia arriba, hay nubes, si apunta hacia abajo, no hay
		vec2 clouds = EYEDIR.y > 0.0 ? cloud_ray_march(clouds_dir, LIGHT0_DIRECTION) : vec2(0.0);

		COLOR = mix(sky_bot_color, clouds_light_color, exp(-clouds.y * clouds_shadow_intensity));
		ALPHA = (1.0 - exp(-clouds.x * horizon_mask * bot_mask * 10.0));
	}
	else{
		COLOR.rgb = mix(sky_color, HALF_RES_COLOR.rgb, HALF_RES_COLOR.a);
	}
}
