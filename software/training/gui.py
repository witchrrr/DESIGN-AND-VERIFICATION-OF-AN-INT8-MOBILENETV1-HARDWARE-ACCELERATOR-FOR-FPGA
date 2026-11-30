import os
import random
import threading
import tkinter as tk
from tkinter import ttk, messagebox
import numpy as np
from PIL import Image, ImageTk
import torch
try:
    import serial
    import serial.tools.list_ports
except ImportError:
    serial = None
from model import MobileNetV1CIFAR10
# try:
#     import serial
#     HAVE_SERIAL = True
# except ImportError:
#     serial = None
#     HAVE_SERIAL = False
# ============================================================
# CIFAR-10 CONFIGURATION
# ============================================================
CIFAR10_CLASSES = [
    "airplane",
    "automobile",
    "bird",
    "cat",
    "deer",
    "dog",
    "frog",
    "horse",
    "ship",
    "truck",
]
# Same normalization used during training
CIFAR_MEAN = np.array(
    [0.4914, 0.4822, 0.4465],
    dtype=np.float32
)
CIFAR_STD = np.array(
    [0.2470, 0.2435, 0.2616],
    dtype=np.float32
)
# ============================================================
# INT8 QUANTIZATION
# ============================================================
# Fallback only. The real value is read from quant_scales.json
# (activation_scales["stem.conv"]) so it can never go stale.
INPUT_SCALE_FALLBACK = 0.0167440054
# ============================================================
# MODEL CONFIGURATION
# ============================================================
WIDTH_MULT = 2.0
NUM_CLASSES = 10
# ============================================================
# PROJECT PATHS
# ============================================================
SCRIPT_DIR = os.path.dirname(
    os.path.abspath(__file__)
)
PROJECT_ROOT = os.path.dirname(
    SCRIPT_DIR
)
# Current trained model
CHECKPOINT_PATH = os.path.join(
    PROJECT_ROOT,
    "outputs",
    "training",
    "best_model.pth"
)
# CIFAR-10 dataset
DATA_DIR = os.path.join(
    PROJECT_ROOT,
    "data"
)
# Quantization scales written by eval_quantized.py
QUANT_SCALES_PATH = os.path.join(
    PROJECT_ROOT,
    "outputs",
    "quantization",
    "quant_scales.json"
)
def load_input_scale() -> float:
    import json
    try:
        with open(
            QUANT_SCALES_PATH,
            "r"
        ) as f:
            scale = float(
                json.load(f)["activation_scales"]["stem.conv"]
            )
        if scale <= 0:
            raise ValueError("non-positive scale")
        return scale
    except Exception as e:
        print(
            f"[WARN] Could not read input scale from "
            f"{QUANT_SCALES_PATH} ({e}); "
            f"using fallback {INPUT_SCALE_FALLBACK}"
        )
        return INPUT_SCALE_FALLBACK
INPUT_SCALE = load_input_scale()
# Byte order of input_image.mem / UART payload:
#   "HWC" : R0 G0 B0 R1 G1 B1 ...   (pixel-interleaved)
#   "CHW" : all R, then all G, then all B  (channel-major, same
#           as the activation memories: addr = c*1024 + y*32 + x)
# Must match the address generator of the RTL stem, and
# GUI_INPUT_LAYOUT in generate_golden.py.
INPUT_LAYOUT = "HWC"
def to_memory_order(
    quantized: np.ndarray
) -> np.ndarray:
    if INPUT_LAYOUT == "HWC":
        return quantized.astype(np.int8).reshape(-1)
    if INPUT_LAYOUT == "CHW":
        return (
            quantized
            .astype(np.int8)
            .transpose(2, 0, 1)
            .reshape(-1)
        )
    raise ValueError(
        f"Unknown INPUT_LAYOUT: {INPUT_LAYOUT}"
    )
