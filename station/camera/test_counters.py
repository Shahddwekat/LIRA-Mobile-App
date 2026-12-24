"""Quick checks of the rep counting with made-up angles:  python test_counters.py"""

from counters import Counter


def run(ex, frames, dt=0.1):
    c = Counter(ex)
    t = 0.0
    for knee, hip in frames:
        c.update(knee, hip, now=t)
        t += dt
    return c


def squat_rep(depth):
    down = [170 - i * (170 - depth) / 10 for i in range(11)]
    return [(k, 170) for k in down + down[::-1]]


def test_squat():
    c = run("squat", squat_rep(100) * 3)
    assert c.reps == 3, c
    c = run("squat", squat_rep(130))  # too shallow
    assert c.reps == 0 and c.feedback == "not_deep_enough", c


def test_sit_to_stand():
    sit, stand = (90, 95), (170, 172)
    c = run("sit_to_stand", [sit] * 5 + [(130, 140)] * 3 + [stand] * 5 + [sit] * 5 + [stand] * 5)
    assert c.reps == 2, c


def test_full_stand():
    c = run("full_stand", [(175, 175)] * 31 + [(150, 160)] * 5 + [(175, 175)] * 11)
    assert 3.9 < c.hold_s < 4.2, c.hold_s
    assert 2.9 < c.best_hold_s < 3.1, c.best_hold_s


def test_seated():
    bent, straight = (90, 95), (160, 95)
    c = run("seated", [bent] * 3 + [straight] * 3 + [bent] * 3 + [straight] * 3 + [(160, 170)] * 3)
    assert c.reps == 2, c
    assert c.feedback == "sit_down"


def test_not_visible():
    c = run("squat", [(None, None)] * 3)
    assert c.reps == 0 and c.feedback == "not_visible"


if __name__ == "__main__":
    for name, fn in list(globals().items()):
        if name.startswith("test_"):
            fn()
            print("ok ", name)
