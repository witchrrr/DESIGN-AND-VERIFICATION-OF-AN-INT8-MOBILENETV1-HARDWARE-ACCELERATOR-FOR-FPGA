"""
MobileNetV1 CIFAR-10
Post-Training INT8 Quantization Evaluation

This script:

1. Loads the newly trained best_model.pth.
2. Measures FP32 validation accuracy.
3. Fuses Conv + BatchNorm layers.
4. Quantizes Conv2d/Linear weights using symmetric INT8.
5. Calibrates activation scales using the CIFAR-10 TRAIN set.
6. Fake-quantizes activation inputs to Conv2d/Linear layers AND
   the global-average-pool input (the PW7 output), because the
   hardware saturates PW7 to INT8 *before* pooling.
7. Measures simulated INT8 accuracy on the full validation set.
8. Saves fresh quantization scales for the later hardware export flow.

Output:

D:\\mobilenetv1_fpga\\outputs\\quantization\\
    quant_scales.json
"""


import os
import json

import torch
import torch.nn as nn
import torch.ao.quantization as quantization

from model import (
    MobileNetV1CIFAR10,
    ConvBNReLU,
    DepthwiseSeparableConv,
)


# ============================================================
# PROJECT CONFIGURATION
# ============================================================

SCRIPT_DIR = os.path.dirname(
    os.path.abspath(__file__)
)

PROJECT_ROOT = os.path.dirname(
    SCRIPT_DIR
)


# ============================================================
# DEVICE
# ============================================================

DEVICE = torch.device("cpu")


# ============================================================
# MODEL CONFIGURATION
# ============================================================

WIDTH_MULT = 2.0

NUM_CLASSES = 10


# ============================================================
# CALIBRATION CONFIGURATION
# ============================================================

CALIBRATION_SAMPLES = 512

# Fixed seed for the calibration shuffle. Without it every run of this
# script picks different calibration images, the activation scales (and
# therefore M_FIXED / SHIFT in requant_map.vh) change slightly on every
# run, and constants copied into the RTL/testbench silently go stale.
CALIBRATION_SEED = 0


# ============================================================
# PATHS
# ============================================================

CHECKPOINT_PATH = os.path.join(
    PROJECT_ROOT,
    "outputs",
    "training",
    "best_model.pth"
)


QUANT_OUTPUT_DIR = os.path.join(
    PROJECT_ROOT,
    "outputs",
    "quantization"
)


os.makedirs(
    QUANT_OUTPUT_DIR,
    exist_ok=True
)


QUANT_SCALES_PATH = os.path.join(
    QUANT_OUTPUT_DIR,
    "quant_scales.json"
)


# ============================================================
# LAYER NAMES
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
# FAKE QUANTIZATION
# ============================================================

def fake_quantize(
    x: torch.Tensor,
    scale: float
) -> torch.Tensor:
    """
    Simulate signed INT8 quantization:

        q = round(x / scale)
        q = clamp(q, -128, 127)
        x_dequant = q * scale

    The calculation remains in FP32 but reproduces the
    quantization rounding and clipping behavior.
    """

    if scale <= 0:
        raise ValueError(
            f"Invalid quantization scale: {scale}"
        )

    q = torch.clamp(
        torch.round(x / scale),
        -128,
        127
    )

    return q * scale


# ============================================================
# WEIGHT QUANTIZATION
# ============================================================

def quantize_weights_inplace(
    model: nn.Module
) -> dict:
    """
    Quantize every Conv2d and Linear weight tensor.

    Per-tensor symmetric INT8:

        scale = max(abs(weight)) / 127

    Returns:

        {
            module_name: scale
        }
    """

    weight_scales = {}


    for name, module in model.named_modules():

        if isinstance(
            module,
            (nn.Conv2d, nn.Linear)
        ):

            weight = module.weight.data


            max_value = (
                weight.abs().max().item()
            )


            if max_value == 0:

                scale = 1.0

            else:

                scale = (
                    max_value / 127.0
                )


            module.weight.data = (
                fake_quantize(
                    weight,
                    scale
                )
            )


            weight_scales[name] = scale


    return weight_scales


# ============================================================
# ACTIVATION CALIBRATION
# ============================================================