# ============================================================
# FPGA MEMORY PATH
# ============================================================
# Dynamic input memory
INPUT_MEM_DIR = os.path.join(
    PROJECT_ROOT,
    "fpga_mem",
    "input"
)
INPUT_MEM_FILE = os.path.join(
    INPUT_MEM_DIR,
    "input_image.mem"
)
# Fixed model memories are NOT touched by this GUI.
#
# They are located at:
#
# fpga_mem/
# └── weights_bias/
#
# ============================================================
# ============================================================
# GUI CONFIGURATION
# ============================================================
GRID_SIZE = 9
THUMB_DISPLAY_PX = 128
UART_BAUD = 115200
UART_TIMEOUT_S = 60.0   # max wait for the FPGA class byte
# ============================================================
# PREPROCESSING
# ============================================================
def preprocess_and_quantize(
    pil_img: Image.Image
) -> np.ndarray:
    """
    Convert a CIFAR-10 RGB image into the INT8 format
    expected by the FPGA input memory.
    Input:
        PIL RGB image
    Output:
        numpy array
        shape = (32, 32, 3)
        dtype = int8
    """
    # --------------------------------------------------------
    # Ensure RGB
    # --------------------------------------------------------
    pil_img = pil_img.convert("RGB")
    # CIFAR-10 images are already 32x32.
    # Resize anyway so the function is safe for other images.
    if pil_img.size != (32, 32):
        pil_img = pil_img.resize(
            (32, 32),
            Image.Resampling.BILINEAR
        )
    # --------------------------------------------------------
    # Convert to [0,1]
    # --------------------------------------------------------
    arr = np.asarray(
        pil_img,
        dtype=np.float32
    ) / 255.0
    # --------------------------------------------------------
    # CIFAR-10 normalization
    # --------------------------------------------------------
    arr = (
        arr - CIFAR_MEAN
    ) / CIFAR_STD
    # --------------------------------------------------------
    # INT8 quantization
    # --------------------------------------------------------
    quantized = np.clip(
        np.round(
            arr / INPUT_SCALE
        ),
        -128,
        127
    ).astype(
        np.int8
    )
    return quantized
# ============================================================
# DEQUANTIZATION
# ============================================================
def dequantize(
    int8_arr: np.ndarray
) -> np.ndarray:
    """
    Convert INT8 input back into the normalized floating-point
    representation used by the PyTorch model.
    """
    return (
        int8_arr.astype(
            np.float32
        )
        * INPUT_SCALE
    )
# ============================================================
# WRITE INPUT .MEM
# ============================================================
def write_input_mem(
    quantized: np.ndarray
) -> int:
    """
    Write the quantized image to:
        fpga_mem/input/input_image.mem
    Memory order:
        R0
        G0
        B0
        R1
        G1
        B1
        ...
    Total:
        32 * 32 * 3 = 3072 values
    """
    # --------------------------------------------------------
    # Verify shape
    # --------------------------------------------------------
    if quantized.shape != (
        32,
        32,
        3
    ):
        raise ValueError(
            "Invalid quantized image shape: "
            f"{quantized.shape}. "
            "Expected (32, 32, 3)."
        )
    # --------------------------------------------------------
    # Create directory
    # --------------------------------------------------------
    os.makedirs(
        INPUT_MEM_DIR,
        exist_ok=True
    )
    # --------------------------------------------------------
    # Flatten
    # --------------------------------------------------------
    flat = to_memory_order(
        quantized
    )
    # --------------------------------------------------------
    # Verify number of values
    # --------------------------------------------------------
    if len(flat) != 3072:
        raise ValueError(
            f"Expected 3072 values, "
            f"got {len(flat)}"
        )
    # --------------------------------------------------------
    # Write HEX
    # --------------------------------------------------------
    with open(
        INPUT_MEM_FILE,
        "w"
    ) as f:
        for value in flat:
            # Convert signed INT8 to 8-bit
            # two's-complement representation.
            #
            # -128 -> 80
            # -1   -> FF
            # 0    -> 00
            # 127  -> 7F
            f.write(
                f"{int(value) & 0xFF:02X}\n"
            )
    return len(flat)
