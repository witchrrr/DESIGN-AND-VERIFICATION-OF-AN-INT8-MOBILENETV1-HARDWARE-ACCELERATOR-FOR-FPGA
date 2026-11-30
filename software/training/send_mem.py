"""
Send a known payload to the FPGA over UART and print the class byte.
Bypasses the GUI so the GUI's preprocessing is taken out of the picture.

Usage examples:
  python send_mem.py --mem input_image.mem            # the fixed image
  python send_mem.py --mem input_image.mem --repeat 3 # same image 3 times
  python send_mem.py --fill 0                         # 3072 x 0x00
  python send_mem.py --fill 127                       # 3072 x 0x7F
  python send_mem.py --port COM3 --mem input_image.mem
"""
import argparse
import sys
import serial

N = 3072


def load_mem(path):
    vals = []
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith(("//", "#")):
                continue
            vals.append(int(line, 16) & 0xFF)
    return bytes(vals)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", default="COM3")
    ap.add_argument("--baud", type=int, default=115200)
    ap.add_argument("--mem", help="hex .mem file, one byte per line")
    ap.add_argument("--fill", type=int, help="send N copies of this byte value")
    ap.add_argument("--repeat", type=int, default=1)
    ap.add_argument("--timeout", type=float, default=60.0)
    a = ap.parse_args()

    if (a.mem is None) == (a.fill is None):
        sys.exit("give exactly one of --mem or --fill")

    payload = load_mem(a.mem) if a.mem else bytes([a.fill & 0xFF]) * N
    if len(payload) != N:
        sys.exit(f"payload is {len(payload)} bytes, expected {N}")

    print(f"payload: {len(payload)} bytes, first 16: {payload[:16].hex(' ')}")
    for i in range(a.repeat):
        with serial.Serial(a.port, a.baud, timeout=a.timeout) as ser:
            ser.reset_input_buffer()
            ser.reset_output_buffer()
            ser.write(payload)
            ser.flush()
            r = ser.read(1)
        if not r:
            print(f"run {i + 1}: NO RESPONSE within {a.timeout:.0f}s")
        else:
            print(f"run {i + 1}: class = {r[0]} (0x{r[0]:02x})")


if __name__ == "__main__":
    main()
