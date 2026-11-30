"""
============================================================
MobileNetV1 CIFAR-10
4-MAC SOFTWARE GOLDEN MODEL
============================================================

Purpose:
    Generate the software reference output that the FPGA RTL
    must reproduce.

Current architecture:

    Input       : 3 x 32 x 32

    STEM        : 3   -> 64
    DW1         : 64  -> 64
    PW1         : 64  -> 64

    DW2         : 64  -> 64    stride 2
    PW2         : 64  -> 128

    DW3         : 128 -> 128
    PW3         : 128 -> 128

    DW4         : 128 -> 128   stride 2
    PW4         : 128 -> 256

    DW5         : 256 -> 256
    PW5         : 256 -> 256

    DW6         : 256 -> 256
    PW6         : 256 -> 256

    DW7         : 256 -> 256
    PW7         : 256 -> 256

    GAP         : 256
    FC          : 256 -> 10

Hardware parallelism:

    4 MACs / cycle

Important:
    4-MAC parallelism changes execution grouping/throughput,
    NOT the mathematical result.

Data sources:

    fpga_mem/weights_bias/*.mem
    outputs/quantization/quant_scales.json
    outputs/quantization/requant_map.json

Output:

    outputs/verification/golden/
"""

import os
import json
import argparse
from pathlib import Path

import numpy as np
from torchvision import datasets, transforms


# ============================================================
# CONFIGURATION
# ============================================================

MACS_PER_CYCLE = 4

NUM_CLASSES = 10

INPUT_CHANNELS = 3
INPUT_HEIGHT = 32
INPUT_WIDTH = 32


# ============================================================
# PROJECT PATHS
# ============================================================

SCRIPT_DIR = os.path.dirname(
    os.path.abspath(__file__)
)

PROJECT_ROOT = os.path.dirname(
    SCRIPT_DIR
)


QUANT_DIR = os.path.join(
    PROJECT_ROOT,
    "outputs",
    "quantization"
)


MEM_DIR = os.path.join(
    PROJECT_ROOT,
    "fpga_mem",
    "weights_bias"
)



GOLDEN_DIR = os.path.join(
    PROJECT_ROOT,
    "outputs",
    "verification",
    "golden"
)


os.makedirs(
    GOLDEN_DIR,
    exist_ok=True
)


# ============================================================
# INPUT FILES
# ============================================================

QUANT_SCALES_FILE = os.path.join(
    QUANT_DIR,
    "quant_scales.json"
)


REQUANT_FILE = os.path.join(
    QUANT_DIR,
    "requant_map.json"
)


# ============================================================
# GUI INPUT MEMORY (optional golden input source)
# ============================================================

INPUT_MEM_FILE = os.path.join(
    PROJECT_ROOT,
    "fpga_mem",
    "input",
    "input_image.mem"
)

# Must match INPUT_LAYOUT in gui.py ("HWC" or "CHW").
GUI_INPUT_LAYOUT = "HWC"


# ============================================================
# CIFAR-10 NORMALIZATION
# ============================================================

CIFAR_MEAN = [
    0.4914,
    0.4822,
    0.4465
]

CIFAR_STD = [
    0.2470,
    0.2435,
    0.2616
]


# ============================================================
# MEMORY FILE MAPPING
# ============================================================

MEM_FILES = {

    "stem.conv": (
        "stem_weights.mem",
        "stem_bias.mem"
    ),

    "dw_sep_1.depthwise": (
        "dw1_weights.mem",
        "dw1_bias.mem"
    ),

    "dw_sep_1.pointwise": (
        "pw1_weights.mem",
        "pw1_bias.mem"
    ),

    "dw_sep_2.depthwise": (
        "dw2_weights.mem",
        "dw2_bias.mem"
    ),

    "dw_sep_2.pointwise": (
        "pw2_weights.mem",
        "pw2_bias.mem"
    ),

    "dw_sep_3.depthwise": (
        "dw3_weights.mem",
        "dw3_bias.mem"
    ),

    "dw_sep_3.pointwise": (
        "pw3_weights.mem",
        "pw3_bias.mem"
    ),

    "dw_sep_4.depthwise": (
        "dw4_weights.mem",
        "dw4_bias.mem"
    ),

    "dw_sep_4.pointwise": (
        "pw4_weights.mem",
        "pw4_bias.mem"
    ),

    "dw_sep_5.depthwise": (
        "dw5_weights.mem",
        "dw5_bias.mem"
    ),

    "dw_sep_5.pointwise": (
        "pw5_weights.mem",
        "pw5_bias.mem"
    ),

    "dw_sep_6.depthwise": (
        "dw6_weights.mem",
        "dw6_bias.mem"
    ),

    "dw_sep_6.pointwise": (
        "pw6_weights.mem",
        "pw6_bias.mem"
    ),

    "dw_sep_7.depthwise": (
        "dw7_weights.mem",
        "dw7_bias.mem"
    ),

    "dw_sep_7.pointwise": (
        "pw7_weights.mem",
        "pw7_bias.mem"
    ),

    "fc": (
        "fc_weights.mem",
        "fc_bias.mem"
    ),
}


# ============================================================
# JSON LOADING
# ============================================================

def load_json(path):

    if not os.path.exists(path):

        raise FileNotFoundError(
            f"\nFile not found:\n"
            f"{path}"
        )

    with open(
        path,
        "r"
    ) as f:

        return json.load(f)


# ============================================================
# LOAD QUANTIZATION DATA
# ============================================================

def load_quantization_data():

    scales = load_json(
        QUANT_SCALES_FILE
    )

    requant = load_json(
        REQUANT_FILE
    )

    if "activation_scales" not in scales:

        raise KeyError(
            "quant_scales.json does not contain "
            "'activation_scales'."
        )

    return (
        scales,
        requant
    )


# ============================================================
# LOAD INT8 MEMORY
# ============================================================

def load_int8_mem(path):

    if not os.path.exists(path):

        raise FileNotFoundError(
            f"INT8 memory file not found:\n"
            f"{path}"
        )

    values = []

    with open(
        path,
        "r"
    ) as f:

        for line in f:

            line = line.strip()

            if not line:
                continue

            value = int(
                line,
                16
            )

            if value >= 128:

                value -= 256

            values.append(
                value
            )

    return np.asarray(
        values,
        dtype=np.int8
    )


