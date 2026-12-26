"""The control rig: a move is described by hips, chest, head, hands and feet instead of 67 bones.

Hand-made clips (`keyed`), library clips and captures (`taken`) all become `Controls`, so they can be
cut, re-timed, mixed and corrected in the same way; `solve` turns them into bone rotations with IK.

World space: metres, y up, the character looks along +z, its left is +x. Turns are the change from the
T-pose. Hands live in the space of the chest, so that they follow the body in natural arcs.
"""
import numpy as np
import motion as m

I = np.eye(3)
X, Y, Z = I
CHANNELS = ("hips", "hips_r", "belly_r", "waist_r", "chest_r", "neck_r", "head_r", "clav_l", "clav_r", "hand_l", "hand_r",
            "elbow_l", "elbow_r", "hand_l_r", "hand_r_r", "foot_l", "foot_r", "foot_l_r", "foot_r_r", "toe_l", "toe_r",
            "knee_l", "knee_r", "grip_l", "grip_r")
# A stick lies across the fist: this much along the fingers, this much towards the thumb.
STICK = (np.cos(np.radians(55.0)), np.sin(np.radians(55.0)))
# Where a fist closes around it, seen from the wrist at rest: out along the fingers, below the palm.
GRIP = (0.114, 0.035)
TURNS = {"hips_r", "belly_r", "waist_r", "chest_r", "neck_r", "head_r", "clav_l", "clav_r", "hand_l_r", "hand_r_r", "foot_l_r",
         "foot_r_r", "toe_l", "toe_r"}


def euler(yaw=0.0, pitch=0.0, roll=0.0):
    """Degrees. Yaw turns to the left, pitch leans forward, roll leans to the right."""
    yaw, pitch, roll = [np.radians(np.asarray(a, float)) for a in (yaw, pitch, roll)]
    return m.about(Y, yaw) @ m.about(X, pitch) @ m.about(Z, roll)


def frame(d, b):
    """Rotation with the first axis along d and the second towards b."""
    d = m.unit(d)
    b = np.broadcast_to(b, d.shape)
    b = m.unit(b - d * (b * d).sum(-1, keepdims=True))
    return np.stack([d, b, np.cross(d, b)], -1)


def flip(r):
    return np.swapaxes(r, -1, -2)


