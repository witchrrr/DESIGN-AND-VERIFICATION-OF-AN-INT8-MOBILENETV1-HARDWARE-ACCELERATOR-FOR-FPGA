"""
MobileNetV1 CIFAR-10
Requantization Parameter Generator

Reads:
    outputs/quantization/quant_scales.json

Generates:
    outputs/quantization/requant_map.json
    outputs/quantization/requant_map.vh

The generated M_FIXED / SHIFT values are used by the
integer FPGA datapath after the INT32 MAC accumulation.

Requantization:

    M = weight_scale * input_scale / output_scale

    output = round(accumulator * M)

The multiplier is represented as:

    output ~= (accumulator * M_FIXED) >> SHIFT

The final FC layer is NOT requantized because its raw INT32
logits can be compared directly with argmax.
"""


import os
import json
import math


# ============================================================
# PROJECT PATHS
# ============================================================

SCRIPT_DIR = os.path.dirname(
    os.path.abspath(__file__)
)

PROJECT_ROOT = os.path.dirname(
    SCRIPT_DIR
)


# ============================================================
# INPUT / OUTPUT DIRECTORIES
# ============================================================

QUANT_DIR = os.path.join(
    PROJECT_ROOT,
    "outputs",
    "quantization"
)


os.makedirs(
    QUANT_DIR,
    exist_ok=True
)


# ============================================================
# FILES
# ============================================================

SCALES_PATH = os.path.join(
    QUANT_DIR,
    "quant_scales.json"
)


REQUANT_JSON_PATH = os.path.join(
    QUANT_DIR,
    "requant_map.json"
)


REQUANT_VH_PATH = os.path.join(
    QUANT_DIR,
    "requant_map.vh"
)


# ============================================================
# NETWORK LAYERS
# ============================================================

LAYER_NAMES = [
    "stem",
    "dw_sep_1",
    "dw_sep_2",
    "dw_sep_3",
    "dw_sep_4",
    "dw_sep_5",
    "dw_sep_6",
    "dw_sep_7",
]


# ============================================================
# BUILD HARDWARE LAYER CHAIN
# ============================================================

def build_layer_chain():
    """
    Returns the exact computation order:

        stem
        dw1
        pw1
        dw2
        pw2
        ...
        dw7
        pw7
        fc

    The names correspond to the Conv2d/Linear module names
    stored in quant_scales.json.
    """

    chain = []


    for layer_name in LAYER_NAMES:

        if layer_name == "stem":

            chain.append(
                "stem.conv"
            )

        else:

            chain.append(
                f"{layer_name}.depthwise"
            )

            chain.append(
                f"{layer_name}.pointwise"
            )


    chain.append("fc")


    return chain


# ============================================================
# QUANTIZE FLOAT MULTIPLIER
# ============================================================

def quantize_multiplier(
    m_float
):
    """
    Convert a positive floating-point multiplier into:

        M_FIXED
        SHIFT

    using a TFLite-style decomposition.

    The decomposition is:

        M = mantissa * 2^exponent

    where:

        0.5 <= mantissa < 1.0

    Then:

        M_FIXED = round(mantissa * 2^31)

    and:

        SHIFT = 31 - exponent

    giving approximately:

        acc * M
        ~= 
        (acc * M_FIXED) >> SHIFT
    """

    if m_float <= 0:

        raise ValueError(
            f"Multiplier must be positive, "
            f"got {m_float}"
        )


    mantissa, exponent = (
        math.frexp(m_float)
    )


    m_fixed = round(
        mantissa * (1 << 31)
    )


    # --------------------------------------------------------
    # Handle signed INT32 boundary
    # --------------------------------------------------------

    if m_fixed == (1 << 31):

        m_fixed //= 2

        exponent += 1


    shift = (
        31 - exponent
    )


    # SHIFT is normally > 31 (M is well below 1). It must stay
    # inside the range the 64-bit RTL datapath can handle.
    if not (1 <= shift <= 62):

        raise ValueError(
            f"SHIFT={shift} is outside the supported range "
            f"[1, 62] for M={m_float}"
        )


    return (
        m_fixed,
        shift
    )


# ============================================================
# LOAD QUANTIZATION SCALES
# ============================================================

