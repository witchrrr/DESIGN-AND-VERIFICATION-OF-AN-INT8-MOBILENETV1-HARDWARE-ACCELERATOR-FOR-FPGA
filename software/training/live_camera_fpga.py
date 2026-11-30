#!/usr/bin/env python3
"""
live_camera_fpga.py - classify the live laptop-camera image on the MobileNetV1
CIFAR-10 FPGA accelerator over UART (one class for the whole frame).

Place this file in the SAME folder as gui.py (and model.py). It imports
gui.py and calls the very same preprocess_and_quantize() / to_memory_order()
that the GUI uses, so the bytes sent to the FPGA are produced by the GUI's own
code. If gui.py cannot be imported (e.g. no torch on this PC) it falls back to
a built-in verbatim copy of that logic and tells you so.

UART protocol (unchanged from gui.py / the RTL):
    PC -> FPGA : exactly 3072 bytes  (32x32x3, HWC = R0 G0 B0 R1 G1 B1 ..., INT8 two's complement)
    FPGA -> PC : exactly 1 byte      (class id 0..9)

Keys:  q / Esc = quit     p = pause / resume (also recovers after an error)
Run :  python live_camera_fpga.py --port COM3
"""
import argparse
import json
import os
import sys
import threading
import time

import numpy as np
from PIL import Image

try:
    import cv2
except ImportError:          # reported with an install hint in main()
    cv2 = None
try:
    import serial
    import serial.tools.list_ports
except ImportError:
    serial = None

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))

PAYLOAD_LEN = 3072
GUI_DEFAULT_PORT = "COM3"      # value of port_var in gui.py
UART_BAUD = 115200             # same as gui.py UART_BAUD

CIFAR10_CLASSES = ["airplane", "automobile", "bird", "cat", "deer",
                   "dog", "frog", "horse", "ship", "truck"]

# ============================================================================
# Built-in copy of gui.py preprocessing (fallback + runtime cross-check).
# Keep identical to gui.py: CIFAR_MEAN/STD, INPUT_SCALE_FALLBACK,
# load_input_scale(), preprocess_and_quantize(), to_memory_order().
# ============================================================================
CIFAR_MEAN = np.array([0.4914, 0.4822, 0.4465], dtype=np.float32)
CIFAR_STD = np.array([0.2470, 0.2435, 0.2616], dtype=np.float32)
INPUT_SCALE_FALLBACK = 0.0167440054
INPUT_LAYOUT = "HWC"
# gui.py: PROJECT_ROOT = parent of the folder that contains gui.py
DEFAULT_QUANT_JSON = os.path.join(os.path.dirname(SCRIPT_DIR), "outputs",
                                  "quantization", "quant_scales.json")


def load_input_scale(path):
    """Same key and fallback behaviour as gui.py load_input_scale()."""
    try:
        with open(path, "r") as f:
            scale = float(json.load(f)["activation_scales"]["stem.conv"])
        if scale <= 0:
            raise ValueError("non-positive scale")
        return scale, True
    except Exception as e:
        print(f"[WARN] Could not read input scale from {path} ({e}); "
              f"using fallback {INPUT_SCALE_FALLBACK}")
        return INPUT_SCALE_FALLBACK, False


def _builtin_quantize(pil_img, scale):
    pil_img = pil_img.convert("RGB")
    if pil_img.size != (32, 32):
        pil_img = pil_img.resize((32, 32), Image.Resampling.BILINEAR)
    arr = np.asarray(pil_img, dtype=np.float32) / 255.0
    arr = (arr - CIFAR_MEAN) / CIFAR_STD
    return np.clip(np.round(arr / scale), -128, 127).astype(np.int8)


def _builtin_order(quantized, layout=INPUT_LAYOUT):
    if layout == "HWC":
        return quantized.astype(np.int8).reshape(-1)
    if layout == "CHW":
        return quantized.astype(np.int8).transpose(2, 0, 1).reshape(-1)
    raise ValueError(f"Unknown INPUT_LAYOUT: {layout}")


