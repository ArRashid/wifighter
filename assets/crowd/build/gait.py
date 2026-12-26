"""How the marchers move: a walk while the crowd is slow, a run while it is fast. No Blender scene needed.

One cycle is a left and a right step. A foot on the ground moves back exactly as fast as the crowd goes forward.
People look along -y, metres, z up.
"""
import math

from mathutils import Matrix, Quaternion, Vector

FRAMES = 32
WALK, RUN = 0, 1
#: Metres a cycle covers. `view/crowd_view.gd` uses the same numbers.
STRIDE = (1.44, 2.80)
#: Phase, forward, up, toes down (degrees) of the ankle.
FOOT = (
    [(0.0, 0.36, 0.0, -20), (0.08, 0.2448, 0.0, 0), (0.3, -0.072, 0.0, 2), (0.46, -0.3024, 0.02, 16), (0.58, -0.4752, 0.075, 42),
     (0.68, -0.34, 0.20, 58), (0.79, 0.06, 0.17, 24), (0.90, 0.36, 0.08, -14)],
    [(0.0, 0.42, 0.0, -10), (0.05, 0.28, 0.0, 3), (0.15, 0.0, 0.0, 6), (0.24, -0.252, 0.03, 24), (0.31, -0.448, 0.10, 52),
     (0.42, -0.60, 0.34, 92), (0.54, -0.28, 0.45, 82), (0.68, 0.22, 0.33, 30), (0.82, 0.55, 0.17, -8), (0.92, 0.55, 0.05, -14)],
)


def curve(keys, at, column):
    """A smooth closed curve through the keys, without swinging over them."""
    count = len(keys)
    at %= 1.0
    k = max(n for n in range(count) if keys[n][0] <= at)
    time = lambda n: keys[n % count][0] + n // count
    value = lambda n: keys[n % count][column]

    def slope(n):
        a = (value(n) - value(n - 1)) / (time(n) - time(n - 1))
        b = (value(n + 1) - value(n)) / (time(n + 1) - time(n))
        return 0.0 if a * b <= 0 and column != 1 else (2 * a * b / (a + b) if a * b > 0 else 0.0)
    long = time(k + 1) - time(k)
    t = (at - time(k)) / long
    return ((2 * t**3 - 3 * t**2 + 1) * value(k) + (t**3 - 2 * t**2 + t) * long * slope(k)
            + (3 * t**2 - 2 * t**3) * value(k + 1) + (t**3 - t**2) * long * slope(k + 1))


class Body:
    """Turns bones around their joints; `now` are the movements of all bones away from the rest pose."""

    def __init__(self, joints, parents):
        self.joints = joints
        self.below = {name: [name] for name in joints}
        for name in joints:
            up = parents[name]
            while up:
                self.below[up].append(name)
                up = parents[up]
        self.reset()

    def reset(self):
        self.now = {name: Matrix() for name in self.joints}

    def place(self, name):
        return self.now[name] @ self.joints[name]

    def move(self, way):
        for name in self.now:
            self.now[name] = Matrix.Translation(way) @ self.now[name]

    def turn(self, name, q):
        at = self.place(name)
        move = Matrix.Translation(at) @ q.to_matrix().to_4x4() @ Matrix.Translation(-at)
        for other in self.below[name]:
            self.now[other] = move @ self.now[other]

    def bend(self, name, forward=0.0, side=0.0, twist=0.0):
        """Degrees. Forward: the upper end goes to the front. Twist: the front goes to the left."""
        r = math.radians
        self.turn(name, Quaternion((0, 0, 1), r(twist)) @ Quaternion((1, 0, 0), r(forward)) @ Quaternion((0, 1, 0), r(side)))

    def reach(self, upper, lower, end, target, hint):
        start = self.place(upper)
        one = (self.joints[lower] - self.joints[upper]).length
        two = (self.joints[end] - self.joints[lower]).length
        way = target - start
        far = max(abs(one - two) * 1.02, min(way.length, (one + two) * 0.995))
        way.normalize()
        hint = (hint - way * hint.dot(way)).normalized()
        angle = math.acos(max(-1.0, min(1.0, (one * one + far * far - two * two) / (2 * one * far))))
        joint = start + (way * math.cos(angle) + hint * math.sin(angle)) * one
        self.turn(upper, (self.place(lower) - start).rotation_difference(joint - start))
        self.turn(lower, (self.place(end) - joint).rotation_difference(start + way * far - joint))
        return (target - start).length - far


