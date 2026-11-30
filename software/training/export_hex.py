import os
import json
from pathlib import Path

import numpy as np
import torch
import torch.ao.quantization as quantization

from model import MobileNetV1CIFAR10, ConvBNReLU, DepthwiseSeparableConv


# ============================================================
# PROJECT CONFIGURATION
# ============================================================

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.dirname(SCRIPT_DIR)

DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")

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

WIDTH_MULT = 2.0


# ============================================================
# EXPORT FUNCTION
# ============================================================

def prepare_and_export_hex(
    ckpt_path=os.path.join(
        PROJECT_ROOT, "outputs", "training", "best_model.pth"
    ),
    scales_path=os.path.join(
        PROJECT_ROOT, "outputs", "quantization", "quant_scales.json"
    ),
    mem_dir=os.path.join(
        PROJECT_ROOT, "fpga_mem", "weights_bias"
    ),
):
    print(f"[INFO] Using Device: {DEVICE}")
    print(f"[INFO] Checkpoint: {ckpt_path}")
    print(f"[INFO] Quantization scales: {scales_path}")

    # --------------------------------------------------------
    # Check files
    # --------------------------------------------------------

    if not os.path.exists(ckpt_path):
        raise FileNotFoundError(
            f"Checkpoint not found at '{ckpt_path}'.\n"
            "Please make sure best_model.pth exists."
        )

    if not os.path.exists(scales_path):
        raise FileNotFoundError(
            f"Quantization scales not found at '{scales_path}'.\n"
            "Please run the quantization/calibration step first."
        )

    os.makedirs(mem_dir, exist_ok=True)

    # --------------------------------------------------------
    # Load activation scales
    # --------------------------------------------------------

    with open(scales_path, "r") as f:
        scale_data = json.load(f)

    if "activation_scales" not in scale_data:
        raise KeyError(
            f"'activation_scales' was not found in {scales_path}"
        )

    act_scales = scale_data["activation_scales"]

    json_weight_scales = scale_data.get("weight_scales", {})

    # --------------------------------------------------------
    # Create EXACT model used by checkpoint
    #
    # The supplied model.py defines:
    # MobileNetV1CIFAR10
    #
    # DepthwiseSeparableConv contains:
    # depthwise -> dw_bn -> dw_relu
    # pointwise -> pw_bn -> pw_relu
    # --------------------------------------------------------

    model = MobileNetV1CIFAR10(
        num_classes=10,
        width_mult=WIDTH_MULT
    ).to(DEVICE)

    checkpoint = torch.load(
        ckpt_path,
        map_location=DEVICE
    )

    # Support either a raw state_dict or a common checkpoint wrapper.
    if isinstance(checkpoint, dict) and "state_dict" in checkpoint:
        state_dict = checkpoint["state_dict"]
    else:
        state_dict = checkpoint

    model.load_state_dict(state_dict)

    model.eval()
    model_cpu = model.to("cpu")

    print("[INFO] Checkpoint loaded successfully.")

    # --------------------------------------------------------
    # Fuse Conv + BatchNorm
    #
    # Actual model.py names:
    # STEM:
    #   conv + bn
    #
    # DW/PW:
    #   depthwise + dw_bn
    #   pointwise + pw_bn
    # --------------------------------------------------------

    for name in LAYER_NAMES:
        module = getattr(model_cpu, name)

        if isinstance(module, DepthwiseSeparableConv):
            quantization.fuse_modules(
                module,
                [
                    ["depthwise", "dw_bn"],
                    ["pointwise", "pw_bn"],
                ],
                inplace=True
            )

        elif isinstance(module, ConvBNReLU):
            quantization.fuse_modules(
                module,
                [["conv", "bn"]],
                inplace=True
            )

    print(
        f"[INFO] Successfully fused Conv + BatchNorm "
        f"for {len(LAYER_NAMES)} blocks."
    )

    # ========================================================
    # STORAGE
    # ========================================================

    hex_lines = []
    bias_hex_lines = []

    total_weights_count = 0
    total_bias_count = 0

    # ========================================================
    # QUANTIZE WEIGHTS
    # ========================================================

    def quantize_weights(name, w_arr):
        nonlocal total_weights_count

        max_val = np.abs(w_arr).max()

        scale = (
            max_val / 127.0
            if max_val != 0
            else 1.0
        )

        quantized_w = np.clip(
            np.round(w_arr / scale),
            -128,
            127
        ).astype(np.int8)

        lines = [
            f"{(int(v) & 0xFF):02X}"
            for v in quantized_w.flatten()
        ]

        hex_lines.extend(lines)
        total_weights_count += len(lines)

        print(
            f"[INFO] {name}: "
            f"{quantized_w.size:,} weights, "
            f"scale={scale:.6f}"
        )

        return scale, lines

    # ========================================================
    # QUANTIZE BIAS
    # ========================================================

    def quantize_bias(
        name,
        bias_arr,
        weight_scale,
        input_scale
    ):
        nonlocal total_bias_count

        bias_scale = weight_scale * input_scale

        quantized_b = np.round(
            bias_arr / bias_scale
        ).astype(np.int32)

        lines = [
            f"{(int(v) & 0xFFFFFFFF):08X}"
            for v in quantized_b.flatten()
        ]

        bias_hex_lines.extend(lines)
        total_bias_count += len(lines)

        print(
            f"[INFO] {name}_bias: "
            f"{quantized_b.size:,} biases, "
            f"bias_scale={bias_scale:.8f} "
            f"(weight_scale={weight_scale:.6f} x "
            f"input_scale={input_scale:.6f})"
        )

        return lines

    # ========================================================
    # PROCESS BIAS FOR ONE LAYER
    # ========================================================

    def process_layer(
        module_attr_name,
        layer_module,
        weight_scale,
        bias_filename
    ):
        if module_attr_name not in act_scales:
            raise KeyError(
                f"No calibrated activation scale found for "
                f"'{module_attr_name}' in {scales_path}.\n"
                "Make sure calibration was performed using "
                "the same architecture/checkpoint."
            )

        input_scale = act_scales[module_attr_name]

        # Guard against a stale quant_scales.json: the weight scale
        # used here must equal the one requant_param.py will read.
        if module_attr_name in json_weight_scales:

            json_ws = float(json_weight_scales[module_attr_name])

            if abs(float(weight_scale) - json_ws) > 1e-5 * json_ws:

                raise RuntimeError(
                    f"Weight scale mismatch for '{module_attr_name}': "
                    f"exported={float(weight_scale):.9g}, "
                    f"quant_scales.json={json_ws:.9g}.\n"
                    "Re-run eval_quantized.py on the same checkpoint."
                )

        bias_arr = (
            layer_module.bias.data
            .cpu()
            .numpy()
        )

        bias_lines = quantize_bias(
            module_attr_name,
            bias_arr,
            weight_scale,
            input_scale
        )

        bias_path = os.path.join(
            mem_dir,
            bias_filename
        )

        with open(bias_path, "w") as f:
            f.write(
                "\n".join(bias_lines) + "\n"
            )

        return bias_lines

    # ========================================================
    # EXPORT STEM + DW/PW LAYERS
    # ========================================================

    for name in LAYER_NAMES:

        layer = getattr(
            model_cpu,
            name
        )

        # ----------------------------------------------------
        # Depthwise + Pointwise
        # ----------------------------------------------------

        if isinstance(
            layer,
            DepthwiseSeparableConv
        ):

            # -------------------------------
            # Depthwise
            #
            # RTL addressing (dw*_address_gen.v) uses a 12-byte
            # stride per channel: 9 real 3x3 taps + 3 padding
            # bytes, so every channel starts on a 4-byte-aligned
            # word boundary (required for the 4-lane shared-word
            # banked weight ROM addressing). Pad here to match --
            # without this, channels beyond the first read
            # misaligned/wrong weight bytes, and for later
            # channels can spill into the next layer's region.
            # -------------------------------

            dw_weight_raw = layer.depthwise.weight.data.numpy()
            dw_channels = dw_weight_raw.shape[0]
            dw_weight_flat = dw_weight_raw.reshape(dw_channels, 9)
            dw_weight_padded = np.zeros(
                (dw_channels, 12),
                dtype=dw_weight_raw.dtype
            )
            dw_weight_padded[:, :9] = dw_weight_flat

            dw_scale, dw_lines = quantize_weights(
                f"{name}_dw",
                dw_weight_padded
            )

            dw_mem_name = (
                f"{name.replace('dw_sep_', 'dw')}_weights.mem"
            )

            with open(
                os.path.join(mem_dir, dw_mem_name),
                "w"
            ) as f:
                f.write(
                    "\n".join(dw_lines) + "\n"
                )

            process_layer(
                f"{name}.depthwise",
                layer.depthwise,
                dw_scale,
                f"{name.replace('dw_sep_', 'dw')}_bias.mem"
            )

            # -------------------------------
            # Pointwise
            # -------------------------------

            pw_scale, pw_lines = quantize_weights(
                f"{name}_pw",
                layer.pointwise.weight.data.numpy()
            )

            pw_mem_name = (
                f"{name.replace('dw_sep_', 'pw')}_weights.mem"
            )

            with open(
                os.path.join(mem_dir, pw_mem_name),
                "w"
            ) as f:
                f.write(
                    "\n".join(pw_lines) + "\n"
                )

            process_layer(
                f"{name}.pointwise",
                layer.pointwise,
                pw_scale,
                f"{name.replace('dw_sep_', 'pw')}_bias.mem"
            )

        # ----------------------------------------------------
        # STEM
        # ----------------------------------------------------

        else:

            conv_scale, conv_lines = quantize_weights(
                f"{name}_conv",
                layer.conv.weight.data.numpy()
            )

            with open(
                os.path.join(
                    mem_dir,
                    "stem_weights.mem"
                ),
                "w"
            ) as f:
                f.write(
                    "\n".join(conv_lines) + "\n"
                )

            process_layer(
                f"{name}.conv",
                layer.conv,
                conv_scale,
                "stem_bias.mem"
            )

    # ========================================================
    # FC
    # ========================================================

    fc_w = (
        model_cpu.fc.weight.data
        .numpy()
    )

    fc_scale, fc_lines = quantize_weights(
        "fc",
        fc_w
    )

    with open(
        os.path.join(
            mem_dir,
            "fc_weights.mem"
        ),
        "w"
    ) as f:
        f.write(
            "\n".join(fc_lines) + "\n"
        )

    process_layer(
        "fc",
        model_cpu.fc,
        fc_scale,
        "fc_bias.mem"
    )

    # ========================================================
    # NOTE
    #
    # hex_lines / bias_hex_lines are the flat, all-layers
    # concatenation used below ONLY to build the packed 4-bank
    # weight ROM (weights_packed*.mem). Earlier versions of this
    # script also dumped that same data a second and third time as
    # weights.hex / bias.hex (project root) and global_weights.mem /
    # global_bias.mem (mem_dir) - unused duplicates that only
    # invited stale-file confusion. Removed; the per-layer .mem
    # files above and the packed ROM below are the only weight/bias
    # outputs now.
    # ========================================================

    # ========================================================
    # PACKED 32-BIT WEIGHT ROM
    #
    # Weight 0 -> bits [7:0]
    # Weight 1 -> bits [15:8]
    # Weight 2 -> bits [23:16]
    # Weight 3 -> bits [31:24]
    #
    # Also generate four independent byte-bank files.
    # ========================================================

    if total_weights_count % 4 != 0:
        raise RuntimeError(
            f"Total weight count "
            f"{total_weights_count:,} is not divisible by 4."
        )

    packed_weights_path = os.path.join(
        mem_dir,
        "weights_packed.mem"
    )

    bank_paths = [
        os.path.join(
            mem_dir,
            "weights_packed_b0.mem"
        ),
        os.path.join(
            mem_dir,
            "weights_packed_b1.mem"
        ),
        os.path.join(
            mem_dir,
            "weights_packed_b2.mem"
        ),
        os.path.join(
            mem_dir,
            "weights_packed_b3.mem"
        ),
    ]

    with open(
        packed_weights_path,
        "w"
    ) as packed_f, \
    open(bank_paths[0], "w") as b0_f, \
    open(bank_paths[1], "w") as b1_f, \
    open(bank_paths[2], "w") as b2_f, \
    open(bank_paths[3], "w") as b3_f:

        bank_files = [
            b0_f,
            b1_f,
            b2_f,
            b3_f
        ]

        for i in range(
            0,
            total_weights_count,
            4
        ):

            w0 = int(
                hex_lines[i + 0],
                16
            )

            w1 = int(
                hex_lines[i + 1],
                16
            )

            w2 = int(
                hex_lines[i + 2],
                16
            )

            w3 = int(
                hex_lines[i + 3],
                16
            )

            packed = (
                (w3 << 24)
                | (w2 << 16)
                | (w1 << 8)
                | w0
            )

            packed_f.write(
                f"{packed:08X}\n"
            )

            bank_files[0].write(
                f"{w0:02X}\n"
            )

            bank_files[1].write(
                f"{w1:02X}\n"
            )

            bank_files[2].write(
                f"{w2:02X}\n"
            )

            bank_files[3].write(
                f"{w3:02X}\n"
            )

    packed_words = (
        total_weights_count // 4
    )

    print(
        f"[SUCCESS] Packed weight ROM written to "
        f"'{packed_weights_path}' "
        f"({packed_words:,} x 32-bit words)"
    )

    for bank_path in bank_paths:
        print(
            f"[SUCCESS] Weight ROM byte bank written to "
            f"'{bank_path}' "
            f"({packed_words:,} bytes)"
        )

    # ========================================================
    # FINAL FILE LIST
    # ========================================================

    print(
        f"[SUCCESS] Per-layer FPGA .mem files written "
        f"to '{mem_dir}'"
    )

    print("[INFO] Files created:")

    for p in sorted(
        Path(mem_dir).glob("*.mem")
    ):
        print(
            f"       {p.name}"
        )


# ============================================================
# MAIN
# ============================================================

if __name__ == "__main__":
    prepare_and_export_hex()