class Preprocessor:
    """Binds either gui.py's own functions or the built-in copy."""

    def __init__(self, source, quantize, order, get_scale, layout, classes):
        self.source = source
        self._quantize = quantize
        self._order = order
        self._get_scale = get_scale
        self.layout = layout
        self.classes = classes

    @property
    def scale(self):
        return self._get_scale()

    def payload(self, pil_img):
        """PIL RGB image -> (3072-byte payload, int8 (32,32,3) array)."""
        q = self._quantize(pil_img)
        flat = self._order(q)
        if len(flat) != PAYLOAD_LEN:
            raise RuntimeError(f"Expected {PAYLOAD_LEN} input values, got {len(flat)}")
        # signed INT8 -> raw two's-complement bytes (same line as gui.py)
        data = np.asarray(flat, dtype=np.int8).view(np.uint8).tobytes()
        if len(data) != PAYLOAD_LEN:
            raise RuntimeError(f"Expected {PAYLOAD_LEN} UART bytes, got {len(data)}")
        return data, q


def load_preprocessor(use_gui=True, quant_json=None):
    g = None
    if use_gui:
        try:
            if SCRIPT_DIR not in sys.path:
                sys.path.insert(0, SCRIPT_DIR)
            import gui as g  # noqa: F811  (heavy: imports torch/tkinter/model)
        except Exception as e:
            print(f"[WARN] Could not import gui.py ({type(e).__name__}: {e}).\n"
                  f"       Using the built-in copy of its preprocessing instead.")
            g = None

    if g is not None:
        if quant_json:
            g.INPUT_SCALE, _ = load_input_scale(quant_json)
        pre = Preprocessor("gui.py (imported)", g.preprocess_and_quantize,
                           g.to_memory_order, lambda: g.INPUT_SCALE,
                           g.INPUT_LAYOUT, list(g.CIFAR10_CLASSES))
        # runtime cross-check: built-in copy must produce identical bytes
        rs = np.random.RandomState(0)
        for _ in range(3):
            test = Image.fromarray(rs.randint(0, 256, (48, 64, 3), dtype=np.uint8))
            a = pre.payload(test)[0]
            b = _builtin_order(_builtin_quantize(test, g.INPUT_SCALE), g.INPUT_LAYOUT) \
                .astype(np.int8).view(np.uint8).tobytes()
            if a != b:
                print("[WARN] built-in preprocessing differs from gui.py - using gui.py.")
                break
        else:
            print("[OK] built-in preprocessing copy is byte-identical to gui.py.")
        if list(g.CIFAR10_CLASSES) != CIFAR10_CLASSES:
            print("[WARN] gui.py class list differs from the table in this script; using gui.py's.")
        return pre

    path = quant_json or DEFAULT_QUANT_JSON
    scale, _ = load_input_scale(path)
    return Preprocessor("built-in copy of gui.py logic",
                        lambda im: _builtin_quantize(im, scale),
                        lambda q: _builtin_order(q, INPUT_LAYOUT),
                        lambda: scale, INPUT_LAYOUT, CIFAR10_CLASSES)


# ============================================================================
# Frame -> payload
# ============================================================================
def center_square(rgb):
    h, w = rgb.shape[:2]
    s = min(h, w)
    y0, x0 = (h - s) // 2, (w - s) // 2
    return rgb[y0:y0 + s, x0:x0 + s]


def frame_to_payload(frame_bgr, pre, crop="center"):
    """
    OpenCV BGR frame -> RGB -> optional centre-square crop -> PIL ->
    gui.py preprocessing (resize BILINEAR, /255, mean/std, /scale, round, clip, int8).
    The 32x32 resize happens inside the GUI's own function, with the GUI's interpolation.
    """
    if frame_bgr.ndim != 3 or frame_bgr.shape[2] != 3:
        raise ValueError(f"unexpected frame shape {frame_bgr.shape}")
    rgb = np.ascontiguousarray(frame_bgr[:, :, ::-1])      # BGR -> RGB
    if crop == "center":
        rgb = np.ascontiguousarray(center_square(rgb))
    pil = Image.fromarray(rgb)
    payload, q = pre.payload(pil)
    return payload, q, pil


# ============================================================================
# UART link
# ============================================================================
class FpgaError(RuntimeError):
    pass