def pose(body, gait, at, how):
    """`how`: arms (swing, stick, flag, cheer, and those of _busy), bent (degrees), lift, sway, seed."""
    body.reset()
    size = body.joints["head"].z / 1.51
    run = gait == RUN
    s = lambda turns, late=0.0: math.sin(math.tau * (turns * at - late))
    c = lambda turns, late=0.0: math.cos(math.tau * (turns * at - late))
    # Down when a foot takes the weight, up in the flight or over the standing leg.
    high = (-0.052 - 0.030 * c(2, 0.26)) if run else (-0.036 - 0.013 * c(2, 0.14))
    aside = -0.018 * s(1, -0.02) if not run else -0.008 * s(1)
    # Short legs sink deeper to keep up with the same steps.
    high -= max(0.0, 1.06 - size) * (0.62 if run else 0.36)
    body.move(Vector((-aside, 0, high * size)))
    lean = (11 if run else 3) + how.get("bent", 0) * 0.35
    body.bend("pelvis", lean * 0.45, 3.0 * s(1), (-7 if run else -5) * c(1))
    twist = (17 if run else 10) * c(1, 0.02) * how.get("sway", 1.0)
    for name in ("spine_01", "spine_02", "spine_03"):
        body.bend(name, (lean * 0.55 + how.get("bent", 0) * 0.65) / 3 + 1.2 * c(2, 0.36), -1.4 * s(1, 0.03), twist / 3)
    turned = (17 - 7 if run else 10 - 5) * c(1, 0.02) * how.get("sway", 1.0)
    for name in ("neck_01", "head"):
        body.bend(name, -(lean + how.get("bent", 0) * 0.9) * 0.42 + 1.5 * c(2, 0.48), how.get("tilt", 0) * 0.5, -turned * 0.5 + how.get("look", 0) * 0.5)
    short = 0.0
    for side, late, flip in (("l", 0.0, 1), ("r", 0.5, -1)):
        phase = at + late
        ankle = body.joints[f"foot_{side}"]
        hip = body.joints[f"thigh_{side}"]
        lift = curve(FOOT[gait], phase, 2)
        free = phase % 1.0 > (0.31 if run else 0.58)
        target = Vector((hip.x * 0.72 + flip * 0.012, hip.y + 0.02 - curve(FOOT[gait], phase, 1),
                         ankle.z + lift * (how.get("lift", 1.0) if free else 1.0)))
        short = max(short, body.reach(f"thigh_{side}", f"calf_{side}", f"foot_{side}", target, Vector((flip * 0.10, -1, 0.1))))
        flat = Quaternion((0, 0, 1), math.radians(-flip * 8)) @ Quaternion((1, 0, 0), math.radians(curve(FOOT[gait], phase, 3) * (0.35 + 0.65 * how.get("lift", 1.0) if free else 1.0)))
        body.turn(f"foot_{side}", flat @ body.now[f"foot_{side}"].to_quaternion().inverted())
        toes = max(0.0, curve(FOOT[gait], phase, 3)) if not free else 8.0
        body.turn(f"ball_{side}", Quaternion((1, 0, 0), math.radians(-min(toes, 50) * 0.8)))
    _arms(body, gait, at, how, size)
    return short


def _hand(body, side, target, elbow):
    body.reach(f"upperarm_{side}", f"lowerarm_{side}", f"hand_{side}", target, elbow)


def _swing(body, side, gait, at, size, far=1.0):
    """The arm goes with the other leg."""
    flip = 1 if side == "l" else -1
    phase = at + (0.5 if side == "l" else 0.0)
    way = math.cos(math.tau * (phase - 0.04)) * far
    shoulder = body.place(f"upperarm_{side}")
    if gait == RUN:
        target = Vector((flip * (0.03 - 0.10 * max(0.0, way)), -0.13 - 0.20 * way, -0.27 + 0.12 * max(0.0, way) + 0.03 * max(0.0, -way)))
        elbow = Vector((flip * 0.45, 1.0, -0.5))
    else:
        target = Vector((flip * 0.05, -0.05 - 0.21 * way, -0.475 + 0.055 * abs(way)))
        elbow = Vector((flip * 0.35, 1.0, -0.2))
    _hand(body, side, shoulder + target * size, elbow)


