"""Reads the clips of the Universal Animation Library and the CMU captures as Controls. Results are kept in memory."""
import os
from functools import lru_cache
import numpy as np
import motion as m
from rig import taken

OLD = {"hips": "pelvis", "spine.001": "spine_01", "spine.002": "spine_02", "spine.003": "spine_03", "neck": "neck_01",
       "head": "Head"}
CMU = {"pelvis": "Hips", "spine_01": "LowerBack", "spine_02": "Spine", "spine_03": "Spine1", "neck_01": "Neck1", "Head": "Head"}
for _s, _side in (("l", "Left"), ("r", "Right")):
    for _a, _b in {"shoulder": "clavicle", "upper_arm": "upperarm", "forearm": "lowerarm", "hand": "hand", "thigh": "thigh",
                   "shin": "calf", "foot": "foot", "toe": "ball"}.items():
        OLD[f"{_a}.{_s.upper()}"] = f"{_b}_{_s}"
    for _f in ("index", "middle", "ring", "pinky", "thumb"):
        for _k in "123":
            OLD[f"{'' if _f == 'thumb' else 'f_'}{_f}.0{_k}.{_s.upper()}"] = f"{_f}_0{_k}_{_s}"
    for _a, _b in {"clavicle": "Shoulder", "upperarm": "Arm", "lowerarm": "ForeArm", "hand": "Hand", "thigh": "UpLeg",
                   "calf": "Leg", "foot": "Foot", "ball": "ToeBase"}.items():
        CMU[f"{_a}_{_s}"] = _side + _b
NEXT = {"upperarm": "lowerarm", "lowerarm": "hand", "thigh": "calf", "calf": "foot"}


class Sources:
    def __init__(self, rig, first, second, captures):
        """Paths of both library files and the folders to look for captures in."""
        self.rig, self.files, self.captures = rig, (first, second), captures
        self.library = [m.Gltf(p) for p in self.files]
        g = self.library[0]
        turns, _ = g.play("Punch_Jab", 60.0)
        names = [OLD.get(n.replace("DEF-", ""), n) for n in g.names]
        for i, n in enumerate(names):
            if n[:5] in ("index", "middl", "ring_", "pinky", "thumb"):
                rig.fist[n] = turns[0, g.parent[i]].T @ turns[0, i]

    @lru_cache(None)
    def clip(self, name):
        """A clip of the library, 60 frames a second."""
        g = next(g for g in self.library if name in g.moves())
        turns, places = g.play(name, 60.0)
        names = [OLD.get(n.replace("DEF-", ""), n) for n in g.names]
        return taken(self.rig, turns, places, names)

    @lru_cache(None)
    def capture(self, trial):
        """A CMU trial, 60 frames a second. Its first frame is a T-pose."""
        path = next(f"{d}/{trial}.bvh" for d in self.captures if os.path.exists(f"{d}/{trial}.bvh"))
        names, _, turns, places, rate = m.bvh(path, 1.0)
        i = {n: k for k, n in enumerate(names)}
        b = self.rig.body
        rest_turn, rest_place = turns[0], places[0]
        step = int(round(rate / 60.0))
        turns, places = turns[1::step], places[1::step]
        size = (self.rig.p["thigh_l"][1] - self.rig.p["foot_l"][1]) / (rest_place[i["LeftUpLeg"], 1] - rest_place[i["LeftFoot"], 1])
        world = np.zeros((len(turns), len(b.names), 3, 3))
        spot = np.zeros((len(turns), len(b.names), 3))
        for k, name in enumerate(b.names):
            p = b.parent[k]
            if name in CMU:
                j = i[CMU[name]]
                part, _, s = name.partition("_")
                line = np.eye(3)
                if part in NEXT:
                    other = f"{NEXT[part]}_{s}"
                    line = m.between(self.rig.p[other] - self.rig.p[name], rest_place[i[CMU[other]]] - rest_place[j])
                world[:, k] = turns[:, j] @ rest_turn[j].T @ line @ b.rest_turn[k]
            else:
                world[:, k] = (world[:, p] @ b.rest_turn[p].T if p >= 0 else np.eye(3)) @ b.rest_turn[k]
            spot[:, k] = spot[:, p] + m.apply(world[:, p], b.t[k]) if p >= 0 else b.t[k]
            if name == "pelvis":
                # The hips of the capture sit at the hip joints, ours a little lower and behind.
                hips = places[:, i["LeftUpLeg"]] / 2 + places[:, i["RightUpLeg"]] / 2
                middle = (self.rig.p["thigh_l"] + self.rig.p["thigh_r"]) / 2 - self.rig.p["pelvis"]
                spot[:, k] = hips * size - m.apply(world[:, k] @ b.rest_turn[k].T, middle)
        low = np.percentile(np.minimum(spot[:, b.id["ball_l"], 1], spot[:, b.id["ball_r"], 1]), 10)
        spot[..., 1] -= low - 0.015
        return taken(self.rig, world, spot, b.names)