# ============================================================
# LOAD INT32 MEMORY
# ============================================================

def load_int32_mem(path):

    if not os.path.exists(path):

        raise FileNotFoundError(
            f"INT32 memory file not found:\n"
            f"{path}"
        )

    values = []

    with open(
        path,
        "r"
    ) as f:

        for line in f:

            line = line.strip()

            if not line:
                continue

            value = int(
                line,
                16
            )

            if value >= 0x80000000:

                value -= 0x100000000

            values.append(
                value
            )

    return np.asarray(
        values,
        dtype=np.int32
    )


# ============================================================
# LOAD LAYER MEMORY
# ============================================================

def load_layer_memory(
    layer_name
):

    weight_file, bias_file = (
        MEM_FILES[layer_name]
    )

    weight_path = os.path.join(
        MEM_DIR,
        weight_file
    )

    bias_path = os.path.join(
        MEM_DIR,
        bias_file
    )

    weights = load_int8_mem(
        weight_path
    )

    biases = load_int32_mem(
        bias_path
    )

    return (
        weights,
        biases
    )


# ============================================================
# FIND REQUANT ENTRY
# ============================================================

def find_requant_entry(
    requant_map,
    layer_name
):

    """
    The generated requant_map.json is currently a LIST.

    Expected entry conceptually:

        {
            "layer": "stem.conv",
            ...
            "m_fixed": ...,
            "shift": ...
        }

    This function also accepts dictionary formats so that
    the golden model remains robust.
    """

    # --------------------------------------------------------
    # FORMAT 1: LIST
    # --------------------------------------------------------

    if isinstance(
        requant_map,
        list
    ):

        for entry in requant_map:

            if not isinstance(
                entry,
                dict
            ):
                continue

            if entry.get(
                "layer"
            ) == layer_name:

                return entry

        raise KeyError(
            f"No requantization entry found "
            f"for '{layer_name}'."
        )


    # --------------------------------------------------------
    # FORMAT 2: DICTIONARY WITH "layers"
    # --------------------------------------------------------

    if isinstance(
        requant_map,
        dict
    ):

        if "layers" in requant_map:

            layers = requant_map[
                "layers"
            ]

            if isinstance(
                layers,
                dict
            ):

                if layer_name in layers:

                    return layers[
                        layer_name
                    ]

            elif isinstance(
                layers,
                list
            ):

                for entry in layers:

                    if (
                        isinstance(
                            entry,
                            dict
                        )
                        and
                        entry.get(
                            "name"
                        ) == layer_name
                    ):

                        return entry


        # ----------------------------------------------------
        # FORMAT 3: direct dictionary
        # ----------------------------------------------------

        if layer_name in requant_map:

            return requant_map[
                layer_name
            ]


    raise TypeError(
        "Unsupported requant_map format: "
        f"{type(requant_map).__name__}"
    )


# ============================================================
# GET REQUANT PARAMETERS
# ============================================================

def get_requant_parameters(
    requant_map,
    layer_name
):

    entry = find_requant_entry(
        requant_map,
        layer_name
    )

    if "m_fixed" not in entry:

        raise KeyError(
            f"M_FIXED missing for "
            f"{layer_name}"
        )

    if "shift" not in entry:

        raise KeyError(
            f"SHIFT missing for "
            f"{layer_name}"
        )

    return (
        int(entry["m_fixed"]),
        int(entry["shift"])
    )


# ============================================================
# QUANTIZE FLOAT INPUT
# ============================================================

def quantize_input(
    image,
    scale
):

    if scale <= 0:

        raise ValueError(
            "Input activation scale must "
            "be positive."
        )

    q = np.round(
        image / scale
    )

    q = np.clip(
        q,
        -128,
        127
    )

    return q.astype(
        np.int8
    )


# ============================================================
# 4-MAC DOT PRODUCT
# ============================================================

def _dot_product_4mac_explicit(
    input_values,
    weight_values
):

    """
    Explicit 4-MAC accumulation (slow, pure-Python loop).

    Hardware concept:

        cycle 0:
            MAC0 + MAC1 + MAC2 + MAC3

        cycle 1:
            MAC0 + MAC1 + MAC2 + MAC3

        ...

    The final mathematical result is the same
    as a normal dot product.
    """

    length = len(
        input_values
    )

    accumulator = np.int64(0)

    index = 0


    # --------------------------------------------------------
    # Four MACs per cycle
    # --------------------------------------------------------

    while (
        index + 3
        < length
    ):

        a0 = np.int64(
            input_values[index]
        )

        a1 = np.int64(
            input_values[index + 1]
        )

        a2 = np.int64(
            input_values[index + 2]
        )

        a3 = np.int64(
            input_values[index + 3]
        )


        b0 = np.int64(
            weight_values[index]
        )

        b1 = np.int64(
            weight_values[index + 1]
        )

        b2 = np.int64(
            weight_values[index + 2]
        )

        b3 = np.int64(
            weight_values[index + 3]
        )


        accumulator += (
            a0 * b0
            + a1 * b1
            + a2 * b2
            + a3 * b3
        )


        index += 4


    # --------------------------------------------------------
    # Remaining products
    # --------------------------------------------------------

    while index < length:

        accumulator += (
            np.int64(
                input_values[index]
            )
            *
            np.int64(
                weight_values[index]
            )
        )

        index += 1


    return int(
        accumulator
    )


# ============================================================
# FAST DOT PRODUCT (default)
# ============================================================

# False : vectorized int64 dot product (seconds for the whole network)
# True  : explicit cycle-by-cycle 4-MAC loop (very slow, minutes)
#
# Both give IDENTICAL integers: integer addition is exact and
# order-independent, and the accumulators cannot overflow int64.
EXPLICIT_4MAC_LOOP = False


def dot_product_4mac(
    input_values,
    weight_values
):

    if EXPLICIT_4MAC_LOOP:

        return _dot_product_4mac_explicit(
            input_values,
            weight_values
        )

    return int(
        np.dot(
            np.asarray(input_values, dtype=np.int64),
            np.asarray(weight_values, dtype=np.int64)
        )
    )