def load_scales():

    if not os.path.exists(
        SCALES_PATH
    ):

        raise FileNotFoundError(
            "\nQuantization scale file not found:\n"
            f"  {SCALES_PATH}\n\n"
            "Run eval_quantized.py first."
        )


    with open(
        SCALES_PATH,
        "r"
    ) as f:

        scales = json.load(f)


    if "weight_scales" not in scales:

        raise KeyError(
            "quant_scales.json does not contain "
            "'weight_scales'"
        )


    if "activation_scales" not in scales:

        raise KeyError(
            "quant_scales.json does not contain "
            "'activation_scales'"
        )


    return (
        scales["weight_scales"],
        scales["activation_scales"]
    )


# ============================================================
# BUILD REQUANTIZATION MAP
# ============================================================

def build_requant_map():

    (
        weight_scales,
        activation_scales
    ) = load_scales()


    chain = build_layer_chain()


    entries = []


    # --------------------------------------------------------
    # Check that all required scales exist
    # --------------------------------------------------------

    for layer_name in chain:

        if layer_name not in weight_scales:

            raise KeyError(
                f"Missing weight scale for "
                f"'{layer_name}'"
            )


        if layer_name not in activation_scales:

            raise KeyError(
                f"Missing activation scale for "
                f"'{layer_name}'"
            )


    # --------------------------------------------------------
    # Build each layer entry
    # --------------------------------------------------------

    for index, layer_name in enumerate(
        chain
    ):

        weight_scale = (
            weight_scales[layer_name]
        )

        input_scale = (
            activation_scales[layer_name]
        )


        # ----------------------------------------------------
        # FC is the final layer
        # ----------------------------------------------------

        is_last_layer = (
            index == len(chain) - 1
        )


        if is_last_layer:

            entries.append(
                {
                    "layer": layer_name,

                    "weight_scale":
                        weight_scale,

                    "input_scale":
                        input_scale,

                    "output_scale":
                        None,

                    "m_float":
                        None,

                    "m_fixed":
                        None,

                    "shift":
                        None,

                    "note":
                        "final FC layer: "
                        "argmax raw INT32 accumulators; "
                        "no requantization"
                }
            )


            continue


        # ----------------------------------------------------
        # Output scale comes from the next layer's input
        # ----------------------------------------------------

        next_layer_name = (
            chain[index + 1]
        )


        output_scale = (
            activation_scales[
                next_layer_name
            ]
        )


        # ----------------------------------------------------
        # Requantization multiplier
        # ----------------------------------------------------

        m_float = (
            weight_scale *
            input_scale /
            output_scale
        )


        # ----------------------------------------------------
        # Integer multiplier / shift
        # ----------------------------------------------------

        m_fixed, shift = (
            quantize_multiplier(
                m_float
            )
        )


        entries.append(
            {
                "layer": layer_name,

                "weight_scale":
                    weight_scale,

                "input_scale":
                    input_scale,

                "output_scale":
                    output_scale,

                "output_scale_source":
                    next_layer_name,

                "m_float":
                    m_float,

                "m_fixed":
                    m_fixed,

                "shift":
                    shift
            }
        )


    return entries


# ============================================================
# WRITE JSON
# ============================================================

def write_json(
    entries
):

    with open(
        REQUANT_JSON_PATH,
        "w"
    ) as f:

        json.dump(
            entries,
            f,
            indent=2
        )


    print(
        "[SUCCESS] Wrote requantization JSON:"
    )

    print(
        f"          {REQUANT_JSON_PATH}"
    )


# ============================================================
# WRITE VERILOG HEADER
# ============================================================

