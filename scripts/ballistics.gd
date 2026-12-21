class_name Ballistics
## Closed-form flight under gravity and linear air drag: dv/dt = g - k*v.
## Must match path() in shaders/stars.gdshader. +y is down, +z is towards the viewer,
## and the text lies in the plane z = 0.


static func position(p0: Vector3, v0: Vector3, k: float, g: float, t: float) -> Vector3:
	var terminal := Vector3(0.0, g / k, 0.0)
	return p0 + terminal * t + (v0 - terminal) * ((1.0 - exp(-k * t)) / k)


static func velocity(v0: Vector3, k: float, g: float, t: float) -> Vector3:
	var terminal := Vector3(0.0, g / k, 0.0)
	return terminal + (v0 - terminal) * exp(-k * t)


## Start velocity that reaches `target` after exactly `t` seconds.
static func velocity_to_reach(p0: Vector3, target: Vector3, k: float, g: float, t: float) -> Vector3:
	var terminal := Vector3(0.0, g / k, 0.0)
	return terminal + (target - p0 - terminal * t) * (k / (1.0 - exp(-k * t)))


## Time at which the path crosses the text plane z = 0, or INF if drag stops it first.
static func plane_crossing_time(z0: float, vz0: float, k: float) -> float:
	if z0 * vz0 >= 0.0:
		return INF
	var remaining := 1.0 + z0 * k / vz0
	return -log(remaining) / k if remaining > 0.0 else INF