def verify_fast_dot_product():

    """
    Start-up proof that the vectorized dot product is bit-identical
    to the explicit 4-MAC loop, for the vector lengths used in the
    network (27, 9, 64, 128, 256) plus edge cases.
    """

    rng = np.random.default_rng(12345)

    for length in (
        1, 2, 3, 4, 5, 9, 27, 64, 128, 256
    ):

        for _ in range(200):

            a = rng.integers(
                -128, 128, length
            ).astype(np.int8)

            w = rng.integers(
                -128, 128, length
            ).astype(np.int8)

            fast = int(
                np.dot(
                    a.astype(np.int64),
                    w.astype(np.int64)
                )
            )

            if fast != _dot_product_4mac_explicit(a, w):

                raise RuntimeError(
                    "fast dot product differs from the "
                    f"explicit 4-MAC loop (length {length})"
                )

    print(
        "[SUCCESS] Fast dot product == explicit 4-MAC loop "
        "(10 lengths x 200 random vectors)."
    )


# ============================================================
# STANDARD 3x3 CONVOLUTION
# ============================================================

def conv3x3(
    x,
    weights,
    biases,
    in_channels,
    out_channels,
    height,
    width,
    stride=1
):

    weights = weights.reshape(
        out_channels,
        in_channels,
        3,
        3
    )


    # --------------------------------------------------------
    # SAME-style zero padding
    # --------------------------------------------------------

    padded = np.pad(
        x,
        (
            (0, 0),
            (1, 1),
            (1, 1)
        ),
        mode="constant",
        constant_values=0
    )


    out_height = (
        (height - 1)
        // stride
        + 1
    )


    out_width = (
        (width - 1)
        // stride
        + 1
    )


    output = np.zeros(
        (
            out_channels,
            out_height,
            out_width
        ),
        dtype=np.int64
    )


    for oc in range(
        out_channels
    ):

        kernel = weights[
            oc
        ]


        for oy in range(
            out_height
        ):

            iy = oy * stride


            for ox in range(
                out_width
            ):

                ix = ox * stride


                patch = padded[
                    :,
                    iy:iy + 3,
                    ix:ix + 3
                ]


                output[
                    oc,
                    oy,
                    ox
                ] = (

                    dot_product_4mac(
                        patch.reshape(-1),
                        kernel.reshape(-1)
                    )

                    + np.int64(
                        biases[oc]
                    )
                )


    return output


# ============================================================
# DEPTHWISE 3x3
# ============================================================

def depthwise3x3(
    x,
    weights,
    biases,
    channels,
    height,
    width,
    stride=1
):

    # dw*_weights.mem is padded to 12 bytes/channel (9 real 3x3
    # taps + 3 padding bytes), matching the RTL's 4-byte-aligned
    # per-channel addressing. Strip the padding before reshaping
    # to the real 3x3 kernel.
    weights = weights.reshape(
        channels,
        12
    )[:, :9].reshape(
        channels,
        3,
        3
    )


    padded = np.pad(
        x,
        (
            (0, 0),
            (1, 1),
            (1, 1)
        ),
        mode="constant",
        constant_values=0
    )


    out_height = (
        (height - 1)
        // stride
        + 1
    )


    out_width = (
        (width - 1)
        // stride
        + 1
    )


    output = np.zeros(
        (
            channels,
            out_height,
            out_width
        ),
        dtype=np.int64
    )


    for c in range(
        channels
    ):

        kernel = weights[
            c
        ]


        for oy in range(
            out_height
        ):

            iy = oy * stride


            for ox in range(
                out_width
            ):

                ix = ox * stride


                patch = padded[
                    c,
                    iy:iy + 3,
                    ix:ix + 3
                ]


                output[
                    c,
                    oy,
                    ox
                ] = (

                    dot_product_4mac(
                        patch.reshape(-1),
                        kernel.reshape(-1)
                    )

                    + np.int64(
                        biases[c]
                    )
                )


    return output


# ============================================================
# POINTWISE 1x1
# ============================================================

def pointwise1x1(
    x,
    weights,
    biases,
    in_channels,
    out_channels,
    height,
    width
):

    weights = weights.reshape(
        out_channels,
        in_channels
    )


    output = np.zeros(
        (
            out_channels,
            height,
            width
        ),
        dtype=np.int64
    )


    for oc in range(
        out_channels
    ):

        kernel = weights[
            oc
        ]


        for y in range(
            height
        ):

            for x_pos in range(
                width
            ):

                vector = x[
                    :,
                    y,
                    x_pos
                ]


                output[
                    oc,
                    y,
                    x_pos
                ] = (

                    dot_product_4mac(
                        vector,
                        kernel
                    )

                    + np.int64(
                        biases[oc]
                    )
                )

                if oc == 0 and y == 0 and x_pos == 0:
                    print(
                        f"[GOLDEN PW1 RAW] oc=0 y=0 x=0 "
                        f"accumulator={output[oc, y, x_pos]} "
                        f"bias={biases[oc]}"
                    )
                    print(
                        f"[GOLDEN PW1 RAW] first 8 activation "
                        f"bytes (channels 0-7) = "
                        f"{[int(v) for v in vector[:8]]}"
                    )
                    print(
                        f"[GOLDEN PW1 RAW] first 8 weight "
                        f"bytes (channels 0-7) = "
                        f"{[int(v) for v in kernel[:8]]}"
                    )


    return output


# ============================================================
# REQUANTIZATION
# ============================================================

def requantize(
    accumulator,
    m_fixed,
    shift
):

    """
    Integer requantization:

        output = (accumulator * M_FIXED) >> SHIFT

    Uses signed rounding before right shift.
    """

    acc = np.asarray(
        accumulator,
        dtype=np.int64
    )


    product = (
        acc
        * np.int64(
            m_fixed
        )
    )


    if shift > 0:

        rounding = (
            np.int64(1)
            << np.int64(
                shift - 1
            )
        )


        positive = (
            product >= 0
        )


        product = np.where(
            positive,
            product + rounding,
            product - rounding
        )


        result = (
            product
            >> np.int64(
                shift
            )
        )

    elif shift < 0:

        result = (
            product
            << np.int64(
                -shift
            )
        )

    else:

        result = product


    return result


# ============================================================
# RELU + INT8 SATURATION
# ============================================================

def relu_int8(
    values
):

    values = np.maximum(
        values,
        0
    )

    values = np.minimum(
        values,
        127
    )

    return values.astype(
        np.int8
    )