def _grip(body, side, grip, wanted):
    """Turns the hand so that the thing in it points as wanted; the forearm takes part."""
    now = body.now[f"hand_{side}"].to_3x3() @ grip
    turn = now.rotation_difference(wanted)
    axis = (body.place(f"hand_{side}") - body.place(f"lowerarm_{side}")).normalized()
    along = 2 * math.atan2(Vector((turn.x, turn.y, turn.z)).dot(axis), turn.w)
    along = (along + math.pi) % math.tau - math.pi
    body.turn(f"lowerarm_{side}", Quaternion(axis, along * 0.6))
    now = body.now[f"hand_{side}"].to_3x3() @ grip
    body.turn(f"hand_{side}", now.rotation_difference(wanted))


def _aim(body, side, rest, wanted):
    """Turns the hand so that both of its directions of the rest pose (to the thumb, along the fingers) look as wanted."""
    def frame(a, b):
        a = a.normalized()
        b = (b - a * b.dot(a)).normalized()
        return Matrix((a, b, a.cross(b))).transposed()
    goal = (frame(*wanted) @ frame(*rest).transposed()).to_quaternion()
    turn = goal @ body.now[f"hand_{side}"].to_quaternion().inverted()
    axis = (body.place(f"hand_{side}") - body.place(f"lowerarm_{side}")).normalized()
    along = 2 * math.atan2(Vector((turn.x, turn.y, turn.z)).dot(axis), turn.w)
    along = (along + math.pi) % math.tau - math.pi
    body.turn(f"lowerarm_{side}", Quaternion(axis, along * 0.6))
    body.turn(f"hand_{side}", goal @ body.now[f"hand_{side}"].to_quaternion().inverted())


def _busy(body, gait, at, how, size, beat):
    """Hands of the fans and of the press."""
    arms, axes = how["arms"], how.get("axes", {})
    left, right = body.place("upperarm_l"), body.place("upperarm_r")
    if arms == "plate":
        # Twice in a step the spoon meets the plate, which is held up beside the face, flat side to the camera.
        hit = 0.5 + 0.5 * beat(0.1)
        _hand(body, "l", left + Vector((-0.17, -0.37, 0.10 + 0.02 * beat(0.4))) * size, Vector((0.5, 0.2, -1)))
        _aim(body, "l", axes["l"], (Vector((-0.1, 1.0, 0.35)), Vector((0.1, -0.35, 1.0))))
        _hand(body, "r", right + Vector((0.0, -0.24 - 0.05 * hit, 0.14 + 0.13 * (1 - hit))) * size, Vector((-1, 0.1, -0.6)))
        _aim(body, "r", axes["r"], (Vector((0.35 + 0.35 * hit, -0.75, 0.75 - 0.6 * hit)), Vector((0.5, -0.5, -0.4))))
    elif arms == "phone":
        _swing(body, "l", gait, at, size)
        _hand(body, "r", right + Vector((-0.03, -0.22, 0.42 + 0.02 * beat(0.5))) * size, Vector((-1, -0.2, -0.4)))
        _aim(body, "r", axes["r"], (Vector((0.0, 0.12 * beat(0.4), 1)), Vector((0.75, -0.6, 0.1))))
    elif arms == "both":
        wave = math.cos(math.tau * (2 * at))
        for side, root, flip in (("l", left, 1), ("r", right, -1)):
            _hand(body, side, root + Vector((flip * (0.13 + 0.03 * wave), -0.12 - 0.05 * wave * flip, 0.44 + 0.03 * beat(0.4))) * size, Vector((flip, -0.3, -0.4)))
    elif arms == "mic":
        _swing(body, "l", gait, at, size, 0.8)
        # Higher than the face of the one who shall say something, and always a little nearer.
        _hand(body, "r", right + Vector((0.05, -0.46, 0.05 + 0.02 * beat(0.4))) * size, Vector((-0.6, 0.4, -1)))
        _aim(body, "r", axes["r"], (Vector((0.05, -0.62, 0.8)), Vector((0.25, -0.75, -0.6))))
    elif arms == "boom":
        chest = body.place("spine_03")
        up = Vector((0.04, -1.0, 0.20 + 0.03 * beat(0.3))).normalized()
        low = chest + Vector((-0.13, -0.10, 0.50 + 0.012 * beat(0.35))) * size
        _hand(body, "r", low, Vector((-1, 0.1, -0.3)))
        _grip(body, "r", how["grip"], up)
        pole = body.now["hand_r"] @ how["at"] + up * 0.30 * size
        wrist = pole + Vector((0.05, 0.05, -0.05)) * size
        for _ in range(4):
            _hand(body, "l", wrist, Vector((0.9, -0.2, -0.6)))
            _grip(body, "l", how["grip_l"], up)
            wrist += pole - body.now["hand_l"] @ how["at_l"]
    elif arms == "tv":
        _swing(body, "l", gait, at, size, 0.7)
        _hand(body, "r", body.now["spine_03"] @ how["lens"] + Vector((-0.02, 0.05, -0.05)) * size, Vector((-0.8, -0.1, -1)))
        _aim(body, "r", axes["r"], (Vector((0.3, 0.6, 0.8)), Vector((0.2, -0.7, 0.6))))
    elif arms == "photo":
        for side, flip in (("l", 1), ("r", -1)):
            goal = body.now["head"] @ (how["lens"] + Vector((flip * 0.085, -0.01, -0.05)) * size)
            _hand(body, side, goal + Vector((flip * 0.02, 0.06, -0.05)) * size, Vector((flip * 0.7, 0.0, -1)))
            _aim(body, side, axes[side], (Vector((-flip * 0.4, 0.5, 0.7)), Vector((-flip * 0.25, -0.6, 0.7))))


