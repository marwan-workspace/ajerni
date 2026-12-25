"""Add an early monthly-rent estimate to a market snapshot.

For small private research samples that cannot meet train.py's dated rental gates.
The app labels it "early"; its error comes from cross-checking the same sample.
Neighborhood rents lean on the sale model's neighborhood price level, so areas
with few or no rental ads still get an estimate.
Only weights and totals are written. No advert rows leave the input files.

    python early_rent.py --input ADS1.csv ADS2.csv --snapshot market.json --out new.json
"""
import argparse, collections, csv, json, math, pathlib
import numpy as np

def load(paths):
    seen = {}
    for path in paths:
        with open(path, encoding="utf-8-sig", newline="") as handle:
            for r in csv.DictReader(handle):
                try:
                    row = (r["neighborhood"].strip(), int(float(r["area_sqm"])), int(r["bedrooms"]),
                           r["furnished"].strip().casefold(), float(r["monthly_asking_jod"]))
                except (KeyError, ValueError):
                    continue
                row = row[:3] + ({"yes": "furnished", "no": "unfurnished"}.get(row[3], row[3]), row[4])
                if 40 <= row[1] <= 500 and 1 <= row[2] <= 5 and 50 <= row[4] <= 3000 and row[3] in ("furnished", "unfurnished"):
                    seen[row] = r.get("observation_date", "")  # same home advertised twice counts once
    return [row + (day,) for row, day in seen.items()]


def keys(row):
    return ["district:" + row[0], "rooms:%d" % row[2], "condition:" + row[3]]


def price_levels(sale):
    """Each neighborhood's sale price level, relative to the average one."""
    levels = {name: sale["weights"]["district:" + name] for name in sale["segments"]}
    mean = sum(levels.values()) / len(levels)
    return {name: value - mean for name, value in levels.items()}


def fit(rows, levels):
    names = sorted({k for r in rows for k in keys(r)})
    matrix = np.array([[1, math.log(r[1] / 150), levels[r[0]]] + [1.0 * (k in keys(r)) for k in names] for r in rows])
    target = np.log([r[4] / r[1] for r in rows])  # rent per square metre, as the server multiplies by area
    penalty = np.diag([0, .5, .1] + [4 if k.startswith("district:") else 1 for k in names])
    robust = np.ones(len(rows))
    for _ in range(10):
        weights = np.linalg.solve((matrix.T * robust) @ matrix + penalty, (matrix.T * robust) @ target)
        robust = .2 / np.maximum(.2, np.abs(matrix @ weights - target))
    result = dict(zip(["bias", "area", "link"] + names, weights.tolist()))
    link = result.pop("link")
    # Folded into one weight per neighborhood, so the server's formula is unchanged.
    for name, level in levels.items():
        result["district:" + name] = result.get("district:" + name, 0) + link * level
    return result


def predict(weights, row):
    if any(k not in weights for k in keys(row)):
        return None
    return row[1] * math.exp(weights["bias"] + weights["area"] * math.log(row[1] / 150) + sum(weights[k] for k in keys(row)))


def segments(sale, weights, training):
    """Every sale neighborhood, with the sizes it covers. count is the rental ads behind the model."""
    out = {}
    for name, g in sale["segments"].items():
        rooms = [n for n in g["rooms"] if "rooms:%d" % n in weights]
        if rooms:
            out[name] = dict(count=training, minArea=g["minArea"], maxArea=g["maxArea"], rooms=rooms,
                             conditions=[c for c in ("furnished", "unfurnished") if "condition:" + c in weights])
    return out


def build(rows, sale, folds=5, repeats=20):
    levels = price_levels(sale)
    rows = [r for r in rows if r[0] in levels]
    if len(rows) < 100:
        raise ValueError("An early rent estimate needs at least 100 advertisements")
    rng = np.random.default_rng(1)
    cases = collections.defaultdict(list)  # row index -> (absolute error, log error, baseline error)
    for _ in range(repeats):
        order = rng.permutation(len(rows))
        for fold in range(folds):
            test = order[fold::folds]
            held = set(test.tolist())
            train = [r for i, r in enumerate(rows) if i not in held]
            weights = fit(train, levels)
            for i in test:
                row = rows[i]
                price = predict(weights, row)
                if price:
                    # Baseline: the neighborhood's median rent, or the city's when unseen.
                    usual = float(np.median([r[4] for r in train if r[0] == row[0]] or [r[4] for r in train]))
                    cases[i].append((abs(price - row[4]), abs(math.log(row[4] / price)), abs(usual - row[4])))
    errors = np.array([np.mean(v, axis=0) for v in cases.values()])
    radius, typical = (float(np.quantile(errors[:, 1], q)) for q in (.8, .5))
    metrics = dict(maeJod=round(float(errors[:, 0].mean()), 2), baselineMaeJod=round(float(errors[:, 2].mean()), 2),
                   supported=len(errors), testRows=len(rows),
                   coveragePercent=round(100 * float((errors[:, 1] <= radius).mean()), 1),
                   typicalCoveragePercent=round(100 * float((errors[:, 1] <= typical).mean()), 1))
    days = sorted({r[5] for r in rows})
    weights = fit(rows, levels)
    return dict(kind="rent", early=True, fromDate=days[0], asOf=days[-1], training=len(rows),
                metrics=metrics, radius=radius, typicalRadius=typical,
                weights=weights, segments=segments(sale, weights, len(rows)))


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
    out.write_text(json.dumps(snapshot, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(json.dumps(dict(metrics=model["metrics"], areas=sorted(model["segments"]))))


if __name__ == "__main__":
    main()