def smooth_step(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def blur(x, width, loop=False):
    """Gaussian along time; ends keep their value."""
    if width <= 0:
        return x
    k = np.arange(-int(4 * width) - 1, int(4 * width) + 2)
    w = np.exp(-0.5 * (k / width) ** 2)
    w /= w.sum()
    n = len(x)
    at = np.arange(n)[:, None] + k
    if loop:
        return np.einsum("k,nk...->n...", w, x[at % (n - 1)])
    low, high = at < 0, at >= n
    grow = x[np.clip(np.where(low, -at, np.where(high, 2 * (n - 1) - at, at)), 0, n - 1)]
    shape = (n, len(k)) + (1,) * (x.ndim - 1)
    grow = np.where(low.reshape(shape), 2 * x[0] - grow, np.where(high.reshape(shape), 2 * x[-1] - grow, grow))
    return np.einsum("k,nk...->n...", w, grow)


def blur_turns(r, width, loop=False):
    if width <= 0:
        return r
    q = m.quaternion(r)
    for i in range(1, len(q)):
        if q[i] @ q[i - 1] < 0:
            q[i] *= -1
    if loop and q[0] @ q[-1] < 0:
        return r
    return m.matrix(blur(q, width, loop))


class Controls:
    def __init__(self, count):
        self.count = count
        self.notes = []

    def __len__(self):
        return self.count

    def copy(self):
        new = Controls(self.count)
        for k in CHANNELS:
            setattr(new, k, getattr(self, k).copy())
        new.notes = list(self.notes)
        for k in ("thumb_l", "thumb_r"):
            if hasattr(self, k):
                setattr(new, k, getattr(self, k))
        return new

    def at(self, places):
        """Another timing: a place (frame, may be broken) for each new frame."""
        places = np.clip(np.asarray(places, float), 0, self.count - 1)
        low = np.minimum(np.floor(places).astype(int), max(self.count - 2, 0))
        high = np.minimum(low + 1, self.count - 1)
        part = places - low
        new = Controls(len(places))
        for k in CHANNELS:
            x = getattr(self, k)
            if k in TURNS:
                y = m.mix(x[low], x[high], part)
            else:
                p = part.reshape((-1,) + (1,) * (x.ndim - 1))
                y = x[low] * (1 - p) + x[high] * p
            setattr(new, k, y)
        return new

    def mixed(self, other, share, only=CHANNELS):
        """share 0: self, 1: other, one value per frame."""
        share = np.broadcast_to(np.asarray(share, float), (self.count,))
        new = self.copy()
        for k in only:
            a, b = getattr(self, k), getattr(other, k)
            if k in TURNS:
                y = m.mix(a, b, share)
            else:
                p = share.reshape((-1,) + (1,) * (a.ndim - 1))
                y = a * (1 - p) + b * p
            setattr(new, k, y)
        return new

    def blurred(self, width, loop=False, only=CHANNELS):
        new = self.copy()
        for k in only:
            setattr(new, k, (blur_turns if k in TURNS else blur)(getattr(self, k), width, loop))
        return new

    def turned(self, yaw):
        """The whole move turned around the vertical, degrees."""
        r = euler(yaw)
        new = self.copy()
        for k in ("hips", "foot_l", "foot_r", "knee_l", "knee_r"):
            setattr(new, k, m.apply(r, getattr(self, k)))
        for k in ("hips_r", "belly_r", "waist_r", "chest_r", "neck_r", "head_r", "foot_l_r", "foot_r_r"):
            setattr(new, k, r @ getattr(self, k))
        return new

    def moved(self, shift):
        new = self.copy()
        for k in ("hips", "foot_l", "foot_r"):
            setattr(new, k, getattr(self, k) + shift)
        return new

    def mirrored(self):
        s = np.diag([-1.0, 1.0, 1.0])
        new = self.copy()
        for k in CHANNELS:
            other = k
            for a, b in (("clav_", ""), ("hand_", ""), ("elbow_", ""), ("foot_", ""), ("toe_", ""), ("knee_", ""), ("grip_", "")):
                if k.startswith(a):
                    side = k[len(a)]
                    other = a + {"l": "r", "r": "l"}[side] + k[len(a) + 1:]
            x = getattr(self, other)
            setattr(new, k, s @ x @ s if k in TURNS else (x if k.startswith("grip") else x @ s))
        return new


def joined(*parts):
    new = Controls(sum(len(p) for p in parts))
    for k in CHANNELS:
        setattr(new, k, np.concatenate([getattr(p, k) for p in parts]))
    return new


# --- From controls to bones ------------------------------------------------------------

class Rig:
    def __init__(self, body):
        self.body = b = body
        p, i = b.rest_place, b.id
        self.p = {n: p[i[n]] for n in b.names}
        self.spine = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"]
        self.limbs = {}
        for s in "lr":
            for part, a, c, e, bend in (("arm", "upperarm_", "lowerarm_", "hand_", Z), ("leg", "thigh_", "calf_", "foot_", -Z)):
                one, two = self.p[c + s] - self.p[a + s], self.p[e + s] - self.p[c + s]
                self.limbs[part, s] = (np.linalg.norm(one), np.linalg.norm(two), frame(one, bend), frame(two, bend))
        self.fist = {}  # Finger bones of a closed fist in their parents, set by Sources.
        self.ball = {s: self.p["ball_" + s] - self.p["foot_" + s] for s in "lr"}

    def trunk(self, c):
        """Places of the spine bones and shoulders."""
        turns = {"pelvis": c.hips_r, "spine_01": c.belly_r, "spine_02": c.waist_r, "spine_03": c.chest_r,
                 "neck_01": c.neck_r, "Head": c.head_r}
        place = {"pelvis": c.hips}
        for a, b in zip(self.spine, self.spine[1:]):
            place[b] = place[a] + m.apply(turns[a], self.p[b] - self.p[a])
        for s in "lr":
            turns["clavicle_" + s] = c.chest_r @ getattr(c, "clav_" + s)
            place["clavicle_" + s] = place["spine_03"] + m.apply(c.chest_r, self.p["clavicle_" + s] - self.p["spine_03"])
            place["upperarm_" + s] = place["clavicle_" + s] + m.apply(turns["clavicle_" + s], self.p["upperarm_" + s] - self.p["clavicle_" + s])
            place["thigh_" + s] = c.hips + m.apply(c.hips_r, self.p["thigh_" + s] - self.p["pelvis"])
        return turns, place

    def limb(self, part, s, root, goal, hint):
        """Two-bone IK. The hint is where the elbow or knee points. Returns both turns, joint, end, stretch."""
        one, two, rest_one, rest_two = self.limbs[part, s]
        way = goal - root
        far = np.linalg.norm(way, axis=-1)
        full = one + two
        soft = full * 0.985
        # Near full length the limb slows down instead of snapping straight.
        reach = np.where(far > soft, soft + (full * 0.999 - soft) * (1 - np.exp(-(far - soft) / (full * 0.999 - soft))), far)
        # The smallest angle a joint can close: 150 degrees of bend.
        least = np.sqrt(one ** 2 + two ** 2 - 2 * one * two * np.cos(np.radians(30.0)))
        reach = np.maximum(reach, least)
        f = frame(way, -np.asarray(hint))
        near = (one ** 2 - two ** 2 + reach ** 2) / (2 * reach)
        high = np.sqrt(np.maximum(one ** 2 - near ** 2, 0.0))
        joint = root + f[..., 0] * near[..., None] - f[..., 1] * high[..., None]
        end = root + f[..., 0] * reach[..., None]
        upper = self._hinged(joint - root, f)
        lower = self._hinged(end - joint, f)
        return upper @ flip(rest_one), lower @ flip(rest_two), joint, end, far - reach

    @staticmethod
    def _hinged(d, f):
        """Bone along d, turning only around the hinge of f."""
        d = m.unit(d)
        return np.stack([d, np.cross(f[..., 2], d), f[..., 2]], -1)

    def solve(self, c):
        b, n = self.body, len(c)
        turns, place = self.trunk(c)
        self.stretch = {}
        for s in "lr":
            chest = place["spine_03"]
            goal = chest + m.apply(c.chest_r, getattr(c, "hand_" + s))
            hint = m.apply(c.chest_r, getattr(c, "elbow_" + s))
            up, low, _, _, over = self.limb("arm", s, place["upperarm_" + s], goal, hint)
            self.stretch["arm_" + s] = over
            hand = c.chest_r @ getattr(c, f"hand_{s}_r")
            # Half of the turn of the hand happens in the forearm, as in a real one.
            axis = m.unit(self.p["hand_" + s] - self.p["lowerarm_" + s])
            q = m.quaternion(flip(low) @ hand)
            twist = 2 * np.arctan2((q[:, :3] * axis).sum(1), q[:, 3])
            twist = (twist + np.pi) % (2 * np.pi) - np.pi
            twist = np.unwrap(twist)
            self.stretch["twist_" + s] = np.degrees(twist)
            # No forearm turns further than about 90 degrees; the hand gives way.
            most = np.radians(95.0)
            calm = np.where(np.abs(twist) > most * 0.75, np.sign(twist) * most * (0.75 + 0.25 * np.tanh((np.abs(twist) / most - 0.75) / 0.25)), twist)
            hand = hand @ m.about(axis, calm - twist)
            twist = calm
            # The shoulder keeps only a part of the turn of the upper arm: skin there tears first.
            axis_up = m.unit(self.p["lowerarm_" + s] - self.p["upperarm_" + s])
            q = m.quaternion(flip(turns["clavicle_" + s]) @ up)
            turn = np.unwrap((2 * np.arctan2((q[:, :3] * axis_up).sum(1), q[:, 3]) + np.pi) % (2 * np.pi) - np.pi)
            up = up @ m.about(axis_up, -np.radians(50.0) * np.tanh(turn * 0.45 / np.radians(50.0)))
            turns["upperarm_" + s], turns["lowerarm_" + s] = up, low @ m.about(axis, twist * 0.5)
            turns["hand_" + s] = hand
            up, low, _, _, over = self.limb("leg", s, place["thigh_" + s], getattr(c, "foot_" + s), getattr(c, "knee_" + s))
            self.stretch["leg_" + s] = over
            foot = getattr(c, f"foot_{s}_r")
            turns["thigh_" + s], turns["calf_" + s], turns["foot_" + s] = up, low, foot
            turns["ball_" + s] = foot @ getattr(c, "toe_" + s)
        local = np.zeros((n, len(b.names), 3, 3))
        world = np.zeros_like(local)
        for i, name in enumerate(b.names):
            p = b.parent[i]
            if name in turns:
                world[:, i] = turns[name] @ b.rest_turn[i]
            elif name[:5] in ("index", "middl", "ring_", "pinky", "thumb") and "leaf" not in name:
                world[:, i] = world[:, p] @ self._finger(name, getattr(c, "grip_" + name[-1]), getattr(c, "thumb_" + name[-1], None))
            else:
                world[:, i] = (world[:, p] if p >= 0 else I) @ (flip(b.rest_turn[p]) @ b.rest_turn[i] if p >= 0 else b.rest_turn[i])
            local[:, i] = (flip(world[:, p]) if p >= 0 else I) @ world[:, i]
        return m.Pose(b, c.hips.copy(), local)

    def _finger(self, name, grip, thumb):
        """grip: [curl, spread flat]. 0 is a straight hand, 1 a closed fist. thumb: 1 where it stands out of the fist."""
        b, i = self.body, self.body.id[name]
        curl = grip[:, 0] * (1.0 - grip[:, 1] if name.startswith("index") else 1.0)
        if thumb is not None and name.startswith("thumb"):
            curl = curl * (1.0 - thumb)
        open_hand = flip(b.rest_turn[b.parent[i]]) @ b.rest_turn[i]
        n = len(grip)
        return m.mix(np.tile(open_hand, (n, 1, 1)), np.tile(self.fist[name], (n, 1, 1)), curl)


# --- From bones to controls ------------------------------------------------------------

def taken(rig, turns, places, names):
    """Controls of a clip that already lives on the library's skeleton. turns, places: world, per node."""
    i = {n: k for k, n in enumerate(names)}
    b = rig.body
    change = {n: turns[:, i[n]] @ b.rest_turn[b.id[n]].T for n in b.names if n in i}
    c = Controls(len(turns))
    c.hips = places[:, i["pelvis"]].copy()
    c.hips_r, c.belly_r, c.waist_r, c.chest_r = [change[n] for n in rig.spine[:4]]
    c.neck_r, c.head_r = change["neck_01"], change["Head"]
    for s in "lr":
        setattr(c, "clav_" + s, flip(c.chest_r) @ change["clavicle_" + s])
        setattr(c, "hand_" + s, m.apply(flip(c.chest_r), places[:, i["hand_" + s]] - places[:, i["spine_03"]]))
        # The elbow points away from where the forearm bends to.
        a, e, h = [places[:, i[n + s]] for n in ("upperarm_", "lowerarm_", "hand_")]
        setattr(c, "elbow_" + s, m.apply(flip(c.chest_r), _hint(a, e, h, -m.apply(change["upperarm_" + s], Z))))
        setattr(c, f"hand_{s}_r", flip(c.chest_r) @ change["hand_" + s])
        a, e, h = [places[:, i[n + s]] for n in ("thigh_", "calf_", "foot_")]
        setattr(c, "knee_" + s, _hint(a, e, h, m.apply(change["thigh_" + s], Z)))
        setattr(c, "foot_" + s, h.copy())
        setattr(c, f"foot_{s}_r", change["foot_" + s])
        setattr(c, "toe_" + s, flip(change["foot_" + s]) @ change["ball_" + s])
        setattr(c, "grip_" + s, np.tile([1.0, 0.0], (len(turns), 1)))
    return c


def _hint(a, joint, end, straight):
    way = m.unit(end - a)
    out = joint - a
    out = out - way * (out * way).sum(-1, keepdims=True)
    size = np.linalg.norm(out, axis=-1, keepdims=True)
    part = np.clip((size - 0.01) / 0.05, 0, 1)
    return m.unit(out) * part + m.unit(straight) * (1 - part)


def on_floor(rig, c, hands=True):
    """Lifts feet and hands of a library clip or capture that dip into the floor."""
    c = c.copy()
    for s in "lr":
        foot, turn = getattr(c, "foot_" + s), getattr(c, f"foot_{s}_r")
        ball = rig.ball[s]
        heel = np.array([0, -rig.p["ball_" + s][1], -0.225]) + ball
        low = np.minimum((foot + m.apply(turn, ball))[:, 1] - rig.p["ball_" + s][1], (foot + m.apply(turn, heel))[:, 1])
        foot[:, 1] += blur(np.maximum(-low, 0), 1.0) + np.maximum(-low - blur(np.maximum(-low, 0), 1.0), 0)
    if hands:
        b = rig.body
        for _ in range(2):
            _, places = rig.solve(c).world()
            for s in "lr":
                tips = [b.id[n] for n in b.names if n.endswith("_" + s) and ("_03_" in n or "_01_" in n) and n[:5] in ("index", "middl", "ring_", "pinky", "thumb")]
                low = np.minimum(places[:, tips, 1].min(1) - 0.012, places[:, b.id["hand_" + s], 1] - 0.035)
                up = np.maximum(-low, 0)
                up = np.maximum(blur(up, 1.0), up)
                hand = getattr(c, "hand_" + s)
                hand += m.apply(flip(c.chest_r), up[:, None] * Y)
    return c


# --- Hand-made moves -------------------------------------------------------------------

def curve(times, values, frames, loop=0):
    """Smooth curve through sparse keys, easing at every turning point, never overshooting (PCHIP)."""
    t, v = np.asarray(times, float), np.asarray(values, float)
    if len(t) == 1:
        return np.repeat(v, len(frames), 0)
    if loop:
        t = np.concatenate([t[:-1] - loop, t[:-1], t[:-1] + loop, [t[0] + 2 * loop]])
        v = np.concatenate([v[:-1], v[:-1], v[:-1], v[:1]])
    h = np.diff(t)[:, None]
    slope = np.diff(v, axis=0) / h
    d = np.zeros_like(v)
    same = slope[1:] * slope[:-1] > 0
    w1, w2 = 2 * h[1:] + h[:-1], h[1:] + 2 * h[:-1]
    with np.errstate(divide="ignore", invalid="ignore"):
        inner = (w1 + w2) / (w1 / slope[:-1] + w2 / slope[1:])
    d[1:-1] = np.where(same, inner, 0.0)
    x = np.clip(np.asarray(frames, float), t[0], t[-1])
    k = np.clip(np.searchsorted(t, x, side="right") - 1, 0, len(t) - 2)
    u = ((x - t[k]) / (t[k + 1] - t[k]))[:, None]
    hh = h[k]
    return ((1 + 2 * u) * (1 - u) ** 2 * v[k] + u * (1 - u) ** 2 * hh * d[k]
            + u * u * (3 - 2 * u) * v[k + 1] + u * u * (u - 1) * hh * d[k + 1])


# Fighting stance: left side to the opponent, weight on both feet, fists at the chin.
STANCE = dict(
    hips=(-0.02, 0.845, -0.03), hr=(-48, 6, 0), ch=(-36, 14, 2), hd=(-6, 6, 0),
    lh=(0.02, 0.17, 0.40), rh=(-0.05, 0.16, 0.26), le=(0.55, -1, 0.1), re=(-0.6, -1, -0.1),
    lp=(-1, -0.15, -0.3), rp=(1, -0.15, -0.3), ld=(0, 1, 0, 0), rd=(0, 1, 0, 0), lg=(1, 0), rg=(1, 0),
    lf=(0.09, 0, 0.30, -18, 0, 0), rf=(-0.13, 0, -0.22, -62, 16, 0), lk=(0, 0, 0, 0), rk=(0, 0, 0, 0), lc=(0, 0), rc=(0, 0),
    rs=(0, 1, 0, 0), ls=(0, 1, 0, 0), lt=(0.4, 0), gp=(0.6, 0),
)
# Frames each part comes after the hips: the blow travels up the body.
LAG = dict(hr=0, hips=0, ch=1, hd=1)


def _wrist(turn, axis, before):
    """Splits a hand's turn against the forearm into twist and bend, inside what a wrist can do."""
    q = m.quaternion(turn)
    q = q * (1 if q[3] >= 0 else -1)
    twist = 2 * np.arctan2(q[:3] @ axis, q[3])
    bend = m.vector(m.about(axis, -twist) @ turn)
    if abs(twist) > np.radians(140) and twist * before < 0:
        twist = -twist
    size = np.linalg.norm(bend)
    return np.clip(twist, *np.radians([-92.0, 92.0])), bend * min(1.0, np.radians(68.0) / max(size, 1e-6))


def _aimed(low, along, side, before):
    """Turn of a hand whose fist holds a stick along `along`: of all ways around the stick the one that is
    easiest for the wrist and near the one before. low: turn of the forearm. Returns bend and twist."""
    axis = m.unit(X * side)
    line = STICK[0] * side * X + STICK[1] * Z
    angles = np.radians(np.arange(0, 360, 5.0))
    hands = m.about(np.tile(along, (len(angles), 1)), angles) @ m.between(line, along)
    q = m.quaternion(low.T @ hands)
    q = q * np.where(q[:, 3:] < 0, -1.0, 1.0)
    twist = 2 * np.arctan2(q[:, 0] * axis[0], q[:, 3])
    twist = (twist + np.pi) % (2 * np.pi) - np.pi
    bend = m.vector(m.about(np.tile(axis, (len(angles), 1)), -twist) @ (low.T @ hands))
    size = np.linalg.norm(bend, axis=1)
    cost = (twist / np.radians(75)) ** 2 + (size / np.radians(48)) ** 2 + 30 * (np.abs(twist) > np.radians(92)) + 30 * (size > np.radians(68))
    if before is not None:
        far = np.sqrt(((bend - before[:3]) ** 2).sum(1) + (twist - before[3]) ** 2)
        cost = cost + (far / np.radians(22)) ** 2
    k = int(np.argmin(cost))
    return np.append(bend[k] * min(1.0, np.radians(70.0) / max(size[k], 1e-6)), np.clip(twist[k], *np.radians([-95.0, 95.0])))


def around_stick(low, along, side, loop, own=None, share=None):
    """Bend and twist for every frame. own, share: what the hand does without a stick, and how much it holds one."""
    values, before = [], None
    for _ in range(2 if loop else 1):
        values = []
        for f in range(len(low)):
            v = _aimed(low[f], along[f], side, before)
            if share is None or share[f] > 0:
                before = v
            values.append(v)
    values = np.array(values)
    if share is not None:
        values = own * (1 - share[:, None]) + values * share[:, None]
    if loop:
        values[-1] = values[0]
    return blur(values, 0.8, loop)


def _planted(xz, y, keys, frames):
    """A foot on the ground stays where its key puts it; the way is made in the air."""
    down = y < 0.004
    out = xz.copy()
    starts = [i for i in range(len(down)) if down[i] and (i == 0 or not down[i - 1])]
    dense = len(keys) > len(frames) * 0.8
    if dense or not starts:
        return xz
    shift = np.zeros_like(xz)
    known = np.zeros(len(xz), bool)
    for a in starts:
        b = a
        while b + 1 < len(down) and down[b + 1]:
            b += 1
        inside = [np.array(v)[[0, 2]] for f, v in keys if a <= f <= b and v[1] == 0]
        want = xz[0] if a == 0 else xz[-1] if b == len(down) - 1 else inside[0] if inside else xz[(a + b) // 2]
        shift[a:b + 1] = want - xz[a:b + 1]
        known[a:b + 1] = True
    at = np.flatnonzero(known)
    for k in range(2):
        shift[:, k] = np.interp(np.arange(len(xz)), at, shift[at, k])
    return out + shift


def keyed(rig, keys, base=None, loop=False, lag=None):
    """keys: [(frame, {control: value})]. A control keeps its own keys; what is missing is not a key.

    hips            place of the pelvis
    hr, ch, hd      turns of hips, chest, head in the world: yaw, pitch, roll in degrees
    lh, rh          wrist, in the space of the chest; ("w", x, y, z) is a place in the world
    le, re          where the elbow points, space of the chest
    lp, rp          where the palm looks, space of the chest; ("w", x, y, z) in the world
    ld, rd          direction of the hand x, y, z in the chest, and how much of it (0: along the forearm)
    ls, rs          direction of a held stick in the world, and how much of it
    lt              the left hand on the stick of the right one: how far from it towards the tip, and how much
    gp              where the right fist holds it, seen from its lower end, in metres (the 0 behind it is not used)
    lc, rc          shoulder: raised, forward, in degrees (added to the automatic reach)
    lg, rg          fist 0..1, stretched index finger 0..1
    lf, rf          ball of the foot x, y, z in the world, then yaw, heel up (minus: toes up), roll
    lk, rk          where the knee points x, y, z in the world, and how much of it (0: with the foot)
    """
    base = dict(STANCE, **(base or {}))
    # "easy": the fist around a stick turns as the wrist likes it best, palms in keys do not count.
    easy = base["rp"] == "easy"
    if easy:
        base["rp"] = STANCE["rp"]
    lag = LAG if lag is None else lag
    last = keys[-1][0]
    frames = np.arange(last + 1.0)
    tracks = {k: [] for k in base}
    for f, change in keys:
        for k, v in change.items():
            assert k in tracks, k
            if isinstance(v, str):
                continue
            tracks[k].append((f, v))
    for k, v in base.items():
        if not tracks[k] or tracks[k][0][0] > 0:
            tracks[k].insert(0, (0, v))
        if loop and tracks[k][-1][0] < last:
            tracks[k].append((last, tracks[k][0][1]))

    def run(k, values=None):
        times = [f for f, _ in tracks[k]]
        values = [v for _, v in tracks[k]] if values is None else values
        late = lag.get(k, 0)
        if late and not loop:
            # Ends stay in place, so that clips still fit together.
            shift = late * np.clip(np.minimum(frames, last - frames) / 4.0, 0, 1)
            return curve(times, values, frames - shift)
        return curve(times, values, frames - late, last if loop else 0)

    n = len(frames)
    c = Controls(n)
    c.hips = run("hips")
    c.hips_r, c.chest_r, c.head_r = [euler(*run(k).T) for k in ("hr", "ch", "hd")]
    c.belly_r, c.waist_r = m.mix(c.hips_r, c.chest_r, np.full(n, 0.33)), m.mix(c.hips_r, c.chest_r, np.full(n, 0.67))
    c.neck_r = m.mix(c.chest_r, c.head_r, np.full(n, 0.5))
    c.clav_l = c.clav_r = np.tile(I, (n, 1, 1))
    _, place = rig.trunk(c)

    def in_chest(k, direction=False):
        values = []
        for f, v in tracks[k]:
            if v[0] == "w":
                f = int(min(f, last))
                weight = v[4:]
                v = np.array(v[1:4], float) - (0 if direction else place["spine_03"][f])
                v = np.concatenate([m.apply(c.chest_r[f].T, v), weight])
            values.append(np.asarray(v, float))
        return run(k, values)

    for s in "rl":
        side = 1.0 if s == "l" else -1.0
        hand = in_chest(s + "h")
        setattr(c, "hand_" + s, hand)
        setattr(c, "elbow_" + s, in_chest(s + "e", True))
        # The shoulder goes with the hand: forward in a punch, up in a high reach.
        root = rig.p["upperarm_" + s] - rig.p["spine_03"]
        way = hand - root
        size = np.linalg.norm(way, axis=1)
        part = smooth_step((size / (rig.limbs["arm", s][0] * 2) - 0.45) / 0.55)
        way = m.unit(way)
        extra = run(s + "c")
        lift = np.clip(way[:, 1], -0.35, 1.0) * 24 * part + extra[:, 0]
        ahead = np.clip(way[:, 2], -0.6, 1.0) * 22 * part + extra[:, 1]
        setattr(c, "clav_" + s, m.about(Y, -side * np.radians(ahead)) @ m.about(Z, side * np.radians(lift)))
        grip = run(s + "g")
        setattr(c, "grip_" + s, grip)
        # Hands: along the forearm, palm as asked.
        _, spot = rig.trunk(c)
        goal = spot["spine_03"] + m.apply(c.chest_r, hand)
        _, _, joint, end, _ = rig.limb("arm", s, spot["upperarm_" + s], goal, m.apply(c.chest_r, getattr(c, "elbow_" + s)))
        _, low, _, _, _ = rig.limb("arm", s, spot["upperarm_" + s], goal, m.apply(c.chest_r, getattr(c, "elbow_" + s)))
        low = flip(c.chest_r) @ low
        fore = m.apply(flip(c.chest_r), m.unit(end - joint))
        want, palm, stick = in_chest(s + "d", True), in_chest(s + "p", True), run(s + "s")
        # Only the keys are aimed; between them the turn of the forearm and the bend of the wrist are
        # eased, so that a hand never flips over.
        moments = sorted({int(min(round(f), last)) for k in "pdsheg" for f, _ in tracks[s + k]} | {0, last})
        axis = m.unit(rig.p["hand_" + s] - rig.p["lowerarm_" + s])
        values, before = [], 0.0
        for f in moments:
            d = m.unit(fore[f] * (1 - want[f, 3]) + m.unit(want[f, :3]) * want[f, 3])
            aim = frame(d, palm[f]) @ frame(side * X, -Y).T
            if stick[f, 3] > 0:
                along = c.chest_r[f].T @ m.unit(stick[f, :3])
                held = frame(along, palm[f]) @ frame(STICK[0] * side * X + STICK[1] * Z, -Y).T
                aim = m.mix(aim, held, stick[f, 3])
            twist, bend = _wrist(low[f].T @ aim, axis, before)
            if stick[f, 3] == 1:
                real = c.chest_r[f] @ low[f] @ m.about(axis, twist) @ m.from_vector(bend) @ (STICK[0] * side * X + STICK[1] * Z)
                off = np.degrees(np.arccos(np.clip(real @ m.unit(stick[f, :3]), -1, 1)))
                if off > 12:
                    c.notes.append(f"stick {off:.0f} off at {f}")
            values.append(np.append(bend, twist))
            before = twist
        if loop:
            values[-1] = values[0]
        eased = curve(moments, values, frames, last if loop else 0)
        if easy and stick[:, 3].max() > 0:
            along = m.apply(flip(c.chest_r), m.unit(stick[:, :3]))
            eased = around_stick(low, along, side, loop, eased, np.clip(stick[:, 3], 0, 1))
        turn = low @ m.about(axis, eased[:, 3]) @ m.from_vector(eased[:, :3])
        setattr(c, f"hand_{s}_r", turn)
        on = run("lt")
        if easy and s == "l" and on[:, 1].max() > 0:
            _second_hand(rig, c, on, loop)

        f = run(s + "f")
        f[:, [0, 2]] = _planted(f[:, [0, 2]], f[:, 1], tracks[s + "f"], frames)
        foot = euler(f[:, 3]) @ euler(0, f[:, 4]) @ m.about(Z, np.radians(f[:, 5]))
        ball = f[:, :3].copy()
        ball[:, 1] += rig.p["ball_" + s][1]
        heel = rig.ball[s] * [0, 0, 0] + np.array([0, -rig.p["ball_" + s][1], -0.225])
        low = ball[:, 1] + m.apply(foot, heel)[:, 1]
        ball[:, 1] += np.maximum(-low, 0.0)
        setattr(c, "foot_" + s, ball - m.apply(foot, rig.ball[s]))
        setattr(c, f"foot_{s}_r", foot)
        # Toes stay flat on the ground while the heel lifts.
        flat = np.clip(1.0 - f[:, 1] / 0.06, 0.0, 1.0) * np.clip(f[:, 4], 0.0, 60.0)
        setattr(c, "toe_" + s, m.about(X, -np.radians(flat)))
        ahead = m.apply(euler(f[:, 3] + side * 6), Z) + Y * 0.45
        want = run(s + "k")
        setattr(c, "knee_" + s, m.unit(ahead) * (1 - want[:, 3:]) + m.unit(want[:, :3]) * want[:, 3:])
    if easy:
        # For the engine: where the fist holds the stick, and how much the left hand does.
        c.stick = np.stack([run("gp")[:, 0], np.clip(run("lt")[:, 1], 0, 1)], 1)
    return c


def _second_hand(rig, c, on, loop):
    """The left fist closes around the stick in the right one. on: how far along it, and how much."""
    line = STICK[0] * X + STICK[1] * Z
    middle = np.array([GRIP[0], -GRIP[1], 0.0])
    along = m.apply(c.hand_r_r, line * [-1, 1, 1])
    spot = c.hand_r + m.apply(c.hand_r_r, middle * [-1, 1, 1]) + along * on[:, :1]
    share = np.clip(on[:, 1], 0, 1)
    wrist = spot - m.unit(spot) * GRIP[0]
    root = rig.p["upperarm_l"] - rig.p["spine_03"]
    for _ in range(3):
        shoulder = m.apply(c.clav_l, rig.p["upperarm_l"] - rig.p["clavicle_l"]) + rig.p["clavicle_l"] - rig.p["spine_03"]
        _, low, _, _, _ = rig.limb("arm", "l", shoulder, wrist, c.elbow_l)
        v = around_stick(low, along, 1.0, loop)
        turn = low @ m.about(X, v[:, 3]) @ m.from_vector(v[:, :3])
        wrist = spot - m.apply(turn, middle)
    c.hand_l = c.hand_l * (1 - share[:, None]) + wrist * share[:, None]
    c.hand_l_r = m.mix(c.hand_l_r, turn, share)
    c.grip_l = c.grip_l * (1 - share[:, None]) + np.array([1.0, 0.0]) * share[:, None]
    over = np.linalg.norm(wrist - shoulder, axis=1) - rig.limbs["arm", "l"][0] - rig.limbs["arm", "l"][1]
    if (over * (share > 0.9)).max() > 0.0:
        c.notes.append(f"left hand {100 * over.max():.0f} cm short at {int((over * (share > 0.9)).argmax())}")


# --- Follow-through ----------------------------------------------------------------------

def _spring(push, hertz, damping, loop):
    """A weight on a spring that `push` [frame, 3] shakes: it comes late, swings past and settles."""
    w = 2 * np.pi * hertz / 60.0
    x, v, out = np.zeros(3), np.zeros(3), []
    for p in (np.concatenate([push[:-1]] * 3 + [push[:1]]) if loop else push):
        v = v + (-w * w * x - 2 * damping * w * v - p)
        x = x + v
        out.append(x)
    return np.array(out)[-len(push):]


def _limited(x, most):
    size = np.linalg.norm(x, axis=-1, keepdims=True)
    return x * most * np.tanh(size / most) / np.maximum(size, 1e-9)


def followed(rig, c, free="lr", amount=1.0, loop=False):
    """Head and free hands come after the body and swing out, as loose weights do."""
    n = len(c)
    if n < 8 or amount <= 0:
        return c
    c = c.copy()
    _, place = rig.trunk(c)

    def second(x):
        if loop:
            x = np.concatenate([x[-3:-1], x, x[1:3]])
            return blur(np.gradient(np.gradient(x, axis=0), axis=0), 0.8)[2:-2]
        return blur(np.gradient(np.gradient(x, axis=0), axis=0), 0.8)

    turn = np.concatenate([np.zeros((1, 3)), np.cumsum(m.vector(c.chest_r[1:] @ flip(c.chest_r[:-1])), 0)])
    if loop:
        turn = turn - np.linspace(0, 1, n)[:, None] * turn[-1]
    edge = np.arange(n)
    calm = np.ones(n) if loop else smooth_step(np.minimum(edge, n - 1 - edge) / 5.0)
    nod = second(place["neck_01"]) @ np.array([[0, 0, 0], [1.5, 0, 0], [-1.2, 0, 0.0]])
    head = _limited(_spring(second(turn) * 0.55 - nod, 3.4, 0.38, loop), 0.24) * amount * calm[:, None]
    c.head_r = m.from_vector(head) @ c.head_r
    c.neck_r = m.from_vector(head * 0.5) @ c.neck_r
    for s in free:
        shake = m.apply(flip(c.chest_r), second(place["upperarm_" + s]))
        hand = _limited(_spring(shake * 0.55, 3.0, 0.42, loop), 0.05) * amount * calm[:, None]
        setattr(c, "hand_" + s, getattr(c, "hand_" + s) + hand)
    return c
