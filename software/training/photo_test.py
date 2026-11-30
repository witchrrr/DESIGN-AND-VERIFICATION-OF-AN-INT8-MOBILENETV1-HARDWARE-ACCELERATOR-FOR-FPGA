#!/usr/bin/env python3
"""
photo_test.py - score REAL photos (not from CIFAR-10) with your software model and,
optionally, with the FPGA, using exactly the same preprocessing as gui.py.

Put this file next to gui.py / live_camera_fpga.py / model.py.

Photo folder layout (either works, can be mixed):
    photos/airplane/a1.jpg  photos/dog/IMG_1234.jpg  ...        (folder name = true class)
    photos/dog_01.jpg  photos/frog-3.png  photos/airplane2.jpg   (file name starts with the class)
Files whose class cannot be found are still predicted, just not scored.

Examples
    python photo_test.py --dir photos                      # software model only
    python photo_test.py --dir photos --fpga --port COM3   # software + FPGA, agreement report
    python photo_test.py --dir photos --crop none --csv results.csv --sheet inputs.png

What it does per image
    open -> fix phone EXIF rotation -> RGB -> centre-square crop (default, same as the live
    camera script) -> gui.preprocess_and_quantize (resize BILINEAR, mean/std, INT8)
    -> software: dequantize -> float model (identical to the GUI's software path)
    -> FPGA    : 3072 bytes over UART -> class byte
"""
import argparse
import csv
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageOps

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

EXTS = {".jpg", ".jpeg", ".png", ".bmp", ".webp", ".tif", ".tiff"}


# ---------------------------------------------------------------- data
def label_from_path(path, root, classes):
    """folder name under root, else file-name prefix; returns class id or None."""
    names = {c: i for i, c in enumerate(classes)}
    rel = os.path.relpath(path, root)
    for part in reversed(rel.split(os.sep)[:-1]):
        if part.lower() in names:
            return names[part.lower()]
    stem = os.path.splitext(os.path.basename(path))[0].lower()
    m = re.match(r"[a-z]+", stem)
    if m:
        word = m.group(0)
        for c, i in names.items():
            if word == c or word == c + "s":
                return i
        if word in ("plane", "aeroplane"):
            return names.get("airplane")
        if word == "car":
            return names.get("automobile")
    return None


def collect(root, classes):
    items = []
    for dp, _, files in os.walk(root):
        for f in sorted(files):
            if os.path.splitext(f)[1].lower() in EXTS:
                p = os.path.join(dp, f)
                items.append((p, label_from_path(p, root, classes)))
    items.sort()
    return items


def load_image(path, crop):
    im = Image.open(path)
    im = ImageOps.exif_transpose(im)          # phone photos carry a rotation flag
    im = im.convert("RGB")
    if crop == "center":
        w, h = im.size
        s = min(w, h)
        x0, y0 = (w - s) // 2, (h - s) // 2
        im = im.crop((x0, y0, x0 + s, y0 + s))
    return im


# ---------------------------------------------------------------- software model (same as gui.py)
def load_software_model(g):
    """Returns predict(quantized_int8_HWC) -> (class_id, softmax_probs list)."""
    import torch
    from model import MobileNetV1CIFAR10
    if not os.path.exists(g.CHECKPOINT_PATH):
        raise RuntimeError(f"Checkpoint not found: {g.CHECKPOINT_PATH}")
    model = MobileNetV1CIFAR10(num_classes=g.NUM_CLASSES, width_mult=g.WIDTH_MULT)
    ckpt = torch.load(g.CHECKPOINT_PATH, map_location="cpu")
    state = ckpt["state_dict"] if isinstance(ckpt, dict) and "state_dict" in ckpt else ckpt
    model.load_state_dict(state)
    model.eval()

    def predict(quantized):
        deq = g.dequantize(quantized)                                   # INT8 -> normalised float
        t = torch.from_numpy(np.ascontiguousarray(deq.transpose(2, 0, 1))).unsqueeze(0)
        with torch.no_grad():
            logits = model(t)
        probs = torch.softmax(logits, dim=1)[0].tolist()
        return int(logits.argmax(dim=1).item()), probs

    return predict


# ---------------------------------------------------------------- reporting
def print_confusion(cm, classes):
    print("\nConfusion matrix (rows = true class, columns = predicted)")
    short = [c[:4] for c in classes]
    print("        " + " ".join(f"{s:>4}" for s in short))
    for i, row in enumerate(cm):
        if sum(row):
            print(f"{classes[i][:7]:>7} " + " ".join(f"{v:>4}" for v in row))


def score(name, preds, labels, classes):
    ok = [(p == l) for p, l in zip(preds, labels) if l is not None and p is not None]
    n = len(ok)
    print(f"\n{name}: {sum(ok)}/{n} correct" + (f"  ({100.0 * sum(ok) / n:.1f}%)" if n else ""))
    per = {}
    for p, l in zip(preds, labels):
        if l is None or p is None:
            continue
        a = per.setdefault(l, [0, 0])
        a[1] += 1
        a[0] += int(p == l)
    for c in sorted(per):
        print(f"   {classes[c]:<11} {per[c][0]}/{per[c][1]}")
    cm = [[0] * len(classes) for _ in classes]
    for p, l in zip(preds, labels):
        if l is not None and p is not None:
            cm[l][p] += 1
    print_confusion(cm, classes)