# ============================================================
# MAIN GUI
# ============================================================
class CifarSelectorGUI:
    def __init__(
        self,
        root
    ):
        self.root = root
        self.root.title(
            "MobileNetV1 FPGA Accelerator"
        )
        self.root.geometry(
            "700x820"
        )
        # ----------------------------------------------------
        # Dataset state
        # ----------------------------------------------------
        self.dataset = None
        self.current_indices = []
        self.thumb_refs = []
        self.selected_index = None
        self.selected_frame = None
        # ----------------------------------------------------
        # Model
        # ----------------------------------------------------
        self.model = None
        # ----------------------------------------------------
        # Build interface
        # ----------------------------------------------------
        self._build_ui()
        # ----------------------------------------------------
        # Load CIFAR-10
        # ----------------------------------------------------
        self._load_dataset_async()
    # ========================================================
    # BUILD GUI
    # ========================================================
    def _build_ui(self):
        # ----------------------------------------------------
        # Header
        # ----------------------------------------------------
        top = ttk.Frame(
            self.root,
            padding=10
        )
        top.pack(
            fill=tk.X
        )
        ttk.Label(
            top,
            text="MobileNetV1 FPGA Accelerator",
            font=("Segoe UI", 16, "bold")
        ).pack(
            side=tk.LEFT
        )
        ttk.Button(
            top,
            text="New Set",
            command=self.reshuffle
        ).pack(
            side=tk.RIGHT
        )
        # ----------------------------------------------------
        # Instructions
        # ----------------------------------------------------
        ttk.Label(
            self.root,
            text="Select a CIFAR-10 image",
            font=("Segoe UI", 11)
        ).pack(
            pady=(5, 0)
        )
        # ----------------------------------------------------
        # Image grid
        # ----------------------------------------------------
        self.grid_frame = ttk.Frame(
            self.root,
            padding=10
        )
        self.grid_frame.pack()
        # ----------------------------------------------------
        # Inference mode
        # ----------------------------------------------------
        mode_frame = ttk.LabelFrame(
            self.root,
            text="Inference Mode",
            padding=10
        )
        mode_frame.pack(
            fill=tk.X,
            padx=10,
            pady=5
        )
        self.mode_var = tk.StringVar(
            value="simulate"
        )
        ttk.Radiobutton(
            mode_frame,
            text="Software Simulation (FP32 model, INT8 input)",
            variable=self.mode_var,
            value="simulate"
        ).pack(
            anchor=tk.W
        )
        ttk.Radiobutton(
            mode_frame,
            text="Real FPGA - UART",
            variable=self.mode_var,
            value="uart"
        ).pack(
            anchor=tk.W
        )
        # ----------------------------------------------------
        # UART
        # ----------------------------------------------------
        uart_frame = ttk.Frame(
            self.root,
            padding=10
        )
        uart_frame.pack(
            fill=tk.X
        )
        ttk.Label(
            uart_frame,
            text="COM Port:"
        ).pack(
            side=tk.LEFT
        )
        self.port_var = tk.StringVar(
            value="COM3"
        )
        self.port_box = ttk.Combobox(
            uart_frame,
            textvariable=self.port_var,
            width=12
        )
        self.port_box.pack(
            side=tk.LEFT,
            padx=5
        )
        ttk.Button(
            uart_frame,
            text="Refresh",
            command=self.refresh_ports
        ).pack(
            side=tk.LEFT
        )
        self.refresh_ports()
        # ----------------------------------------------------
        # Main button
        # ----------------------------------------------------
        action_frame = ttk.Frame(
            self.root,
            padding=10
        )
        action_frame.pack(
            fill=tk.X
        )
        self.send_btn = ttk.Button(
            action_frame,
            text="Generate Input MEM + Run",
            command=self.on_send,
            state=tk.DISABLED
        )
        self.send_btn.pack()
        # ----------------------------------------------------
        # Result
        # ----------------------------------------------------
        result_frame = ttk.LabelFrame(
            self.root,
            text="Result",
            padding=20
        )
        result_frame.pack(
            fill=tk.BOTH,
            expand=True,
            padx=10,
            pady=10
        )
        self.result_label = ttk.Label(
            result_frame,
            text="Prediction: --",
            font=("Segoe UI", 20, "bold")
        )
        self.result_label.pack()
        # ----------------------------------------------------
        # MEM path
        # ----------------------------------------------------
        self.mem_label = ttk.Label(
            result_frame,
            text="Input MEM: --",
            font=("Segoe UI", 9)
        )
        self.mem_label.pack(
            pady=5
        )
        # ----------------------------------------------------
        # Status
        # ----------------------------------------------------
        self.status_label = ttk.Label(
            result_frame,
            text="Loading CIFAR-10 test set...",
            font=("Segoe UI", 10)
        )
        self.status_label.pack(
            pady=10
        )
    # ========================================================
    # COM PORT LIST
    # ========================================================
    def refresh_ports(self):
        if serial is None:
            return
        ports = [
            p.device
            for p in serial.tools.list_ports.comports()
        ]
        self.port_box["values"] = ports
        if ports and self.port_var.get() not in ports:
            self.port_var.set(ports[0])
    # ========================================================
    # DATASET LOADING
    # ========================================================
    def _load_dataset_async(self):
        threading.Thread(
            target=self._load_dataset,
            daemon=True
        ).start()
    def _load_dataset(self):
        try:
            import torchvision
            self.dataset = (
                torchvision.datasets.CIFAR10(
                    root=DATA_DIR,
                    train=False,
                    download=True,
                    transform=None
                )
            )
            self.root.after(
                0,
                self._on_dataset_ready
            )
        except Exception as e:
            error_message = str(e)
            self.root.after(
                0,
                lambda msg=error_message: self.status_label.config(
                    text=f"Failed to load CIFAR-10: {msg}"
                )
            )
    def _on_dataset_ready(self):
        self.status_label.config(
            text="CIFAR-10 test set ready."
        )
        self.reshuffle()
    # ========================================================
    # CREATE IMAGE GRID
    # ========================================================
    def reshuffle(self):
        if self.dataset is None:
            return
        # ----------------------------------------------------
        # Select 9 random images
        # ----------------------------------------------------
        self.current_indices = random.sample(
            range(
                len(self.dataset)
            ),
            GRID_SIZE
        )
        self.selected_index = None
        self.selected_frame = None
        self.send_btn.config(
            state=tk.DISABLED
        )
        self.result_label.config(
            text="Prediction: --"
        )
        self.mem_label.config(
            text="Input MEM: --"
        )
        # ----------------------------------------------------
        # Clear old grid
        # ----------------------------------------------------
        for widget in (
            self.grid_frame.winfo_children()
        ):
            widget.destroy()
        self.thumb_refs.clear()
        # ----------------------------------------------------
        # Build 3x3 grid
        # ----------------------------------------------------
        cols = 3
        for i, idx in enumerate(
            self.current_indices
        ):
            pil_img, label = (
                self.dataset[idx]
            )
            # Display enlarged 32x32 image
            disp_img = pil_img.resize(
                (
                    THUMB_DISPLAY_PX,
                    THUMB_DISPLAY_PX
                ),
                Image.Resampling.NEAREST
            )
            photo = ImageTk.PhotoImage(
                disp_img
            )
            self.thumb_refs.append(
                photo
            )
            cell = ttk.Frame(
                self.grid_frame,
                borderwidth=2,
                relief="flat"
            )
            cell.grid(
                row=i // cols,
                column=i % cols,
                padx=8,
                pady=8
            )
            image_label = tk.Label(
                cell,
                image=photo,
                cursor="hand2"
            )
            image_label.pack()
            image_label.bind(
                "<Button-1>",
                lambda event,
                       image_idx=idx,
                       frame=cell:
                       self.on_select(
                           image_idx,
                           frame
                       )
            )
            ttk.Label(
                cell,
                text=CIFAR10_CLASSES[label],
                font=("Segoe UI", 9)
            ).pack()
    # ========================================================
    # IMAGE SELECTION
    # ========================================================
    def on_select(
        self,
        dataset_idx,
        cell_frame
    ):
        # Remove previous selection
        if (
            self.selected_frame is not None
            and self.selected_frame.winfo_exists()
        ):
            self.selected_frame.config(
                relief="flat"
            )
        # Highlight selected image
        if cell_frame.winfo_exists():
            cell_frame.config(
                relief="solid"
            )
        self.selected_frame = cell_frame
        self.selected_index = dataset_idx
        self.send_btn.config(
            state=tk.NORMAL
        )
        self.result_label.config(
            text="Prediction: --"
        )
        self.status_label.config(
            text=(
                f"Selected image #{dataset_idx}"
            )
        )
    # ========================================================
    # GENERATE INPUT MEM + RUN
    # ========================================================
    def on_send(self):
        if (
            self.selected_index is None
            or self.dataset is None
        ):
            return
        # ----------------------------------------------------
        # Get selected image
        # ----------------------------------------------------
        pil_img, true_label = (
            self.dataset[
                self.selected_index
            ]
        )
        # ----------------------------------------------------
        # Quantize
        # ----------------------------------------------------
        try:
            quantized = (
                preprocess_and_quantize(
                    pil_img
                )
            )
        except Exception as e:
            messagebox.showerror(
                "Quantization Error",
                str(e)
            )
            return
        # ----------------------------------------------------
        # Write input_image.mem
        # ----------------------------------------------------
        try:
            count = write_input_mem(
                quantized
            )
        except Exception as e:
            messagebox.showerror(
                "MEM Generation Error",
                str(e)
            )
            return
        # ----------------------------------------------------
        # Update GUI
        # ----------------------------------------------------
        self.mem_label.config(
            text=(
                "Input MEM: "
                "fpga_mem/input/input_image.mem "
                f"({count} values)"
            )
        )
        self.send_btn.config(
            state=tk.DISABLED
        )
        self.status_label.config(
            text=(
                "input_image.mem generated. "
                "Running inference..."
            )
        )
        # ----------------------------------------------------
        # Run inference
        # ----------------------------------------------------
        threading.Thread(
            target=self._run_inference,
            args=(quantized, true_label),
            daemon=True
        ).start()
    # ========================================================
    # INFERENCE THREAD
    # ========================================================
    def _run_inference(
        self,
        quantized,
        true_label=None
    ):
        try:
            if (
                self.mode_var.get()
                == "simulate"
            ):
                prediction = (
                    self._simulate_inference(
                        quantized
                    )
                )
            else:
                prediction = (
                    self._uart_inference(
                        quantized
                    )
                )
            self.root.after(
                0,
                lambda: self._show_result(
                    prediction,
                    true_label
                )
            )
        except Exception as e:
            error_message = str(e)
            self.root.after(
                0,
                lambda msg=error_message: self._show_error(msg)
            )
    # ========================================================
    # SOFTWARE SIMULATION
    # ========================================================
    def _simulate_inference(
        self,
        quantized
    ):
        # ----------------------------------------------------
        # Load model once
        # ----------------------------------------------------
        if self.model is None:
            if not os.path.exists(
                CHECKPOINT_PATH
            ):
                raise RuntimeError(
                    "Checkpoint not found:\n\n"
                    + CHECKPOINT_PATH
                )
            self.model = (
                MobileNetV1CIFAR10(
                    num_classes=NUM_CLASSES,
                    width_mult=WIDTH_MULT
                )
            )
            checkpoint = torch.load(
                CHECKPOINT_PATH,
                map_location="cpu"
            )
            # Support direct state_dict
            # and checkpoint dictionaries.
            if (
                isinstance(
                    checkpoint,
                    dict
                )
                and "state_dict" in checkpoint
            ):
                state_dict = (
                    checkpoint["state_dict"]
                )
            else:
                state_dict = checkpoint
            self.model.load_state_dict(
                state_dict
            )
            self.model.eval()
        # ----------------------------------------------------
        # INT8 -> normalized float
        # ----------------------------------------------------
        dequantized = dequantize(
            quantized
        )
        # HWC -> CHW
        tensor = torch.from_numpy(
            dequantized.transpose(
                2,
                0,
                1
            )
        ).unsqueeze(0)
        # ----------------------------------------------------
        # Run model
        # ----------------------------------------------------
        with torch.no_grad():
            logits = self.model(
                tensor
            )
        prediction = int(
            logits.argmax(
                dim=1
            ).item()
        )
        return prediction
    # ========================================================
    # UART INFERENCE
    # ========================================================
    def _uart_inference(self, quantized):
        if serial is None:
            raise RuntimeError(
                "pyserial is not installed.\n"
                "Run: pip install pyserial"
            )

        port = self.port_var.get().strip()
        if not port:
            raise RuntimeError("Please enter the FPGA UART COM port.")

        # Flatten the image in the configured RTL memory order.
        flat = to_memory_order(quantized)
        if len(flat) != 3072:
            raise RuntimeError(
                f"Expected 3072 input values, got {len(flat)}"
            )

        # Convert signed INT8 values to raw 8-bit two's-complement bytes.
        payload = np.asarray(flat, dtype=np.int8).view(np.uint8).tobytes()
        if len(payload) != 3072:
            raise RuntimeError(
                f"Expected 3072 UART bytes, got {len(payload)}"
            )

        print("\n========== UART DEBUG ==========")
        print(f"[UART DEBUG] Port: {port}")
        print(f"[UART DEBUG] Baud rate: {UART_BAUD}")
        print(f"[UART DEBUG] Payload length: {len(payload)} bytes")
        print(f"[UART DEBUG] First 16 bytes: {payload[:16].hex(' ')}")
        print(f"[UART DEBUG] Last 16 bytes:  {payload[-16:].hex(' ')}")

        # Existing protocol: transmit 3072 bytes, then read one class byte.
        with serial.Serial(
            port=port,
            baudrate=UART_BAUD,
            timeout=UART_TIMEOUT_S,
            write_timeout=10.0
        ) as ser:
            # Clear bytes left over from a previous session before this request.
            ser.reset_input_buffer()
            ser.reset_output_buffer()

            print("[UART DEBUG] Sending image...")
            bytes_sent = ser.write(payload)
            ser.flush()
            print(
                f"[UART DEBUG] Bytes accepted by serial write: {bytes_sent}"
            )

            if bytes_sent != len(payload):
                raise RuntimeError(
                    f"UART sent only {bytes_sent} of {len(payload)} bytes."
                )

            print("[UART DEBUG] Image sent. Waiting for FPGA class response...")
            result = ser.read(1)

            if len(result) != 1:
                print("[UART DEBUG] No response received before timeout.")
                raise RuntimeError(
                    f"No class response received from FPGA within {UART_TIMEOUT_S:.0f} seconds."
                )

            class_id = result[0]
            print(f"[UART DEBUG] Raw response: {result.hex(' ')}")
            print(
                f"[UART DEBUG] Received class ID: {class_id} "
                f"(0x{class_id:02X})"
            )
            print("================================\n")

            if not (0 <= class_id <= 9):
                raise RuntimeError(
                    f"Invalid class ID from FPGA: {class_id} "
                    f"(0x{class_id:02X}); expected 0-9."
                )

            return class_id
    # ========================================================
    # DISPLAY RESULT
    # ========================================================
    def _show_result(
        self,
        class_id,
        true_label=None
    ):
        if not (
            0 <= class_id < 10
        ):
            self._show_error(
                f"Invalid prediction: {class_id}"
            )
            return
        label = (
            CIFAR10_CLASSES[class_id]
        )
        self.result_label.config(
            text=(
                f"Prediction: "
                f"{label.capitalize()} "
                f"(class {class_id})"
            )
        )
        if true_label is None:
            msg = "Inference completed."
        else:
            ok = (class_id == true_label)
            msg = (
                f"Inference completed. True label: "
                f"{CIFAR10_CLASSES[true_label]} -> "
                f"{'MATCH' if ok else 'MISMATCH'}"
            )
        self.status_label.config(
            text=msg
        )
        self.send_btn.config(
            state=tk.NORMAL
        )
    # ========================================================
    # ERROR
    # ========================================================
    def _show_error(
        self,
        message
    ):
        self.status_label.config(
            text=f"Error: {message}"
        )
        self.send_btn.config(
            state=tk.NORMAL
        )
        messagebox.showerror(
            "Inference Error",
            message
        )
# ============================================================
# MAIN
# ============================================================
def main():
    root = tk.Tk()
    CifarSelectorGUI(
        root
    )
    root.mainloop()
# ============================================================
# ENTRY POINT
# ============================================================
if __name__ == "__main__":
    main()