def calibrate_activation_scales(
    model: nn.Module,
    calib_loader
) -> dict:
    """
    Calibrate activation scales at the INPUT of every
    Conv2d and Linear layer.

    Scale:

        max(abs(x)) / 127
    """

    running_max = {}


    # --------------------------------------------------------
    # Hook creator
    # --------------------------------------------------------

    def make_hook(name):

        def hook(
            module,
            inputs
        ):

            x = inputs[0]


            current_max = (
                x.detach()
                .abs()
                .max()
                .item()
            )


            previous_max = (
                running_max.get(
                    name,
                    0.0
                )
            )


            running_max[name] = max(
                previous_max,
                current_max
            )


        return hook


    # --------------------------------------------------------
    # Register hooks
    # --------------------------------------------------------

    handles = []


    for name, module in model.named_modules():

        if isinstance(
            module,
            (nn.Conv2d, nn.Linear)
        ):

            handle = (
                module.register_forward_pre_hook(
                    make_hook(name)
                )
            )

            handles.append(handle)


    # --------------------------------------------------------
    # Global-average-pool input (= PW7 output after ReLU)
    #
    # In hardware, PW7 requantizes to INT8 BEFORE the pooling
    # stage. Its output scale therefore has to be calibrated on
    # the PW7 feature map itself, not on the (much smaller)
    # pooled vector.
    # --------------------------------------------------------

    handles.append(
        model.avgpool.register_forward_pre_hook(
            make_hook("avgpool")
        )
    )


    # --------------------------------------------------------
    # Calibration
    # --------------------------------------------------------

    model.eval()

    samples_seen = 0


    with torch.no_grad():

        for x, _ in calib_loader:

            x = x.to(DEVICE)

            model(x)

            samples_seen += x.size(0)


            if (
                samples_seen
                >= CALIBRATION_SAMPLES
            ):

                break


    # --------------------------------------------------------
    # Remove hooks
    # --------------------------------------------------------

    for handle in handles:

        handle.remove()


    # --------------------------------------------------------
    # Convert maximum values to scales
    # --------------------------------------------------------

    activation_scales = {}


    for name, max_value in running_max.items():

        if max_value == 0:

            scale = 1.0

        else:

            scale = (
                max_value / 127.0
            )


        activation_scales[name] = scale


    # --------------------------------------------------------
    # GAP averages INT8 values that share one scale, so the pooled
    # vector (= FC input) uses the SAME scale as the GAP input.
    # requant_param.py takes PW7's output scale from "fc", so this
    # keeps PW7 requant, GAP and FC consistent.
    # --------------------------------------------------------

    activation_scales["fc"] = activation_scales["avgpool"]


    return activation_scales


# ============================================================
# INSTALL ACTIVATION FAKE QUANTIZATION
# ============================================================

def install_activation_fake_quant(
    model: nn.Module,
    activation_scales: dict
):
    """
    Install forward-pre-hooks that quantize the input
    activation of every Conv2d/Linear layer.
    """

    def make_hook(scale):

        def hook(
            module,
            inputs
        ):

            x = inputs[0]

            x_quantized = fake_quantize(
                x,
                scale
            )

            return (
                x_quantized,
            )


        return hook


    for name, module in model.named_modules():

        if isinstance(
            module,
            (nn.Conv2d, nn.Linear)
        ):

            if name in activation_scales:

                module.register_forward_pre_hook(
                    make_hook(
                        activation_scales[name]
                    )
                )


    # --------------------------------------------------------
    # PW7 output (GAP input) is saturated to INT8 in hardware
    # --------------------------------------------------------

    if "avgpool" in activation_scales:

        model.avgpool.register_forward_pre_hook(
            make_hook(
                activation_scales["avgpool"]
            )
        )


# ============================================================
# EVALUATION
# ============================================================

@torch.no_grad()
def evaluate(
    model,
    loader
):

    model.eval()

    correct = 0
    total = 0


    for x, y in loader:

        x = x.to(DEVICE)
        y = y.to(DEVICE)


        output = model(x)


        predicted = (
            output.argmax(1)
        )


        correct += (
            predicted == y
        ).sum().item()


        total += x.size(0)


    return (
        correct / total
    )


# ============================================================
# FUSE STEM
# ============================================================

def fuse_stem(
    model
):
    """
    Fuse:

        Conv2d + BatchNorm2d + ReLU

    in the STEM.

    ReLU is kept as a separate operation because the hardware
    pipeline will model activation separately.
    """

    stem = model.stem


    if not isinstance(
        stem,
        ConvBNReLU
    ):

        raise TypeError(
            "model.stem is not ConvBNReLU"
        )


    quantization.fuse_modules(
        stem,
        [["conv", "bn"]],
        inplace=True
    )


