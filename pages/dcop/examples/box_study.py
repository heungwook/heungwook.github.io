"""A synthetic crop, completion mask and one-to-one comparison. Python 3.9+."""
import json


def target(label, xyxy, crop):
    x0, y0, x1, y1 = xyxy
    left, top, side = crop
    if side <= 0:
        raise ValueError("empty crop")

    def unit(offset):
        return round(min(1, max(0, offset / side)) * 1000)

    box = [unit(y0 - top), unit(x0 - left),
           unit(y1 - top), unit(x1 - left)]
    if box[0] >= box[2] or box[1] >= box[3]:
        return None
    return {"label": label, "box": box}


def answer_labels(prompt_ids, full_ids):
    n = len(prompt_ids)
    if n >= len(full_ids) or full_ids[:n] != prompt_ids:
        raise ValueError("check the rendered prompt prefix")
    return [-100] * n + full_ids[n:]
# ---
def iou(a, b):
    def area(box):
        y0, x0, y1, x1 = box
        return max(0, y1 - y0) * max(0, x1 - x0)

    overlap = area([max(a[0], b[0]), max(a[1], b[1]),
                    min(a[2], b[2]), min(a[3], b[3])])
    union = area(a) + area(b) - overlap
    return overlap / union if union else 0.0


def pairs(left, right, minimum, compare_labels=True):
    candidates = []
    for i, a in enumerate(left):
        for j, b in enumerate(right):
            if compare_labels and a["label"] != b["label"]:
                continue
            score = iou(a["box"], b["box"])
            if score >= minimum:
                candidates.append((-score, i, j))

    used_left, used_right, matches = set(), set(), []
    for _, i, j in sorted(candidates):
        if i not in used_left and j not in used_right:
            used_left.add(i)
            used_right.add(j)
            matches.append((i, j))
    return matches
# ---
if __name__ == "__main__":
    window = (400, 120, 400)
    r = target("R", (520, 330, 580, 390), window)
    b = target("B", (440, 200, 500, 260), window)
    assert r["box"] == [525, 300, 675, 450]
    assert target("Z", (0, 0, 5, 5), window) is None
    assert answer_labels([1, 9], [1, 9, 5, 2]) == [-100, -100, 5, 2]

    left = [r, b]
    right = [
        target("R", (532, 330, 592, 390), window),
        target("R", (534, 330, 594, 390), window),
        dict(b, label="E"),
    ]
    matched = pairs(left, right, minimum=0.6)
    assert matched == [(0, 0)]
    assert len(pairs(left, right, 0.6, compare_labels=False)) == 2
    union = len(left) + len(right) - len(matched)
    print(json.dumps([r], separators=(",", ":")))
    print("IoU = %.3f" % iou(r["box"], right[0]["box"]))
    print("agreement =", len(matched) / union)
