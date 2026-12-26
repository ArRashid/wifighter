"""Multiplies the baked shadows into the pictures and saves them as they go into the model. venv python."""
import sys
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0])
from maps import *
import os

os.makedirs(WORK + "/tex/final", exist_ok=True)
for name in ("face", "skin", "cloth"):
    a = cv2.imread(f"{WORK}/tex/{name}_albedo.png").astype(np.float32) / 255
    o = cv2.imread(f"{WORK}/tex/{name}_orm.png").astype(np.float32) / 255
    ao = cv2.imread(f"{WORK}/tex/ao_{name}.png", 0).astype(np.float32) / 255
    if name == "face":  # the unbaked black outside must not bleed in: a dark line round the neck
        m = cv2.erode(cv2.resize(cv2.imread(f"{WORK}/tex/face_mask.png", 0), ao.shape[::-1], interpolation=cv2.INTER_NEAREST), np.ones((3, 3), np.uint8)) > 0
        ao = spread(ao, m)
    ao = cv2.resize(cv2.GaussianBlur(ao, (0, 0), 1.6), a.shape[1::-1], interpolation=cv2.INTER_CUBIC)
    ao = np.clip(0.12 + ao * 0.98, 0, 1)
    if name == "cloth":  # a raised arm or leg shows what lay in the shade: no black there
        ao = 0.48 + 0.52 * ao
    if name == "face":  # eyes and teeth keep their own light
        s = ao.shape[0]
        ao[: int(s * 0.127), int(s * 0.898):] = np.maximum(ao[: int(s * 0.127), int(s * 0.898):], 0.85)
    soft = 1 - (1 - ao) * (0.55 if name == "kurta" or name == "cloth" else 0.40)
    warm = np.stack([soft ** 1.15, soft ** 1.05, soft ** 0.85], -1) if name != "cloth" else soft[..., None] ** np.array([1.0, 1.0, 0.95])
    o[..., 2] *= ao
    cv2.imwrite(f"{WORK}/tex/final/{name}_albedo.jpg", np.clip(a * warm, 0, 1) * 255, [1, 93])
    cv2.imwrite(f"{WORK}/tex/final/{name}_orm.jpg", np.clip(o, 0, 1) * 255, [1, 90])
    cv2.imwrite(f"{WORK}/tex/final/{name}_normal.jpg", cv2.imread(f"{WORK}/tex/{name}_normal.png"), [1, 95])
for kind in ("normal", "orm"):
    cv2.imwrite(f"{WORK}/tex/final/hair_{kind}.jpg", cv2.imread(f"{WORK}/tex/hair_{kind}.png"), [1, 92])
cv2.imwrite(WORK + "/tex/final/hair_albedo.png", cv2.imread(WORK + "/tex/hair_albedo.png", -1), [cv2.IMWRITE_PNG_COMPRESSION, 9])
print("packed")
