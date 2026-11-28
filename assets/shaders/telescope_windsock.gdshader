shader_type spatial;
render_mode cull_disabled;
// The launch site's windsock: ripples run down the fabric past the hoop (local +x), growing to the
// tail. The whole sock swings and droops by script (LaunchSite.sock_pose); `wind` is set with it.

instance uniform float wind = 1.0;

void vertex() {
	float d = max(VERTEX.x - 0.62, 0.0);
	float k = d * d * (0.012 + 0.022 * wind);
	VERTEX.y += sin(TIME * 7.0 - d * 5.0) * k;
	VERTEX.z += sin(TIME * 5.3 - d * 4.0 + 1.3) * k * 0.8;
	// the fabric breathes: rings swell and pinch as the gust runs down it
	VERTEX.yz *= 1.0 + sin(TIME * 9.0 - d * 6.0) * 0.04 * min(d, 1.0) * wind;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
}