def make_sheet(path, tiles, classes, cols=6, scale=4):
    cell = 32 * scale
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (cell + 6) + 6, rows * (cell + 30) + 6), (30, 30, 30))
    d = ImageDraw.Draw(sheet)
    for k, (img32, true, sw, fp) in enumerate(tiles):
        x, y = 6 + (k % cols) * (cell + 6), 6 + (k // cols) * (cell + 30)
        sheet.paste(img32.resize((cell, cell), Image.Resampling.NEAREST), (x, y))
        t = classes[true][:5] if true is not None else "?"
        s = classes[sw][:5] if sw is not None else "-"
        f = classes[fp][:5] if fp is not None else "-"
        d.text((x, y + cell + 2), f"true {t}", fill=(255, 255, 255))
        d.text((x, y + cell + 14), f"sw {s}  fpga {f}", fill=(0, 255, 0) if (sw == true) else (255, 120, 120))
    sheet.save(path)
    print(f"[INFO] saved contact sheet of the 32x32 inputs: {path}")


# ---------------------------------------------------------------- main
def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dir", required=True, help="folder with real photos")
    ap.add_argument("--crop", choices=["center", "none"], default="center")
    ap.add_argument("--fpga", action="store_true", help="also classify each photo on the FPGA")
    ap.add_argument("--port", default=None, help="serial port for --fpga (default COM3 like gui.py)")
    ap.add_argument("--baud", type=int, default=115200)
    ap.add_argument("--timeout", type=float, default=30.0)
    ap.add_argument("--csv", help="write per-image results to this CSV")
    ap.add_argument("--sheet", help="write a PNG contact sheet of the 32x32 model inputs")
    ap.add_argument("--no-software", action="store_true", help="skip the PyTorch model (FPGA only)")
    args = ap.parse_args(argv)

    import gui as g                          # same preprocessing + constants as the GUI
    classes = list(g.CIFAR10_CLASSES)
    print(f"[INFO] input scale {g.INPUT_SCALE}, layout {g.INPUT_LAYOUT}, crop={args.crop}")

    items = collect(args.dir, classes)
    if not items:
        print(f"No images found under {args.dir} (extensions: {sorted(EXTS)})")
        return 2
    print(f"[INFO] {len(items)} images, {sum(l is not None for _, l in items)} with a recognised class")

    predict = None if args.no_software else load_software_model(g)

    link = None
    pre = None
    if args.fpga:
        import live_camera_fpga as live
        pre = live.load_preprocessor(True)
        link = live.FpgaLink(live.pick_port(args.port), args.baud, args.timeout)
        link.open()
        print(f"[INFO] FPGA on {link.port} @ {args.baud}")

    rows, sw_preds, fp_preds, labels, tiles = [], [], [], [], []
    fpga_dead = False
    try:
        for path, label in items:
            name = os.path.relpath(path, args.dir)
            try:
                im = load_image(path, args.crop)
            except Exception as e:
                print(f"[SKIP] {name}: {e}")
                continue
            q = g.preprocess_and_quantize(im)
            sw = conf = None
            if predict is not None:
                sw, probs = predict(q)
                conf = probs[sw]
            fp = None
            if link is not None and not fpga_dead:
                try:
                    payload, _ = pre.payload(im)
                    fp = link.infer(payload)
                except Exception as e:
                    print(f"[ERROR] FPGA failed on {name}: {e}\n        Press BTN_RST on the board; "
                          f"FPGA results stop here.")
                    fpga_dead = True
            t = classes[label] if label is not None else "?"
            line = f"{name:<40} true={t:<10}"
            if sw is not None:
                line += f" sw={classes[sw]:<10}({conf*100:4.0f}%)"
            if link is not None:
                line += f" fpga={classes[fp] if fp is not None else '-':<10}"
            print(line)
            rows.append([name, t, classes[sw] if sw is not None else "", f"{conf:.3f}" if conf is not None else "",
                         classes[fp] if fp is not None else ""])
            sw_preds.append(sw); fp_preds.append(fp); labels.append(label)
            tiles.append((im.resize((32, 32), Image.Resampling.BILINEAR), label, sw, fp))
    finally:
        if link is not None:
            link.close()

    if predict is not None:
        score("SOFTWARE model (float, INT8-quantized input)", sw_preds, labels, classes)
    if link is not None:
        score("FPGA", fp_preds, labels, classes)
    if predict is not None and link is not None:
        both = [(s, f) for s, f in zip(sw_preds, fp_preds) if s is not None and f is not None]
        if both:
            agree = sum(s == f for s, f in both)
            print(f"\nFPGA agrees with the software model on {agree}/{len(both)} images ({100.0*agree/len(both):.1f}%)")
            print("  -> low software accuracy  = model limit (training/data), not hardware")
            print("  -> software right, FPGA wrong = look at the FPGA/quantization path")
    if args.csv:
        with open(args.csv, "w", newline="") as f:
            w = csv.writer(f)
            w.writerow(["file", "true", "software", "sw_confidence", "fpga"])
            w.writerows(rows)
        print(f"[INFO] wrote {args.csv}")
    if args.sheet:
        make_sheet(args.sheet, tiles, classes)
    return 0


if __name__ == "__main__":
    sys.exit(main())