# ============================================================
# REQUANTIZE + RELU
# ============================================================

def requantize_layer(
    accumulator,
    layer_name,
    requant_map,
    relu=True
):

    m_fixed, shift = (
        get_requant_parameters(
            requant_map,
            layer_name
        )
    )


    output = requantize(
        accumulator,
        m_fixed,
        shift
    )


    if relu:

        output = relu_int8(
            output
        )

    else:

        output = np.clip(
            output,
            -128,
            127
        ).astype(
            np.int8
        )


    return output


# ============================================================
# SAVE FEATURE MAP
# ============================================================

def save_feature_map(
    name,
    tensor
):

    safe_name = (
        name
        .replace(
            ".",
            "_"
        )
    )


    path = os.path.join(
        GOLDEN_DIR,
        safe_name + ".npy"
    )


    np.save(
        path,
        tensor
    )


    return path



# ============================================================
# STEM DEBUG / RTL ADDRESS COMPARISON
# ============================================================

def print_stem_rtl_debug(stem_output):
    """
    Print the first logical STEM addresses in the exact RTL
    channel-major address convention:

        logical_addr = channel*1024 + y*32 + x

    Also saves a simple text file that can be compared with
    the RTL DW1 activation-read log.
    """

    print()
    print("=" * 75)
    print("STEM GOLDEN DEBUG - RTL ADDRESS ORDER")
    print("=" * 75)

    print(f"STEM shape : {stem_output.shape}")
    print(f"STEM dtype : {stem_output.dtype}")

    debug_path = os.path.join(
        GOLDEN_DIR,
        "stem_rtl_debug.txt"
    )

    with open(debug_path, "w") as f:
        f.write("STEM GOLDEN DEBUG\n")
        f.write("=================\n")
        f.write(f"shape={stem_output.shape}\n")
        f.write(f"dtype={stem_output.dtype}\n\n")

        # First 64 logical addresses = channel 0, y=0..1
        # in channel-major C-order.
        for addr in range(min(128, stem_output.size)):
            channel = addr // (32 * 32)
            rem = addr % (32 * 32)
            y = rem // 32
            x_pos = rem % 32
            value = int(stem_output[channel, y, x_pos])

            line = (
                f"ADDR={addr:5d} "
                f"CH={channel:3d} "
                f"Y={y:2d} "
                f"X={x_pos:2d} "
                f"VALUE={value:4d}\n"
            )

            print(line, end="")
            f.write(line)

        # Exact addresses seen in the current RTL DW1 debug.
        selected_addresses = [
            0, 1, 2, 3,
            32, 33, 34, 35,
            4, 5, 6, 7,
            36, 37, 38, 39,
            8, 9, 10, 11,
            40, 41, 42,
            1024, 1025
        ]

        print()
        print("SELECTED RTL DW1 ADDRESSES")
        print("--------------------------")
        f.write("\nSELECTED RTL DW1 ADDRESSES\n")
        f.write("--------------------------\n")

        for addr in selected_addresses:
            channel = addr // (32 * 32)
            rem = addr % (32 * 32)
            y = rem // 32
            x_pos = rem % 32
            value = int(stem_output[channel, y, x_pos])

            line = (
                f"ADDR={addr:5d} "
                f"CH={channel:3d} "
                f"Y={y:2d} "
                f"X={x_pos:2d} "
                f"GOLDEN={value:4d}\n"
            )

            print(line, end="")
            f.write(line)

    print()
    print(f"[SUCCESS] STEM debug saved to:")
    print(f"          {debug_path}")
    print("=" * 75)
    print()


# ============================================================
# LAYER GOLDEN MEM EXPORT
# ============================================================

def write_int8_mem(path, tensor):
    """
    Write an INT8 tensor as one unsigned two's-complement byte
    per line.

    Ordering:
        CHW C-order

    This matches the RTL address convention:
        addr = channel*H*W + y*W + x
    """

    arr = np.asarray(tensor, dtype=np.int8)

    with open(path, "w") as f:
        for value in arr.flatten(order="C"):
            f.write(f"{int(value) & 0xFF:02X}\n")


def export_layer_golden_mem(layer_name, tensor):
    """
    Export an intermediate golden feature map into:

        fpga_mem/golden_layers/

    Example:
        stem.conv -> stem_output.mem
        dw_sep_1.depthwise -> dw1_output.mem
        dw_sep_1.pointwise -> pw1_output.mem
    """

    golden_layer_dir = os.path.join(
        PROJECT_ROOT,
        "fpga_mem",
        "golden_layers"
    )

    os.makedirs(
        golden_layer_dir,
        exist_ok=True
    )

    output_names = {
        "stem.conv": "stem_output.mem",

        "dw_sep_1.depthwise": "dw1_output.mem",
        "dw_sep_1.pointwise": "pw1_output.mem",

        "dw_sep_2.depthwise": "dw2_output.mem",
        "dw_sep_2.pointwise": "pw2_output.mem",

        "dw_sep_3.depthwise": "dw3_output.mem",
        "dw_sep_3.pointwise": "pw3_output.mem",

        "dw_sep_4.depthwise": "dw4_output.mem",
        "dw_sep_4.pointwise": "pw4_output.mem",

        "dw_sep_5.depthwise": "dw5_output.mem",
        "dw_sep_5.pointwise": "pw5_output.mem",

        "dw_sep_6.depthwise": "dw6_output.mem",
        "dw_sep_6.pointwise": "pw6_output.mem",

        "dw_sep_7.depthwise": "dw7_output.mem",
        "dw_sep_7.pointwise": "pw7_output.mem",
    }

    if layer_name not in output_names:
        raise KeyError(
            f"No golden .mem filename configured for "
            f"layer '{layer_name}'."
        )

    tensor = np.asarray(
        tensor,
        dtype=np.int8
    )

    output_path = os.path.join(
        golden_layer_dir,
        output_names[layer_name]
    )

    write_int8_mem(
        output_path,
        tensor
    )

    print(
        f"        golden MEM = {output_path}"
    )

    print(
        f"        MEM values = {tensor.size:,}"
    )

    print(
        f"        MEM shape  = {tensor.shape}"
    )

    return output_path


