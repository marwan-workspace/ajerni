"""Add an early monthly-rent estimate to a market snapshot.

For private research samples from one period, which cannot meet train.py's dated rental gates.
It learns from 80% of the ads and is scored once on the other 20%. The app labels it "early".
Neighborhood rents lean on the sale model's neighborhood price level, so areas
with few or no rental ads still get an estimate.
Only weights and totals are written. No advert rows leave the input files.

    python early_rent.py --input ADS1.csv ADS2.csv --snapshot market.json --out new.json
"""
import argparse, collections, csv, json, math, pathlib
from hashlib import sha256
import numpy as np

from train import FLOORS, TEST_FROM

def load(paths):
    seen = {}
    for path in paths:
        with open(path, encoding="utf-8-sig", newline="") as handle:
            for r in csv.DictReader(handle):
                try:
                    name, area, beds, furnished, price = (
                        r["neighborhood"].strip(), int(float(r["area_sqm"])), int(r["bedrooms"]),
                        r["furnished"].strip().casefold(), float(r["monthly_asking_jod"]))
                except (KeyError, ValueError):
                    continue
                furnished = {"yes": "furnished", "no": "unfurnished"}.get(furnished, furnished)
                floor = FLOORS.get(" ".join((r.get("floor") or "").split()).casefold(), "")
                # Fixed rules, set before any split. Outside 1-20 JOD per square metre, the ad has
                # usually mixed up a monthly and a yearly price.
                if (40 <= area <= 500 and 1 <= beds <= 5 and area >= 30 * beds and 50 <= price <= 3000
                        and 1 <= price / area <= 20 and furnished in ("furnished", "unfurnished")):
                    # same home advertised twice counts once
                    seen[(name, area, beds, furnished, price, floor)] = r.get("observation_date", "")
    return [key[:5] + (day, key[5]) for key, day in seen.items()]


def floor_of(row):
    return row[6] if len(row) > 6 else ""


def keys(row):
    return ["district:" + row[0], "rooms:%d" % row[2], "condition:" + row[3]]


def held_back(row):
    """The unseen 20%. Look-alike homes always land on the same side."""
    group = repr((row[0], row[1], row[2], row[3]))
    return int(sha256(("gp1-8020:" + group).encode()).hexdigest(), 16) % 100 >= TEST_FROM


def price_levels(sale):
    """Each neighborhood's sale price level, relative to the average one."""
    levels = {name: sale["weights"]["district:" + name] for name in sale["segments"]}
    mean = sum(levels.values()) / len(levels)
    return {name: value - mean for name, value in levels.items()}


def fit(rows, levels, district=4, cutoff=.2):
    names = sorted({k for r in rows for k in keys(r)} | {"floor:" + floor_of(r) for r in rows if floor_of(r)})
    matrix = np.array([[1, math.log(r[1] / 150), levels.get(r[0], 0)]
                       + [1.0 * (k in keys(r) or k == "floor:" + floor_of(r)) for k in names] for r in rows])
    target = np.log([r[4] / r[1] for r in rows])  # rent per square metre, as the server multiplies by area
    penalty = np.diag([0, .5, .1] + [district if k.startswith("district:") else 1 for k in names])
    robust = np.ones(len(rows))
    for _ in range(10):
        weights = np.linalg.solve((matrix.T * robust) @ matrix + penalty, (matrix.T * robust) @ target)
        robust = cutoff / np.maximum(cutoff, np.abs(matrix @ weights - target))
    result = dict(zip(["bias", "area", "link"] + names, weights.tolist()))
    link = result.pop("link")
    # Folded into one weight per neighborhood, so the server's formula is unchanged.
    for name, level in levels.items():
        result["district:" + name] = result.get("district:" + name, 0) + link * level
    # Centre the floor weights, so leaving the floor out means "average".
    seen = [result["floor:" + floor_of(r)] for r in rows if floor_of(r)]
    if seen:
        mean = sum(seen) / len(seen)
        result.update({k: v - mean for k, v in result.items() if k.startswith("floor:")})
        result["bias"] += mean
    return result


def predict(weights, row):
    if any(k not in weights for k in keys(row)):
        return None
    detail = weights.get("floor:" + floor_of(row), 0)
    return row[1] * math.exp(weights["bias"] + weights["area"] * math.log(row[1] / 150) + detail
                             + sum(weights[k] for k in keys(row)))


def score(training, sample, levels, weights):
    """(absolute error, log error, baseline error, percent error) per supported ad."""
    out = []
    for row in sample:
        price = predict(weights, row)
        if price:
            # Baseline: the neighborhood's median rent, or the city's when unseen.
            usual = float(np.median([r[4] for r in training if r[0] == row[0]] or [r[4] for r in training]))
            out.append((abs(price - row[4]), abs(math.log(row[4] / price)), abs(usual - row[4]),
                        abs(price - row[4]) / row[4]))
    return out


