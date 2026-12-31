shader_type canvas_item;
render_mode unshaded;
uniform vec2 viewport;
uniform vec2 origin;
uniform float magnification = 1.0;
uniform float chaos = 0.;
uniform bool dusk = false;
uniform bool mist = true;
uniform vec2 islands[6];
uniform int island_count = 0;
uniform sampler2D waves : repeat_enable, filter_linear;

float n(vec2 p) { return texture(waves, p).r; }
void fragment() {
	vec2 pixel = UV * viewport;
	vec2 p = (pixel - origin) / magnification;
	float t = TIME * 0.009;
	vec2 q = p / vec2(790.,460.);
	float drift = n(q * 0.69 + vec2(t * 0.12,0.));
	float ripple = n(q * vec2(1.7,7.) + vec2(t, t * 0.37));
	float swell = n(q * vec2(1.4,4.) - vec2(t * 0.36,t * 0.6) + ripple * 0.055);
	float depth = clamp(0.32 + (drift - 0.5) * 0.85 + (swell - 0.5) * 0.22, 0., 1.);
	float d = 5000.;
	for(int i=0; i<6; i++){
		if (i>=island_count) break;
		d = min(d,length((p-islands[i])*vec2(1.,1.55)));
	}
	float shoal = 1. - smoothstep(48.,173.,d + (drift - 0.5)*48.);
	vec3 water = mix(vec3(0.024,0.151,0.228),vec3(0.085,0.512,0.59),depth);
	water += vec3(0.025,0.25,0.20) * shoal;
	float facets = n(q*vec2(4.,22.) + vec2(t*0.88,t) + 0.037*swell);
	float glint = smoothstep(0.716,0.83,facets*0.65+ripple*0.35);
	water += vec3(0.48,0.78,0.79)*(glint*0.5 + (facets-0.5)*0.075);
	vec2 cloud = p / vec2(680.,420.);
	float vapor = n(cloud + vec2(t*0.55,-t*0.21));
	float wisps = n(cloud*1.9 + vec2(-t*0.44, t*0.12) + vapor*0.24);
	float f = vapor*0.72+wisps*0.28;
	float fog = mist ? smoothstep(115.,255.,d+(f-0.5)*180.) : 0.;
	vec3 haze = mix(vec3(0.06,0.19,0.26),vec3(0.609,0.762,0.777),smoothstep(0.21,0.78,f));
	// Purple tidal bands persist in the light of a beacon. Pale mist only
	// encodes visibility and is composed independently over them.
	vec3 ink = mix(vec3(.055,.035,.13),vec3(.42,.19,.48),smoothstep(.32,.8,f + ripple*.12));
	water = mix(water,ink,chaos*(.78+.22*wisps));
	if (dusk) water += vec3(.37,.13,.04) * (1.-UV.y) * (swell+glint);
	vec3 color = mix(water, haze, fog * (0.58+0.40*wisps) * (1.-chaos*.44));
	float edge = smoothstep(0.26,0.76,length(UV-0.5));
	color *= 1. - 0.34*edge;
	color *= 0.66 + 0.34*smoothstep(0.,0.19,min(UV.y,1.-UV.y));
	float footer = smoothstep(0.0, 0.235, 1.-UV.y);
	color = mix(vec3(0.018,0.066,0.088),color,0.18+0.82*footer);
	COLOR = vec4(color,1.);
}