def export_gap_golden_mem(tensor):
    """
    Export the 256-element GAP vector.
    """

    golden_layer_dir = os.path.join(
        PROJECT_ROOT,
        "fpga_mem",
        "golden_layers"
    )

    os.makedirs(
        golden_layer_dir,
        exist_ok=True
    )

    output_path = os.path.join(
        golden_layer_dir,
        "gap_output.mem"
    )

    tensor = np.asarray(
        tensor,
        dtype=np.int8
    )

    write_int8_mem(
        output_path,
        tensor
    )

    print(
        f"        golden MEM = {output_path}"
    )

    print(
        f"        MEM values = {tensor.size:,}"
    )

    return output_path


def export_fc_golden_mem(logits):
    """
    Export the 10 FC INT32 logits.

    One signed 32-bit two's-complement word per line.
    """

    golden_layer_dir = os.path.join(
        PROJECT_ROOT,
        "fpga_mem",
        "golden_layers"
    )

    os.makedirs(
        golden_layer_dir,
        exist_ok=True
    )

    output_path = os.path.join(
        golden_layer_dir,
        "fc_output.mem"
    )

    logits = np.asarray(
        logits,
        dtype=np.int64
    )

    with open(output_path, "w") as f:
        for value in logits:
            f.write(
                f"{int(value) & 0xFFFFFFFF:08X}\n"
            )

    print(
        f"        golden MEM = {output_path}"
    )

    print(
        f"        MEM values = {logits.size:,}"
    )

    return output_path


def load_gui_input_mem():
    """
    Load the quantized image written by gui.py
    (fpga_mem/input/input_image.mem) and return it as CHW int8,
    which is what the golden model works in.
    """

    values = load_int8_mem(
        INPUT_MEM_FILE
    )

    if values.size != 3 * 32 * 32:

        raise RuntimeError(
            f"{INPUT_MEM_FILE}: expected 3072 values, "
            f"got {values.size}."
        )

    if GUI_INPUT_LAYOUT == "HWC":

        return (
            values
            .reshape(32, 32, 3)
            .transpose(2, 0, 1)
            .copy()
        )

    if GUI_INPUT_LAYOUT == "CHW":

        return values.reshape(3, 32, 32).copy()

    raise ValueError(
        f"Unknown GUI_INPUT_LAYOUT: {GUI_INPUT_LAYOUT}"
    )


def export_input_golden_mem(x_chw):
    """
    Export the quantized network input in BOTH memory orders so the
    testbench can load whichever the stem address generator uses:

        input_quantized_chw.mem : addr = c*1024 + y*32 + x
        input_quantized_hwc.mem : addr = (y*32 + x)*3 + c
    """

    golden_layer_dir = os.path.join(
        PROJECT_ROOT,
        "fpga_mem",
        "golden_layers"
    )

    os.makedirs(
        golden_layer_dir,
        exist_ok=True
    )

    x_chw = np.asarray(
        x_chw,
        dtype=np.int8
    )

    write_int8_mem(
        os.path.join(
            golden_layer_dir,
            "input_quantized_chw.mem"
        ),
        x_chw
    )

    write_int8_mem(
        os.path.join(
            golden_layer_dir,
            "input_quantized_hwc.mem"
        ),
        x_chw.transpose(1, 2, 0)
    )

    print(
        "        golden input MEM (CHW + HWC) written to "
        f"{golden_layer_dir}"
    )


def export_layer_manifest():
    """
    Write a manifest describing all standalone RTL golden
    files.
    """

    golden_layer_dir = os.path.join(
        PROJECT_ROOT,
        "fpga_mem",
        "golden_layers"
    )

    os.makedirs(
        golden_layer_dir,
        exist_ok=True
    )

    manifest = {
        "format": "INT8_HEX_PER_LINE",
        "tensor_layout": "CHW",
        "int8_encoding": "two_complement",
        "layers": [
            {
                "name": "input_quantized_chw",
                "file": "input_quantized_chw.mem",
                "dtype": "int8",
                "shape": [3, 32, 32]
            },
            {
                "name": "input_quantized_hwc",
                "file": "input_quantized_hwc.mem",
                "dtype": "int8",
                "shape": [32, 32, 3]
            },

            {
                "name": "stem.conv",
                "file": "stem_output.mem",
                "dtype": "int8",
                "shape": [64, 32, 32]
            },

            {
                "name": "dw_sep_1.depthwise",
                "file": "dw1_output.mem",
                "dtype": "int8",
                "shape": [64, 32, 32]
            },
            {
                "name": "dw_sep_1.pointwise",
                "file": "pw1_output.mem",
                "dtype": "int8",
                "shape": [64, 32, 32]
            },

            {
                "name": "dw_sep_2.depthwise",
                "file": "dw2_output.mem",
                "dtype": "int8",
                "shape": [64, 16, 16]
            },
            {
                "name": "dw_sep_2.pointwise",
                "file": "pw2_output.mem",
                "dtype": "int8",
                "shape": [128, 16, 16]
            },

            {
                "name": "dw_sep_3.depthwise",
                "file": "dw3_output.mem",
                "dtype": "int8",
                "shape": [128, 16, 16]
            },
            {
                "name": "dw_sep_3.pointwise",
                "file": "pw3_output.mem",
                "dtype": "int8",
                "shape": [128, 16, 16]
            },

            {
                "name": "dw_sep_4.depthwise",
                "file": "dw4_output.mem",
                "dtype": "int8",
                "shape": [128, 8, 8]
            },
            {
                "name": "dw_sep_4.pointwise",
                "file": "pw4_output.mem",
                "dtype": "int8",
                "shape": [256, 8, 8]
            },

            {
                "name": "dw_sep_5.depthwise",
                "file": "dw5_output.mem",
                "dtype": "int8",
                "shape": [256, 8, 8]
            },
            {
                "name": "dw_sep_5.pointwise",
                "file": "pw5_output.mem",
                "dtype": "int8",
                "shape": [256, 8, 8]
            },

            {
                "name": "dw_sep_6.depthwise",
                "file": "dw6_output.mem",
                "dtype": "int8",
                "shape": [256, 8, 8]
            },
            {
                "name": "dw_sep_6.pointwise",
                "file": "pw6_output.mem",
                "dtype": "int8",
                "shape": [256, 8, 8]
            },

            {
                "name": "dw_sep_7.depthwise",
                "file": "dw7_output.mem",
                "dtype": "int8",
                "shape": [256, 8, 8]
            },
            {
                "name": "dw_sep_7.pointwise",
                "file": "pw7_output.mem",
                "dtype": "int8",
                "shape": [256, 8, 8]
            },

            {
                "name": "gap",
                "file": "gap_output.mem",
                "dtype": "int8",
                "shape": [256]
            },

            {
                "name": "fc",
                "file": "fc_output.mem",
                "dtype": "int32",
                "shape": [10]
            }
        ]
    }

    path = os.path.join(
        golden_layer_dir,
        "layer_manifest.json"
    )

    with open(path, "w") as f:
        json.dump(
            manifest,
            f,
            indent=2
        )

    print(
        f"[SUCCESS] Layer manifest saved:"
        f"\n          {path}"
    )

    return path