class FpgaLink:
    def __init__(self, port, baud=UART_BAUD, timeout=30.0):
        self.port, self.baud, self.timeout = port, baud, timeout
        self.ser = None

    def open(self):
        if serial is None:
            raise FpgaError("pyserial is not installed. Run: pip install pyserial")
        try:
            self.ser = serial.Serial(port=self.port, baudrate=self.baud,
                                     timeout=self.timeout, write_timeout=10.0)
        except (serial.SerialException, OSError) as e:
            raise FpgaError(f"cannot open {self.port}: {e}")
        # one-time clear of power-up / previous-session bytes
        self.ser.reset_input_buffer()
        self.ser.reset_output_buffer()

    def close(self):
        if self.ser is not None:
            try:
                self.ser.close()
            except Exception:
                pass
            self.ser = None

    def recover(self):
        """Called once when the user resumes after an error (FPGA was reset)."""
        self.close()
        self.open()

    def infer(self, payload):
        if len(payload) != PAYLOAD_LEN:
            raise FpgaError(f"payload is {len(payload)} bytes, expected {PAYLOAD_LEN}")
        if self.ser is None:
            raise FpgaError("serial port is closed")
        try:
            # Do NOT blindly flush: only report bytes that belong to an earlier failed request.
            stale = self.ser.in_waiting
            if stale:
                junk = self.ser.read(stale)
                print(f"[WARN] {stale} unexpected byte(s) before request: {junk.hex(' ')}")
            sent = self.ser.write(payload)
            self.ser.flush()
            if sent != PAYLOAD_LEN:
                raise FpgaError(f"UART accepted only {sent} of {PAYLOAD_LEN} bytes")
            resp = self.ser.read(1)
        except (serial.SerialException, OSError) as e:
            raise FpgaError(f"serial error: {e}")
        if len(resp) != 1:
            raise FpgaError(f"no response within {self.timeout:.0f} s "
                            f"(FPGA may be out of sync: press BTN_RST on the board)")
        cid = resp[0]
        if not 0 <= cid <= 9:
            raise FpgaError(f"invalid class byte 0x{cid:02X} (expected 0-9)")
        return cid


# ============================================================================
# Inference engine: one request at a time, never overlapping
# ============================================================================
class Engine:
    def __init__(self, pre, link, crop, interval):
        self.pre, self.link, self.crop, self.interval = pre, link, crop, interval
        self.lock = threading.Lock()
        self.busy = False
        self.paused = False
        self.error = None
        self.pred = None
        self.latency = None
        self.count = 0
        self.preview = None          # last 32x32 image actually sent (RGB uint8)
        self.last_start = -1e9
        self.thread = None

    def maybe_start(self, frame, now=None):
        now = time.monotonic() if now is None else now
        with self.lock:
            if self.busy or self.paused or now - self.last_start < self.interval:
                return False
            self.busy = True
            self.last_start = now
        self.thread = threading.Thread(target=self._run, args=(frame.copy(),), daemon=True)
        self.thread.start()
        return True

    def _run(self, frame):
        t0 = time.monotonic()
        try:
            payload, q, pil = frame_to_payload(frame, self.pre, self.crop)
            preview = np.asarray(pil.convert("RGB").resize((32, 32), Image.Resampling.BILINEAR))
            if self.link is None:                                   # --no-serial
                cid = None
                print(f"[DRY] payload {len(payload)} bytes  first16={payload[:16].hex(' ')}  "
                      f"int8 range [{q.min()}, {q.max()}]")
            else:
                cid = self.link.infer(payload)
            dt = time.monotonic() - t0
            with self.lock:
                self.pred, self.latency, self.preview = cid, dt, preview
                self.count += 1
                self.error = None
            if cid is not None:
                print(f"[{time.strftime('%H:%M:%S')}] class {cid} = {self.pre.classes[cid]}  ({dt:.2f} s)")
        except Exception as e:                                       # keep the program alive
            msg = str(e) if isinstance(e, FpgaError) else f"{type(e).__name__}: {e}"
            print(f"[ERROR] {msg}")
            with self.lock:
                self.error = msg
                self.paused = True                                   # stop sending until the user acts
        finally:
            with self.lock:
                self.busy = False

    def toggle_pause(self):
        with self.lock:
            had_error = self.error is not None
            self.paused = not self.paused
            resumed = not self.paused
        if resumed and had_error and self.link is not None:
            try:
                self.link.recover()                                  # one deliberate flush/reopen
                print("[INFO] serial port reopened and cleared after error.")
            except Exception as e:
                with self.lock:
                    self.error, self.paused = str(e), True
                print(f"[ERROR] {e}")
                return
        if resumed:
            with self.lock:
                self.error = None
                self.last_start = -1e9

    def snapshot(self):
        with self.lock:
            return dict(busy=self.busy, paused=self.paused, error=self.error,
                        pred=self.pred, latency=self.latency, count=self.count,
                        preview=self.preview)


