from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent

INPUT_FILE = (
    PROJECT_ROOT
    / "fpga_mem"
    / "weights_bias"
    / "weights_packed.mem"
)

OUTPUT_DIR = (
    PROJECT_ROOT
    / "fpga_mem"
    / "weights_bias"
)

OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

out_files = [
    OUTPUT_DIR / "weights_packed_b0.mem",
    OUTPUT_DIR / "weights_packed_b1.mem",
    OUTPUT_DIR / "weights_packed_b2.mem",
    OUTPUT_DIR / "weights_packed_b3.mem",
]


# ------------------------------------------------------------
# Read packed 32-bit weights
# ------------------------------------------------------------

with INPUT_FILE.open("r", encoding="utf-8") as f:
    words = [
        line.strip()
        for line in f
        if line.strip()
    ]


print(f"[INFO] Input file : {INPUT_FILE}")
print(f"[INFO] 32-bit words: {len(words):,}")


# ------------------------------------------------------------
# Open four output files correctly
# ------------------------------------------------------------

files = [
    p.open("w", encoding="utf-8")
    for p in out_files
]

try:

    for word in words:

        word = word.upper()

        if len(word) != 8:
            raise ValueError(
                f"Invalid 32-bit word: '{word}'"
            )

        # Existing packing:
        #
        # [7:0]   = weight 0
        # [15:8]  = weight 1
        # [23:16] = weight 2
        # [31:24] = weight 3

        b0 = word[6:8]
        b1 = word[4:6]
        b2 = word[2:4]
        b3 = word[0:2]

        files[0].write(b0 + "\n")
        files[1].write(b1 + "\n")
        files[2].write(b2 + "\n")
        files[3].write(b3 + "\n")

finally:

    for f in files:
        f.close()


# ------------------------------------------------------------
# Verify
# ------------------------------------------------------------

print()
print("[SUCCESS] Split complete.")

for p in out_files:

    with p.open("r", encoding="utf-8") as f:
        count = sum(
            1 for line in f
            if line.strip()
        )

    print(
        f"[SUCCESS] {p.name}: "
        f"{count:,} bytes"
    )

print()
print("[INFO] Expected:")
print("       68,176 words per bank")