# ============================================================
# STEM
# ============================================================

def run_stem(
    x,
    requant_map
):

    print(
        "[LAYER] STEM"
    )


    weights, biases = (
        load_layer_memory(
            "stem.conv"
        )
    )


    accumulator = conv3x3(
        x,
        weights,
        biases,
        in_channels=3,
        out_channels=64,
        height=32,
        width=32,
        stride=1
    )


    output = requantize_layer(
        accumulator,
        "stem.conv",
        requant_map,
        relu=True
    )


    save_feature_map(
        "stem.conv",
        output
    )

    export_layer_golden_mem(
        "stem.conv",
        output
    )


    print(
        f"        output shape = "
        f"{output.shape}"
    )


    return output


# ============================================================
# DEPTHWISE
# ============================================================

def run_dw(
    x,
    layer_name,
    channels,
    height,
    width,
    stride,
    requant_map
):

    print(
        f"[LAYER] {layer_name}"
    )


    weights, biases = (
        load_layer_memory(
            layer_name
        )
    )


    accumulator = depthwise3x3(
        x,
        weights,
        biases,
        channels,
        height,
        width,
        stride
    )


    output = requantize_layer(
        accumulator,
        layer_name,
        requant_map,
        relu=True
    )


    save_feature_map(
        layer_name,
        output
    )

    export_layer_golden_mem(
        layer_name,
        output
    )


    print(
        f"        output shape = "
        f"{output.shape}"
    )


    return output


# ============================================================
# POINTWISE
# ============================================================

def run_pw(
    x,
    layer_name,
    in_channels,
    out_channels,
    height,
    width,
    requant_map
):

    print(
        f"[LAYER] {layer_name}"
    )


    weights, biases = (
        load_layer_memory(
            layer_name
        )
    )


    accumulator = pointwise1x1(
        x,
        weights,
        biases,
        in_channels,
        out_channels,
        height,
        width
    )


    output = requantize_layer(
        accumulator,
        layer_name,
        requant_map,
        relu=True
    )


    save_feature_map(
        layer_name,
        output
    )

    export_layer_golden_mem(
        layer_name,
        output
    )


    print(
        f"        output shape = "
        f"{output.shape}"
    )


    return output


# ============================================================
# GLOBAL AVERAGE POOL
# ============================================================

def global_average_pool(
    x
):

    channels, height, width = (
        x.shape
    )


    values = x.astype(
        np.int64
    )


    sums = np.sum(
        values,
        axis=(1, 2)
    )


    divisor = (
        height * width
    )


    # --------------------------------------------------------
    # Signed rounded division
    # --------------------------------------------------------

    positive = (
        sums >= 0
    )


    pooled = np.where(
        positive,
        (
            sums
            + divisor // 2
        )
        // divisor,

        (
            sums
            - divisor // 2
        )
        // divisor
    )


    pooled = np.clip(
        pooled,
        -128,
        127
    )


    return pooled.astype(
        np.int8
    )


# ============================================================
# FC
# ============================================================

def run_fc(
    x
):

    print(
        "[LAYER] FC"
    )


    weights, biases = (
        load_layer_memory(
            "fc"
        )
    )


    weights = weights.reshape(
        10,
        256
    )


    logits = np.zeros(
        10,
        dtype=np.int64
    )


    for class_index in range(
        10
    ):

        logits[
            class_index
        ] = (

            dot_product_4mac(
                x,
                weights[
                    class_index
                ]
            )

            + np.int64(
                biases[class_index]
            )
        )


    return logits


# ============================================================
# COMPLETE INFERENCE
# ============================================================

