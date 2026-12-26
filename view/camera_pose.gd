class_name CameraPose
extends RefCounted
## Where the camera is and how it looks: a point it looks at, and its place around that point.

## The point in the middle of the picture, in metres.
var aim: Vector3 = Vector3(0, 1.35, 0)
## Degrees around the fighters: 0 is the view from the side, above 0 the camera stands further right.
var yaw: float = 0.0
## Degrees above the point it looks at; below 0 it looks up.
var lift: float = 0.0
var far: float = 6.0
## Degrees the picture leans to the right.
var roll: float = 0.0
var fov: float = 34.0

## Name of the shot. A shot that begins with `cut` jumps there, all others glide.
var shot: StringName = &"fight"
var cut: bool = false
## How quickly it glides: 6 is calm, 18 a jerk.
var speed: float = 7.0
## Follows its path exactly instead of gliding behind it.
var exact: bool = false


func to_numbers() -> PackedFloat32Array:
	return [aim.x, aim.y, aim.z, yaw, lift, far, roll, fov]


static func from_numbers(n: PackedFloat32Array) -> CameraPose:
	var pose: CameraPose = CameraPose.new()
	pose.aim = Vector3(n[0], n[1], n[2])
	pose.yaw = n[3]
	pose.lift = n[4]
	pose.far = n[5]
	pose.roll = n[6]
	pose.fov = n[7]
	return pose


## Part of the way to another pose; keeps the own name and manner.
func toward(other: CameraPose, share: float) -> CameraPose:
	aim = aim.lerp(other.aim, share)
	yaw = lerpf(yaw, other.yaw, share)
	lift = lerpf(lift, other.lift, share)
	far = lerpf(far, other.far, share)
	roll = lerpf(roll, other.roll, share)
	fov = lerpf(fov, other.fov, share)
	return self


func place() -> Transform3D:
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(-lift))
	var from: Vector3 = aim + turn * Vector3(0, 0, far)
	from.y = maxf(from.y, 0.14)
	return Transform3D(Basis.looking_at(aim - from) * Basis(Vector3.BACK, deg_to_rad(-roll)), from)