def write_verilog_header(
    entries
):

    lines = [

        "// ====================================================",
        "// AUTO-GENERATED FILE",
        "// DO NOT EDIT BY HAND",
        "// ====================================================",
        "// Generated from:",
        "// outputs/quantization/quant_scales.json",
        "//",
        "// Regenerate this file whenever the model is retrained",
        "// or the quantization scales are changed.",
        "//",
        "// NOTE: SHIFT values are typically > 31.",
        "// RTL needs a >= 6-bit shift amount and a 64-bit signed",
        "// product (accumulator * M_FIXED) plus rounding constant.",
        "// ====================================================",

        "`ifndef REQUANT_MAP_VH",
        "`define REQUANT_MAP_VH",

        ""
    ]


    for entry in entries:

        layer_name = (
            entry["layer"]
        )


        macro_base = (
            layer_name
            .upper()
            .replace(".", "_")
        )


        # ----------------------------------------------------
        # Final FC layer
        # ----------------------------------------------------

        if entry["m_fixed"] is None:

            lines.append(
                f"// {layer_name}: "
                f"{entry['note']}"
            )

            lines.append("")

            continue


        # ----------------------------------------------------
        # Comment containing floating-point parameters
        # ----------------------------------------------------

        lines.append(
            f"// {layer_name}"
        )

        lines.append(
            f"// M_FLOAT = "
            f"{entry['m_float']:.12f}"
        )

        lines.append(
            f"// weight_scale = "
            f"{entry['weight_scale']:.12f}"
        )

        lines.append(
            f"// input_scale = "
            f"{entry['input_scale']:.12f}"
        )

        lines.append(
            f"// output_scale = "
            f"{entry['output_scale']:.12f}"
        )

        lines.append(
            f"// output_scale_source = "
            f"{entry['output_scale_source']}"
        )


        # ----------------------------------------------------
        # Verilog defines
        # ----------------------------------------------------

        lines.append(
            f"`define REQUANT_M_{macro_base} "
            f"32'sd{entry['m_fixed']}"
        )


        lines.append(
            f"`define REQUANT_SHIFT_{macro_base} "
            f"{entry['shift']}"
        )


        lines.append("")


    lines.append(
        "`endif // REQUANT_MAP_VH"
    )


    with open(
        REQUANT_VH_PATH,
        "w"
    ) as f:

        f.write(
            "\n".join(lines)
            + "\n"
        )


    print(
        "[SUCCESS] Wrote Verilog header:"
    )

    print(
        f"          {REQUANT_VH_PATH}"
    )


# ============================================================
# PRINT TABLE
# ============================================================

def print_table(
    entries
):

    print()

    print(
        f"{'Layer':22s} | "
        f"{'W Scale':>12s} | "
        f"{'In Scale':>12s} | "
        f"{'Out Scale':>12s} | "
        f"{'M Float':>12s} | "
        f"{'M_FIXED':>11s} | "
        f"{'SHIFT':>5s}"
    )


    print(
        "-" * 115
    )


    for entry in entries:

        layer = entry["layer"]


        if entry["m_fixed"] is None:

            print(
                f"{layer:22s} | "
                f"{'--':>12s} | "
                f"{'--':>12s} | "
                f"{'--':>12s} | "
                f"{'--':>12s} | "
                f"{'--':>11s} | "
                f"{'--':>5s}"
            )

            continue


        print(
            f"{layer:22s} | "
            f"{entry['weight_scale']:12.8f} | "
            f"{entry['input_scale']:12.8f} | "
            f"{entry['output_scale']:12.8f} | "
            f"{entry['m_float']:12.9f} | "
            f"{entry['m_fixed']:11d} | "
            f"{entry['shift']:5d}"
        )


# ============================================================
# MAIN
# ============================================================

def main():

    print("=" * 115)

    print(
        "MobileNetV1 CIFAR-10 "
        "Requantization Parameter Generator"
    )

    print("=" * 115)


    print(
        f"[INFO] Quantization input:"
        f"\n       {SCALES_PATH}"
    )


    # --------------------------------------------------------
    # Build map
    # --------------------------------------------------------

    entries = (
        build_requant_map()
    )


    # --------------------------------------------------------
    # Print results
    # --------------------------------------------------------

    print_table(
        entries
    )


    # --------------------------------------------------------
    # Save outputs
    # --------------------------------------------------------

    write_json(
        entries
    )


    write_verilog_header(
        entries
    )


    # --------------------------------------------------------
    # Summary
    # --------------------------------------------------------

    print()

    print(
        "[SUCCESS] Requantization generation complete."
    )

    print(
        f"[INFO] Layers processed: "
        f"{len(entries)}"
    )

    print(
        "[INFO] Final FC layer uses raw "
        "INT32 argmax."
    )


    print("=" * 115)


# ============================================================
# ENTRY POINT
# ============================================================

if __name__ == "__main__":
    main()