# ============================================================================
# Camera / display helpers
# ============================================================================
def open_camera(index, width=None, height=None):
    """DirectShow first on Windows (usually opens faster/more reliably), then default backend."""
    backends = []
    if sys.platform.startswith("win"):
        backends.append(cv2.CAP_DSHOW)
    backends.append(cv2.CAP_ANY)
    for be in backends:
        cap = cv2.VideoCapture(index, be)
        if cap is not None and cap.isOpened():
            if width:
                cap.set(cv2.CAP_PROP_FRAME_WIDTH, width)
            if height:
                cap.set(cv2.CAP_PROP_FRAME_HEIGHT, height)
            for _ in range(5):                    # let auto-exposure settle
                cap.read()
            return cap
        if cap is not None:
            cap.release()
    return None


def put_text(img, text, org, scale=0.7, color=(255, 255, 255), thick=2):
    (w, h), base = cv2.getTextSize(text, cv2.FONT_HERSHEY_SIMPLEX, scale, thick)
    x, y = org
    cv2.rectangle(img, (x - 4, y - h - 4), (x + w + 4, y + base + 2), (0, 0, 0), -1)
    cv2.putText(img, text, (x, y), cv2.FONT_HERSHEY_SIMPLEX, scale, color, thick, cv2.LINE_AA)


def draw_overlay(frame, st, classes, crop, fpga_enabled):
    out = frame.copy()
    h, w = out.shape[:2]
    if crop == "center":
        s = min(h, w)
        x0, y0 = (w - s) // 2, (h - s) // 2
        cv2.rectangle(out, (x0, y0), (x0 + s, y0 + s), (0, 255, 255), 1)
    if st["error"]:
        put_text(out, "FPGA ERROR - press BTN_RST on the board, then 'p'", (10, 28), 0.6, (0, 0, 255))
        put_text(out, st["error"][:90], (10, 58), 0.5, (0, 0, 255), 1)
    elif st["pred"] is not None:
        put_text(out, f"{classes[st['pred']]}  (id {st['pred']})", (10, 32), 0.9, (0, 255, 0), 2)
    elif not fpga_enabled:
        put_text(out, "no FPGA (--no-serial): preprocessing only", (10, 32), 0.6, (0, 200, 255))
    else:
        put_text(out, "waiting for first FPGA result...", (10, 32), 0.7, (0, 200, 255))
    lat = f"{st['latency']:.2f}s" if st["latency"] is not None else "-"
    state = "PAUSED" if st["paused"] else ("BUSY" if st["busy"] else "idle")
    put_text(out, f"{state}  last: {lat}  n={st['count']}", (10, h - 12), 0.5, (255, 255, 255), 1)
    if st["preview"] is not None:                       # what the FPGA actually received (32x32 RGB)
        big = cv2.resize(cv2.cvtColor(st["preview"], cv2.COLOR_RGB2BGR), (128, 128),
                         interpolation=cv2.INTER_NEAREST)
        out[8:136, w - 136:w - 8] = big
        cv2.rectangle(out, (w - 137, 7), (w - 7, 137), (255, 255, 255), 1)
    return out


# ============================================================================
# main
# ============================================================================
def list_ports():
    if serial is None:
        return []
    return [p.device for p in serial.tools.list_ports.comports()]


def pick_port(requested):
    ports = list_ports()
    if requested:
        if ports and requested not in ports:
            print(f"[WARN] {requested} is not in the detected ports {ports}; trying it anyway.")
        return requested
    # same behaviour as gui.py: default COM3, else the first detected port
    if ports and GUI_DEFAULT_PORT not in ports:
        print(f"[INFO] {GUI_DEFAULT_PORT} not found; using first detected port {ports[0]} "
              f"(detected: {ports})")
        return ports[0]
    return GUI_DEFAULT_PORT