def segments(sale, weights, training):
    """Every known neighborhood, with the sizes it covers. count is the rental ads behind the model."""
    areas = {name: (g["minArea"], g["maxArea"], g["rooms"]) for name, g in sale["segments"].items()}
    for name in {r[0] for r in training} - set(areas):
        here = [r for r in training if r[0] == name]
        if len(here) >= 20:
            areas[name] = (min(r[1] for r in here), max(r[1] for r in here), sorted({r[2] for r in here}))
    out = {}
    for name, (low, high, offered) in areas.items():
        rooms = [n for n in offered if "rooms:%d" % n in weights]
        if rooms:
            out[name] = dict(count=len(training), minArea=low, maxArea=high, rooms=rooms,
                             conditions=[c for c in ("furnished", "unfurnished") if "condition:" + c in weights])
    return out


def widen(segment, weights):
    """Answer for ordinary homes in every listed neighborhood, also sizes not yet advertised there.
    shortcut: those answers are extrapolated and untested; narrow them again once each area has more ads.
    """
    rooms = set(segment["rooms"]) | {n for n in (1, 2, 3, 4) if "rooms:%d" % n in weights}
    return dict(segment, minArea=min(segment["minArea"], 60), maxArea=max(segment["maxArea"], 250), rooms=sorted(rooms))


def build(rows, sale, folds=5):
    levels = price_levels(sale)
    often = collections.Counter(r[0] for r in rows)
    rows = [r for r in rows if r[0] in levels or often[r[0]] >= 25]
    training = [r for r in rows if not held_back(r)]
    test = [r for r in rows if held_back(r)]
    if len(training) < 100 or len(test) < 20:
        raise ValueError("A rent estimate needs at least 100 training and 20 held-back advertisements")
    order = np.random.default_rng(1).permutation(len(training))

    def cross_check(**settings):
        cases = []
        for fold in range(folds):
            held = set(order[fold::folds].tolist())
            learn = [r for i, r in enumerate(training) if i not in held]
            cases += score(learn, [training[i] for i in sorted(held)], levels, fit(learn, levels, **settings))
        return np.array(cases)

    # Settings and ranges come from the 80% only.
    checks = [(dict(district=d, cutoff=c), cross_check(district=d, cutoff=c)) for d in (1, 4) for c in (.1, .2, .4)]
    settings, cases = min(checks, key=lambda check: check[1][:, 0].mean())
    radius, typical = (float(np.quantile(cases[:, 1], q)) for q in (.8, .5))
    weights = fit(training, levels, **settings)
    errors = np.array(score(training, test, levels, weights))  # the 20%, scored once
    metrics = dict(maeJod=round(float(errors[:, 0].mean()), 2), baselineMaeJod=round(float(errors[:, 2].mean()), 2),
                   medianAbsolutePercent=round(100 * float(np.median(errors[:, 3])), 1),
                   within20Percent=round(100 * float((errors[:, 3] <= .2).mean()), 1),
                   supported=len(errors), testRows=len(test),
                   coveragePercent=round(100 * float((errors[:, 1] <= radius).mean()), 1),
                   typicalCoveragePercent=round(100 * float((errors[:, 1] <= typical).mean()), 1))
    days = sorted({r[5] for r in rows})
    floors = collections.Counter(floor_of(r) for r in training if floor_of(r))
    floors = sorted(f for f, n in floors.items() if n >= 8)
    extras = dict(extras=dict(floor=floors)) if floors else {}
    return dict(**extras, kind="rent", early=True, fromDate=days[0], asOf=days[-1], training=len(training),
                metrics=metrics, radius=radius, typicalRadius=typical,
                weights=weights,
                segments={n: widen(g, weights) for n, g in segments(sale, weights, training).items()})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", nargs="+", required=True)
    parser.add_argument("--snapshot", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    out = pathlib.Path(args.out)
    if out.exists():
        parser.error("choose a new output path")
    snapshot = json.loads(pathlib.Path(args.snapshot).read_text(encoding="utf-8"))
    model = build(load(args.input), snapshot["models"]["sale"])
    snapshot["models"]["rent"] = model
    sale = snapshot["models"]["sale"]
    sale["segments"] = {n: widen(g, sale["weights"]) for n, g in sale["segments"].items()}
    out.write_text(json.dumps(snapshot, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(json.dumps(dict(metrics=model["metrics"], areas=sorted(model["segments"]))))


if __name__ == "__main__":
    main()