def _arms(body, gait, at, how, size):
    arms = how["arms"]
    run = gait == RUN
    beat = lambda late=0.0: math.cos(math.tau * (2 * at - late))
    if arms in ("plate", "phone", "both", "mic", "boom", "tv", "photo"):
        _busy(body, gait, at, how, size, beat)
        return
    if arms in ("swing", "cheer", "stick"):
        _swing(body, "l", gait, at, size, 0.8 if arms == "stick" else 1.0)
    if arms == "swing":
        _swing(body, "r", gait, at, size)
    elif arms == "cheer":
        shoulder = body.place("upperarm_r")
        _hand(body, "r", shoulder + Vector((-0.17, -0.20 - 0.03 * beat(0.4), 0.43 + 0.035 * beat(0.5))) * size, Vector((-1, -0.35, -0.5)))
        body.turn("hand_r", Quaternion((1, 0, 0), math.radians(-14 + 9 * beat(0.6))))
    elif arms == "stick":
        # The stick swings to the front with every second step, like walking with it.
        way = math.cos(math.tau * (at - 0.04))
        shoulder = body.place("upperarm_r")
        _hand(body, "r", shoulder + Vector((-0.10, -0.27 - 0.10 * way, -0.24 + 0.05 * max(0.0, way))) * size, Vector((-0.7, 0.9, -0.7)))
        _grip(body, "r", how["grip"], Vector((-0.05, -0.10 + (0.20 if run else 0.24) * way - (0.25 if run else 0.05), 1)).normalized())
    elif arms == "flag":
        chest = body.place("spine_03")
        up = Vector((0.05, -0.16 - 0.02 * beat(0.3), 1)).normalized()
        low = chest + Vector((-0.08, -0.29, -0.13 + 0.012 * beat(0.35))) * size
        _hand(body, "r", low, Vector((-0.8, 0.6, -0.8)))
        _grip(body, "r", how["grip"], up)
        # The left hand closes around the pole, higher up.
        pole = body.now["hand_r"] @ how["at"] + up * 0.24 * size
        wrist = pole + Vector((0.05, 0.05, -0.05)) * size
        for _ in range(4):
            _hand(body, "l", wrist, Vector((0.9, 0.2, -0.8)))
            _grip(body, "l", how["grip_l"], up)
            wrist += pole - body.now["hand_l"] @ how["at_l"]