def parse_args(argv=None):
    ap = argparse.ArgumentParser(description="Live webcam -> MobileNetV1 FPGA (UART) classifier")
    ap.add_argument("--port", help=f"serial port (default {GUI_DEFAULT_PORT}, as in gui.py)")
    ap.add_argument("--baud", type=int, default=UART_BAUD)
    ap.add_argument("--timeout", type=float, default=30.0, help="seconds to wait for the class byte (gui.py uses 60)")
    ap.add_argument("--interval", type=float, default=1.0, help="minimum seconds between request starts")
    ap.add_argument("--camera", type=int, default=0, help="OpenCV camera index")
    ap.add_argument("--width", type=int, default=None)
    ap.add_argument("--height", type=int, default=None)
    ap.add_argument("--crop", choices=["center", "none"], default="center",
                    help="centre-square crop before the 32x32 resize (default) or the full frame")
    ap.add_argument("--quant-json", help="override path of quant_scales.json")
    ap.add_argument("--no-gui-import", action="store_true", help="use the built-in preprocessing copy")
    ap.add_argument("--no-serial", action="store_true", help="camera + preprocessing only, no FPGA")
    ap.add_argument("--headless", action="store_true", help="no window; print results (use with --frames)")
    ap.add_argument("--frames", type=int, default=0, help="headless: stop after N results")
    ap.add_argument("--list-ports", action="store_true")
    return ap.parse_args(argv)


def main(argv=None):
    args = parse_args(argv)
    if args.list_ports:
        print("Serial ports:", list_ports() or "none found")
        return 0
    if cv2 is None:
        print("OpenCV is missing. Install:  pip install opencv-python numpy pillow pyserial")
        return 2

    pre = load_preprocessor(not args.no_gui_import, args.quant_json)
    print(f"[INFO] preprocessing source : {pre.source}")
    print(f"[INFO] input scale          : {pre.scale}    layout: {pre.layout}")
    if pre.layout != "HWC":
        print("[WARN] layout is not HWC - make sure it matches the RTL stem_address_gen.")

    link = None
    if not args.no_serial:
        port = pick_port(args.port)
        link = FpgaLink(port, args.baud, args.timeout)
        try:
            link.open()
        except FpgaError as e:
            print(f"[ERROR] {e}\n        Close gui.py / Vivado Hardware Manager / any serial terminal using the port,\n"
                  f"        or pick another with --port (see --list-ports).")
            return 3
        print(f"[INFO] UART {port} @ {args.baud} baud, response timeout {args.timeout:.0f} s")

    cap = open_camera(args.camera, args.width, args.height)
    if cap is None:
        print(f"[ERROR] Cannot open camera {args.camera}. Close other apps using the camera, "
              f"allow camera access for desktop apps (Windows Settings > Privacy > Camera), "
              f"or try --camera 1.")
        if link:
            link.close()
        return 4

    engine = Engine(pre, link, args.crop, args.interval)
    exit_code = 0
    bad_reads = 0
    try:
        while True:
            ok, frame = cap.read()
            if not ok or frame is None:
                bad_reads += 1
                if bad_reads > 30:
                    print("[ERROR] camera stopped delivering frames")
                    exit_code = 5
                    break
                time.sleep(0.03)
                continue
            bad_reads = 0

            engine.maybe_start(frame)
            st = engine.snapshot()

            if args.headless:
                if args.frames and st["count"] >= args.frames and not st["busy"]:
                    break
                time.sleep(0.02)
                continue

            cv2.imshow("CIFAR-10 on FPGA  (q/Esc quit, p pause)",
                       draw_overlay(frame, st, pre.classes, args.crop, link is not None))
            key = cv2.waitKey(1) & 0xFF
            if key in (ord('q'), 27):
                break
            if key == ord('p'):
                engine.toggle_pause()
                print("[INFO] paused" if engine.paused else "[INFO] resumed")
    except KeyboardInterrupt:
        pass
    finally:
        if engine.thread is not None and engine.thread.is_alive():
            engine.thread.join(timeout=args.timeout + 1)
        cap.release()
        if not args.headless:
            cv2.destroyAllWindows()
        if link:
            link.close()
        print("[INFO] camera and serial port closed.")
    return exit_code


if __name__ == "__main__":
    sys.exit(main())
