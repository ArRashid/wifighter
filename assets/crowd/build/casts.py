"""The people of the two crowds of Modi Ji: `fans` (Andhbhakt) and `press` (Godi Media). See marchers.py for the words;
new here: shirt instead of kurta, blindfold, shoes, press card and what the hands do (`arms`, see gait._arms)."""
OLD_M, MID_M, YOUNG_M = "old_caucasian_male", "middleage_caucasian_male", "young_caucasian_male"
MID_F, YOUNG_F = "middleage_caucasian_female", "young_caucasian_female"
BLACK, GREYING = (0.018, 0.016, 0.014), (0.30, 0.29, 0.28)
SHOUT = {"expression/units/caucasian/mouth-open": 0.85, "expression/units/caucasian/mouth-corner-puller": 0.7}
TALK = {"expression/units/caucasian/mouth-open": 0.4}
DARK, SAND, BLUE = (0.035, 0.037, 0.045), (0.30, 0.25, 0.17), (0.05, 0.075, 0.15)


def man(**more):
    return dict(dict(male=1, age=0.48, weight=0.45, muscle=0.5, height=0.55, skin=YOUNG_M, tone=(0.56, 0.39, 0.29), wear="kurta", legs="trousers", cap=0,
                     hair=BLACK, pants=(0.62, 0.59, 0.52), shoes=(0.05, 0.03, 0.02)), **more)


def woman(**more):
    return dict(dict(male=0, age=0.5, weight=0.45, muscle=0.42, height=0.52, skin=YOUNG_F, tone=(0.58, 0.40, 0.30), hair=BLACK, shoes=(0.06, 0.03, 0.03)), **more)


def fan(make, arms, bent=0, **more):
    face = dict(SHOUT, **more.pop("face", {}))
    return make(blind=1, how=dict(arms=arms, bent=bent, sway=0.9, lift=more.pop("lift", 1.0)), face=face, **more)


FANS = [
    fan(man, "plate", cloth=(0.62, 0.36, 0.05), moustache=(0.036, 0.0075), skin=MID_M, age=0.6, face={"head/head-square": 0.5}),
    fan(man, "phone", cloth=(0.05, 0.26, 0.27), tone=(0.62, 0.43, 0.32), height=0.68, face={"head/head-rectangular": 0.6}),
    fan(woman, "plate", wear="sari", cloth=(0.42, 0.07, 0.16), border=(0.62, 0.42, 0.08), lift=0.6),
    fan(man, "both", wear="shirt", cloth=(0.55, 0.62, 0.72), pants=BLUE, tone=(0.44, 0.29, 0.21), height=0.7, muscle=0.6),
    fan(man, "plate", cloth=(0.70, 0.67, 0.60), vest=(0.13, 0.17, 0.10), weight=0.8, height=0.44, age=0.68, skin=OLD_M, hair=GREYING, moustache=(0.040, 0.0095),
        face={"head/head-round": 0.9}),
    fan(man, "phone", wear="shirt", cloth=(0.36, 0.05, 0.05), pants=DARK, beard=1, weight=0.55, tone=(0.50, 0.34, 0.25)),
    fan(woman, "both", wear="sari", cloth=(0.10, 0.20, 0.42), border=(0.60, 0.58, 0.50), age=0.56, skin=MID_F, lift=0.6),
    fan(man, "plate", wear="shirt", cloth=(0.12, 0.36, 0.20), pants=SAND, tone=(0.40, 0.26, 0.19), height=0.6, weight=0.32),
    fan(man, "both", cloth=(0.40, 0.24, 0.42), moustache=(0.032, 0.006), age=0.55, skin=MID_M, tone=(0.66, 0.48, 0.36), weight=0.62),
    fan(woman, "phone", wear="sari", cloth=(0.62, 0.50, 0.12), border=(0.05, 0.24, 0.20), height=0.62, tone=(0.50, 0.33, 0.24), lift=0.6),
]
PRESS = [
    # Two reporters in front, then the microphone on its long pole, the camera, two with flashes. The dog is dog.py.
    man(wear="shirt", cloth=(0.55, 0.66, 0.80), pants=DARK, tie=(0.42, 0.03, 0.04), card=1, how=dict(arms="mic", bent=6), foam=(0.75, 0.05, 0.05), tone=(0.62, 0.43, 0.32), height=0.62,
        face=dict(TALK, **{"head/head-rectangular": 0.5})),
    woman(wear="shirt", legs="trousers", cloth=(0.50, 0.06, 0.20), pants=DARK, card=1, how=dict(arms="mic", bent=6, sway=0.8), foam=(0.04, 0.22, 0.65), face=TALK),
    man(wear="shirt", cloth=(0.10, 0.11, 0.13), pants=SAND, how=dict(arms="boom", sway=0.4), headset=1, height=0.72, tone=(0.44, 0.29, 0.21), weight=0.36, face={"head/head-oval": 0.5}),
    man(wear="shirt", cloth=(0.20, 0.27, 0.18), pants=BLUE, vest=(0.32, 0.27, 0.18), how=dict(arms="tv", sway=0.4), beard=1, weight=0.62, height=0.58, face={"chin/chin-width-incr": 0.6}),
    man(wear="shirt", cloth=(0.66, 0.62, 0.55), pants=SAND, vest=(0.10, 0.11, 0.13), card=1, how=dict(arms="photo", bent=10, sway=0.4), age=0.62, skin=MID_M, hair=GREYING, moustache=(0.034, 0.007),
        weight=0.7, height=0.46, face={"head/head-round": 0.7}),
    woman(wear="shirt", legs="trousers", cloth=(0.70, 0.66, 0.60), pants=BLUE, vest=(0.30, 0.10, 0.08), how=dict(arms="photo", bent=4, sway=0.4), height=0.6, tone=(0.50, 0.33, 0.24),
          face={"head/head-oval": 0.4}),
    dict(dog=1),
]
SETS = {"fans": FANS, "press": PRESS}