# ============================================================
# FUSE DEPTHWISE-SEPARABLE BLOCK
# ============================================================

def fuse_depthwise_separable(
    block
):
    """
    Fuse:

        depthwise + dw_bn

    and:

        pointwise + pw_bn

    ReLU operations remain separate.
    """

    if not isinstance(
        block,
        DepthwiseSeparableConv
    ):

        raise TypeError(
            "Expected DepthwiseSeparableConv"
        )


    quantization.fuse_modules(
        block,
        [["depthwise", "dw_bn"]],
        inplace=True
    )


    quantization.fuse_modules(
        block,
        [["pointwise", "pw_bn"]],
        inplace=True
    )


# ============================================================
# FUSE COMPLETE MODEL
# ============================================================

def fuse_model(
    model
):

    # --------------------------------------------------------
    # STEM
    # --------------------------------------------------------

    fuse_stem(model)


    # --------------------------------------------------------
    # DW/PW blocks
    # --------------------------------------------------------

    for layer_name in [
        "dw_sep_1",
        "dw_sep_2",
        "dw_sep_3",
        "dw_sep_4",
        "dw_sep_5",
        "dw_sep_6",
        "dw_sep_7",
    ]:

        block = getattr(
            model,
            layer_name
        )


        fuse_depthwise_separable(
            block
        )


# ============================================================
# LOAD MODEL
# ============================================================

def load_model():

    if not os.path.exists(
        CHECKPOINT_PATH
    ):

        raise FileNotFoundError(
            "Checkpoint not found:\n"
            f"{CHECKPOINT_PATH}"
        )


    model = MobileNetV1CIFAR10(
        num_classes=NUM_CLASSES,
        width_mult=WIDTH_MULT
    ).to(DEVICE)


    checkpoint = torch.load(
        CHECKPOINT_PATH,
        map_location=DEVICE
    )


    model.load_state_dict(
        checkpoint
    )


    model.eval()


    return model


# ============================================================
# DATA LOADERS
# ============================================================

def get_data_loaders():

    import torchvision
    import torchvision.transforms as T

    from torch.utils.data import DataLoader


    # --------------------------------------------------------
    # IMPORTANT:
    # Calibration uses TRAINING images.
    # Validation uses TEST images.
    # --------------------------------------------------------

    transform = T.Compose(
        [
            T.ToTensor(),

            T.Normalize(
                (
                    0.4914,
                    0.4822,
                    0.4465
                ),
                (
                    0.2470,
                    0.2435,
                    0.2616
                )
            )
        ]
    )


    # --------------------------------------------------------
    # Dataset
    # --------------------------------------------------------

    data_dir = os.path.join(
        PROJECT_ROOT,
        "data"
    )


    train_set = (
        torchvision.datasets.CIFAR10(
            root=data_dir,
            train=True,
            download=True,
            transform=transform
        )
    )


    val_set = (
        torchvision.datasets.CIFAR10(
            root=data_dir,
            train=False,
            download=True,
            transform=transform
        )
    )


    # --------------------------------------------------------
    # Data loaders
    # --------------------------------------------------------

    calib_generator = torch.Generator()

    calib_generator.manual_seed(
        CALIBRATION_SEED
    )


    calib_loader = DataLoader(
        train_set,
        batch_size=64,
        shuffle=True,
        num_workers=0,
        generator=calib_generator
    )


    val_loader = DataLoader(
        val_set,
        batch_size=256,
        shuffle=False,
        num_workers=0
    )


    return (
        calib_loader,
        val_loader
    )


# ============================================================
# MAIN
# ============================================================