def run_inference(
    image,
    scales,
    requant_map,
    quantized_input=None
):

    activation_scales = (
        scales[
            "activation_scales"
        ]
    )


    # ========================================================
    # INPUT QUANTIZATION
    # ========================================================

    input_scale = float(
        activation_scales[
            "stem.conv"
        ]
    )


    print(
        f"\n[INPUT] Activation scale = "
        f"{input_scale:.10f}"
    )


    if quantized_input is not None:

        # Already-quantized CHW int8 image (e.g. from gui.py)
        x = np.asarray(
            quantized_input,
            dtype=np.int8
        )

    else:

        x = quantize_input(
            image,
            input_scale
        )


    save_feature_map(
        "input_quantized",
        x
    )

    export_input_golden_mem(
        x
    )


    print(
        f"[INPUT] Shape = "
        f"{x.shape}"
    )


    # ========================================================
    # STEM
    # ========================================================

    x = run_stem(
        x,
        requant_map
    )

    # Debug the exact STEM tensor values that RTL DW1 should read.
    print_stem_rtl_debug(x)


    # ========================================================
    # DW1 / PW1
    # ========================================================

    x = run_dw(
        x,
        "dw_sep_1.depthwise",
        channels=64,
        height=32,
        width=32,
        stride=1,
        requant_map=requant_map
    )


    x = run_pw(
        x,
        "dw_sep_1.pointwise",
        in_channels=64,
        out_channels=64,
        height=32,
        width=32,
        requant_map=requant_map
    )


    # ========================================================
    # DW2 / PW2
    # ========================================================

    x = run_dw(
        x,
        "dw_sep_2.depthwise",
        channels=64,
        height=32,
        width=32,
        stride=2,
        requant_map=requant_map
    )


    x = run_pw(
        x,
        "dw_sep_2.pointwise",
        in_channels=64,
        out_channels=128,
        height=16,
        width=16,
        requant_map=requant_map
    )


    # ========================================================
    # DW3 / PW3
    # ========================================================

    x = run_dw(
        x,
        "dw_sep_3.depthwise",
        channels=128,
        height=16,
        width=16,
        stride=1,
        requant_map=requant_map
    )


    x = run_pw(
        x,
        "dw_sep_3.pointwise",
        in_channels=128,
        out_channels=128,
        height=16,
        width=16,
        requant_map=requant_map
    )


    # ========================================================
    # DW4 / PW4
    # ========================================================

    x = run_dw(
        x,
        "dw_sep_4.depthwise",
        channels=128,
        height=16,
        width=16,
        stride=2,
        requant_map=requant_map
    )


    x = run_pw(
        x,
        "dw_sep_4.pointwise",
        in_channels=128,
        out_channels=256,
        height=8,
        width=8,
        requant_map=requant_map
    )


    # ========================================================
    # DW5 / PW5
    # ========================================================

    x = run_dw(
        x,
        "dw_sep_5.depthwise",
        channels=256,
        height=8,
        width=8,
        stride=1,
        requant_map=requant_map
    )


    x = run_pw(
        x,
        "dw_sep_5.pointwise",
        in_channels=256,
        out_channels=256,
        height=8,
        width=8,
        requant_map=requant_map
    )


    # ========================================================
    # DW6 / PW6
    # ========================================================

    x = run_dw(
        x,
        "dw_sep_6.depthwise",
        channels=256,
        height=8,
        width=8,
        stride=1,
        requant_map=requant_map
    )


    x = run_pw(
        x,
        "dw_sep_6.pointwise",
        in_channels=256,
        out_channels=256,
        height=8,
        width=8,
        requant_map=requant_map
    )


    # ========================================================
    # DW7 / PW7
    # ========================================================

    x = run_dw(
        x,
        "dw_sep_7.depthwise",
        channels=256,
        height=8,
        width=8,
        stride=1,
        requant_map=requant_map
    )


    x = run_pw(
        x,
        "dw_sep_7.pointwise",
        in_channels=256,
        out_channels=256,
        height=8,
        width=8,
        requant_map=requant_map
    )


    # ========================================================
    # GLOBAL AVERAGE POOL
    # ========================================================

    print(
        "[LAYER] GAP"
    )


    pooled = global_average_pool(
        x
    )


    save_feature_map(
        "gap",
        pooled
    )

    export_gap_golden_mem(
        pooled
    )


    print(
        f"        output shape = "
        f"{pooled.shape}"
    )


    # ========================================================
    # FC
    # ========================================================

    logits = run_fc(
        pooled
    )

    export_fc_golden_mem(
        logits
    )


    # ========================================================
    # ARGMAX
    # ========================================================

    prediction = int(
        np.argmax(
            logits
        )
    )


    return (
        prediction,
        logits,
        pooled
    )


# ============================================================
# LOAD CIFAR-10
# ============================================================

def load_test_dataset():

    transform = transforms.Compose([
        transforms.ToTensor(),

        transforms.Normalize(
            mean=CIFAR_MEAN,
            std=CIFAR_STD
        ),
    ])


    dataset = datasets.CIFAR10(
        root=os.path.join(
            PROJECT_ROOT,
            "data"
        ),
        train=False,
        download=False,
        transform=transform
    )


    return dataset


# ============================================================
# VERIFY MEMORY COUNTS
# ============================================================

def verify_memory_files():

    print(
        "\n[STEP] Verifying hardware memory files..."
    )


    expected_counts = {

        "stem.conv": (
            1728,
            64
        ),

        "dw_sep_1.depthwise": (
            768,
            64
        ),

        "dw_sep_1.pointwise": (
            4096,
            64
        ),

        "dw_sep_2.depthwise": (
            768,
            64
        ),

        "dw_sep_2.pointwise": (
            8192,
            128
        ),

        "dw_sep_3.depthwise": (
            1536,
            128
        ),

        "dw_sep_3.pointwise": (
            16384,
            128
        ),

        "dw_sep_4.depthwise": (
            1536,
            128
        ),

        "dw_sep_4.pointwise": (
            32768,
            256
        ),

        "dw_sep_5.depthwise": (
            3072,
            256
        ),

        "dw_sep_5.pointwise": (
            65536,
            256
        ),

        "dw_sep_6.depthwise": (
            3072,
            256
        ),

        "dw_sep_6.pointwise": (
            65536,
            256
        ),

        "dw_sep_7.depthwise": (
            3072,
            256
        ),

        "dw_sep_7.pointwise": (
            65536,
            256
        ),

        "fc": (
            2560,
            10
        ),
    }


    total_weights = 0
    total_biases = 0


    for layer_name, expected in (
        expected_counts.items()
    ):

        weights, biases = (
            load_layer_memory(
                layer_name
            )
        )


        expected_weights = expected[0]
        expected_biases = expected[1]


        if len(weights) != (
            expected_weights
        ):

            raise RuntimeError(
                f"{layer_name}: weight count "
                f"mismatch. "
                f"Expected {expected_weights}, "
                f"got {len(weights)}."
            )


        if len(biases) != (
            expected_biases
        ):

            raise RuntimeError(
                f"{layer_name}: bias count "
                f"mismatch. "
                f"Expected {expected_biases}, "
                f"got {len(biases)}."
            )


        total_weights += len(
            weights
        )

        total_biases += len(
            biases
        )


        print(
            f"  {layer_name:25s} "
            f"W={len(weights):7,d} "
            f"B={len(biases):4,d}  OK"
        )


    print(
        f"\n[INFO] Total weights: "
        f"{total_weights:,}"
    )

    print(
        f"[INFO] Total biases: "
        f"{total_biases:,}"
    )


    if total_weights != 276160:

        raise RuntimeError(
            "Global weight count mismatch."
        )


    if total_biases != 2570:

        raise RuntimeError(
            "Global bias count mismatch."
        )


    print(
        "[SUCCESS] Hardware memory verification passed."
    )


# ============================================================
# MAIN
# ============================================================