def main():

    print("=" * 70)

    print(
        "MobileNetV1 CIFAR-10 "
        "INT8 Quantization Evaluation"
    )

    print("=" * 70)


    # --------------------------------------------------------
    # Check checkpoint
    # --------------------------------------------------------

    print(
        f"[INFO] Checkpoint:"
        f"\n       {CHECKPOINT_PATH}"
    )


    if not os.path.exists(
        CHECKPOINT_PATH
    ):

        raise FileNotFoundError(
            CHECKPOINT_PATH
        )


    # --------------------------------------------------------
    # Load data
    # --------------------------------------------------------

    print(
        "\n[INFO] Loading CIFAR-10..."
    )


    calib_loader, val_loader = (
        get_data_loaders()
    )


    # ========================================================
    # FP32 BASELINE
    # ========================================================

    print(
        "\n[STEP 1] Evaluating FP32 model..."
    )


    model_fp32 = load_model()


    fp32_accuracy = evaluate(
        model_fp32,
        val_loader
    )


    print(
        f"[RESULT] FP32 accuracy: "
        f"{fp32_accuracy * 100:.2f}%"
    )


    # ========================================================
    # QUANTIZATION MODEL
    # ========================================================

    print(
        "\n[STEP 2] Loading model for "
        "quantization..."
    )


    model_q = load_model()


    # ========================================================
    # FUSE CONV + BN
    # ========================================================

    print(
        "\n[STEP 3] Fusing Conv + BatchNorm..."
    )


    fuse_model(
        model_q
    )


    print(
        "[INFO] Conv/BatchNorm fusion complete."
    )


    # ========================================================
    # WEIGHT QUANTIZATION
    # ========================================================

    print(
        "\n[STEP 4] Quantizing weights..."
    )


    weight_scales = (
        quantize_weights_inplace(
            model_q
        )
    )


    print(
        f"[INFO] Quantized "
        f"{len(weight_scales)} "
        f"Conv2d/Linear tensors."
    )


    # ========================================================
    # ACTIVATION CALIBRATION
    # ========================================================

    print(
        "\n[STEP 5] Calibrating activations..."
    )


    activation_scales = (
        calibrate_activation_scales(
            model_q,
            calib_loader
        )
    )


    print(
        f"[INFO] Calibrated "
        f"{len(activation_scales)} "
        f"activation tensors."
    )


    print(
        f"[INFO] Calibration samples: "
        f"{CALIBRATION_SAMPLES}"
    )


    # ========================================================
    # INSTALL ACTIVATION QUANTIZATION
    # ========================================================

    print(
        "\n[STEP 6] Installing activation "
        "fake quantization..."
    )


    install_activation_fake_quant(
        model_q,
        activation_scales
    )


    # ========================================================
    # QUANTIZED ACCURACY
    # ========================================================

    print(
        "\n[STEP 7] Evaluating simulated "
        "INT8 model..."
    )


    quantized_accuracy = evaluate(
        model_q,
        val_loader
    )


    accuracy_drop = (
        fp32_accuracy -
        quantized_accuracy
    )


    print(
        f"\n[RESULT] FP32 accuracy: "
        f"{fp32_accuracy * 100:.2f}%"
    )


    print(
        f"[RESULT] INT8 simulated accuracy: "
        f"{quantized_accuracy * 100:.2f}%"
    )


    print(
        f"[RESULT] Accuracy change: "
        f"{accuracy_drop * 100:+.2f} percentage points"
    )


    # ========================================================
    # SAVE QUANTIZATION PARAMETERS
    # ========================================================

    print(
        "\n[STEP 8] Saving quantization parameters..."
    )


    scales_out = {

        "model": {
            "architecture":
                "MobileNetV1CIFAR10",

            "width_mult":
                WIDTH_MULT,

            "num_classes":
                NUM_CLASSES
        },

        "calibration": {
            "samples":
                CALIBRATION_SAMPLES
        },

        "accuracy": {
            "fp32":
                fp32_accuracy,

            "int8_simulated":
                quantized_accuracy,

            "accuracy_change":
                accuracy_drop
        },

        "weight_scales":
            weight_scales,

        "activation_scales":
            activation_scales
    }


    with open(
        QUANT_SCALES_PATH,
        "w"
    ) as f:

        json.dump(
            scales_out,
            f,
            indent=2
        )


    print(
        f"[SUCCESS] Quantization scales saved:"
    )

    print(
        f"          {QUANT_SCALES_PATH}"
    )


    # ========================================================
    # INPUT SCALE
    # ========================================================

    input_layer_name = "stem.conv"


    if (
        input_layer_name
        in activation_scales
    ):

        input_scale = (
            activation_scales[
                input_layer_name
            ]
        )


        print(
            "\n[IMPORTANT] Input activation scale:"
        )

        print(
            f"            {input_scale:.10f}"
        )


    # ========================================================
    # COMPLETE
    # ========================================================

    print("\n" + "=" * 70)

    print(
        "[SUCCESS] INT8 quantization evaluation complete."
    )

    print("=" * 70)


# ============================================================
# ENTRY POINT
# ============================================================

if __name__ == "__main__":
    main()