def parse_args():

    parser = argparse.ArgumentParser(
        description="4-MAC software golden model"
    )

    parser.add_argument(
        "--index",
        type=int,
        default=0,
        help="CIFAR-10 test-set index to run (default: 0)"
    )

    parser.add_argument(
        "--input-mem",
        action="store_true",
        help=(
            "Use fpga_mem/input/input_image.mem (written by gui.py) "
            "instead of a CIFAR-10 test image, so the golden data "
            "matches exactly what the testbench loads."
        )
    )

    parser.add_argument(
        "--explicit-4mac",
        action="store_true",
        help=(
            "Use the slow explicit cycle-by-cycle 4-MAC loop "
            "(identical results, takes minutes)."
        )
    )

    return parser.parse_args()


def main():

    args = parse_args()

    print()
    print("=" * 75)

    print(
        "MobileNetV1 CIFAR-10 "
        "4-MAC SOFTWARE GOLDEN MODEL"
    )

    print("=" * 75)


    print(
        f"[INFO] MACs per cycle: "
        f"{MACS_PER_CYCLE}"
    )


    print(
        f"[INFO] Memory directory:"
        f"\n       {MEM_DIR}"
    )


    print(
        f"[INFO] Golden directory:"
        f"\n       {GOLDEN_DIR}"
    )


    # ========================================================
    # VERIFY MEMORY
    # ========================================================

    verify_memory_files()

    global EXPLICIT_4MAC_LOOP

    if args.explicit_4mac:

        EXPLICIT_4MAC_LOOP = True

        print(
            "[INFO] Using the explicit (slow) 4-MAC loop."
        )

    else:

        verify_fast_dot_product()


    # ========================================================
    # LOAD QUANTIZATION
    # ========================================================

    print(
        "\n[STEP] Loading quantization data..."
    )


    scales, requant_map = (
        load_quantization_data()
    )


    print(
        "[SUCCESS] Quantization data loaded."
    )


    # ========================================================
    # VERIFY ALL REQUANT ENTRIES
    # ========================================================

    print(
        "\n[STEP] Verifying requantization map..."
    )


    for layer_name in (
        [
            "stem.conv",

            "dw_sep_1.depthwise",
            "dw_sep_1.pointwise",

            "dw_sep_2.depthwise",
            "dw_sep_2.pointwise",

            "dw_sep_3.depthwise",
            "dw_sep_3.pointwise",

            "dw_sep_4.depthwise",
            "dw_sep_4.pointwise",

            "dw_sep_5.depthwise",
            "dw_sep_5.pointwise",

            "dw_sep_6.depthwise",
            "dw_sep_6.pointwise",

            "dw_sep_7.depthwise",
            "dw_sep_7.pointwise",
        ]
    ):

        m_fixed, shift = (
            get_requant_parameters(
                requant_map,
                layer_name
            )
        )


        print(
            f"  {layer_name:25s} "
            f"M_FIXED={m_fixed:12d} "
            f"SHIFT={shift:2d}"
        )


    print(
        "[SUCCESS] Requantization map verified."
    )


    # ========================================================
    # SELECT INPUT IMAGE
    # ========================================================

    quantized_input = None
    test_index = None
    label = None
    image = None


    if args.input_mem:

        print(
            "\n[STEP] Loading quantized input from GUI memory file..."
        )

        quantized_input = load_gui_input_mem()

        print(
            f"[SUCCESS] Input MEM: {INPUT_MEM_FILE}"
        )

    else:

        print(
            "\n[STEP] Loading CIFAR-10 test set..."
        )

        dataset = load_test_dataset()

        print(
            f"[SUCCESS] Test images: "
            f"{len(dataset):,}"
        )

        test_index = args.index

        if not (0 <= test_index < len(dataset)):

            raise ValueError(
                f"--index must be in [0, {len(dataset) - 1}]"
            )

        image, label = (
            dataset[
                test_index
            ]
        )

        image = image.numpy()

        print()
        print(
            f"[TEST] Test index: "
            f"{test_index}"
        )

        print(
            f"[TEST] Expected label: "
            f"{label}"
        )


    # ========================================================
    # RUN GOLDEN INFERENCE
    # ========================================================

    (
        prediction,
        logits,
        pooled
    ) = run_inference(
        image,
        scales,
        requant_map,
        quantized_input=quantized_input
    )


    # ========================================================
    # RESULTS
    # ========================================================

    print()
    print(
        "=" * 75
    )

    print(
        "GOLDEN RESULT"
    )

    print(
        "=" * 75
    )


    print(
        f"Expected label : "
        f"{label}"
    )

    print(
        f"Prediction     : "
        f"{prediction}"
    )


    print()
    print(
        "FC INT32 logits:"
    )


    for class_index in range(
        NUM_CLASSES
    ):

        print(
            f"  class {class_index}: "
            f"{int(logits[class_index])}"
        )


    print()
    print(
        "GAP vector:"
    )

    print(
        pooled.tolist()
    )


    # ========================================================
    # SAVE RESULT
    # ========================================================

    result = {

        "test_index":
            None if test_index is None else int(test_index),

        "expected_label":
            None if label is None else int(label),

        "prediction":
            int(prediction),

        "macs_per_cycle":
            int(MACS_PER_CYCLE),

        "fc_logits":
            [
                int(v)
                for v in logits
            ],

        "gap":
            [
                int(v)
                for v in pooled
            ],
    }


    result_path = os.path.join(
        GOLDEN_DIR,
        (
            f"golden_result_{test_index:05d}.json"
            if test_index is not None
            else "golden_result_input_mem.json"
        )
    )


    with open(
        result_path,
        "w"
    ) as f:

        json.dump(
            result,
            f,
            indent=2
        )


    print()
    print(
        f"[SUCCESS] Result saved:"
        f"\n          {result_path}"
    )


    # ========================================================
    # LAYER GOLDEN MANIFEST
    # ========================================================

    export_layer_manifest()


    # ========================================================
    # FEATURE MAP LIST
    # ========================================================

    print()
    print(
        "[INFO] Generated golden feature maps:"
    )


    for path in sorted(
        Path(GOLDEN_DIR).glob(
            "*.npy"
        )
    ):

        print(
            f"  {path.name:35s} "
            f"{path.stat().st_size:,} bytes"
        )


    print()
    print(
        "=" * 75
    )

    print(
        "[SUCCESS] Golden model completed."
    )

    print(
        "=" * 75
    )


# ============================================================
# ENTRY POINT
# ============================================================

if __name__ == "__main__":
    main()