# INT8 MobileNetV1 Hardware Accelerator on FPGA

An FPGA-based hardware accelerator implementing an INT8-quantized MobileNetV1 inference pipeline for image classification using the CIFAR-10 dataset.

## Project Overview

This project focuses on implementing a lightweight Convolutional Neural Network (CNN) accelerator in RTL and deploying it on an FPGA.

The accelerator performs image inference using an INT8-oriented datapath and hardware modules for convolution, memory management, classification, and UART communication.

The project also includes Python-based software utilities for model training, quantization, generation of FPGA memory initialization files, and communication with the FPGA.

## Key Features

- MobileNetV1-based image classification architecture.
- INT8 quantization-oriented hardware implementation.
- RTL implementation using Verilog.
- Depthwise and pointwise convolution processing.
- Dedicated memory organization for activations, weights, and biases.
- Global Average Pooling and Fully Connected classification stages.
- UART-based image transfer between Python software and FPGA.
- Testbenches for individual hardware modules and top-level inference.
- Python utilities for model training, evaluation, and FPGA data generation.

## System Architecture

The inference pipeline consists of the following major stages:

1. **Input Image:** A 32 × 32 RGB image from the CIFAR-10 dataset.
2. **Stem Convolution:** Initial feature extraction.
3. **Depthwise Convolution:** Spatial feature extraction using depthwise filtering.
4. **Pointwise Convolution:** Channel-wise feature combination using 1 × 1 convolution.
5. **Global Average Pooling:** Spatial feature aggregation.
6. **Fully Connected Layer:** Final classification into one of ten CIFAR-10 classes.

### Architecture Overview

```text
       Input Image
       32 × 32 × 3
             |
             v
      Stem Convolution
             |
             v
    Depthwise Convolution
             |
             v
    Pointwise Convolution
             |
             v
      Feature Extraction
             |
             v
   Global Average Pooling
             |
             v
     Fully Connected
             |
             v
      10 Class Output
```

## Hardware Implementation

The hardware design is organized into modular Verilog components.

| Hardware Block | Function |
|---|---|
| Stem Convolution | Initial feature extraction |
| Depthwise Convolution | Spatial convolution |
| Pointwise Convolution | Channel mixing |
| Activation BRAM | Stores intermediate feature maps |
| Weight ROM | Stores convolution weights |
| Bias ROM | Stores bias parameters |
| Global Average Pooling | Aggregates feature maps |
| Fully Connected | Produces classification scores |
| UART RX | Receives image data |
| UART TX | Transmits prediction results |
| Clock Divider | Generates the accelerator clock |

### FPGA Platform

- FPGA Board: Arty A7-100T
- FPGA Family: Xilinx Artix-7
- HDL: Verilog
- FPGA Development Tool: Xilinx Vivado

## INT8 Quantization

The software flow includes model quantization and generation of hardware-compatible parameters.

The quantization flow prepares model parameters and image data for the RTL implementation.

The generated hardware files include:

- Quantized input image data.
- Convolution weights.
- Bias values.
- Quantization scales.
- Requantization parameters.
- Memory initialization files (`.mem`).

The generated memory files are used by the FPGA memory modules during inference.

## UART Communication

The project supports image transfer from a Python application to the FPGA through UART.

| Parameter | Configuration |
|---|---|
| Image dimensions | 32 × 32 |
| Image channels | 3 (RGB) |
| Input image size | 3072 bytes |
| Baud rate | 115200 |
| Output | One-byte predicted class ID |

The Python software sends the image data to the FPGA. After inference, the FPGA returns the predicted class ID through UART.

## Software Implementation

The software directory contains utilities for:

- MobileNetV1 model definition.
- CIFAR-10 model training.
- Quantized model evaluation.
- Weight and bias export.
- FPGA memory file generation.
- Address map generation.
- Golden reference generation.
- UART communication.
- GUI-based image input.
- Live camera and image testing.

## Verification

The `TESTBENCH` directory contains Verilog testbenches for functional verification.

| Testbench | Verification Target |
|---|---|
| `tb_dw1_4mac.v` | Depthwise convolution |
| `tb_dw_pw.v` | Depthwise and pointwise integration |
| `tb_pw1.v` | Pointwise convolution |
| `tb_mobilenetv1.v` | Top-level MobileNetV1 inference |

The testbenches are intended to verify the functionality of individual processing blocks and their integration into the accelerator.

## Repository Structure

```text
.
├── RTL/
│   ├── deptwise_convolution/
│   ├── pointwise_convolution/
│   ├── stem_convolution(conventional_convolution)/
│   ├── memory_organization/
│   ├── uart/
│   ├── fpga_top.v
│   ├── mobilenet_top25.v
│   ├── fc.v
│   ├── global_average_pool.v
│   └── clock_divider.v
│
├── software/
│   ├── training/
│   ├── fpga_mem/
│   └── outputs/
│
├── TESTBENCH/
│   ├── tb_dw1_4mac.v
│   ├── tb_dw_pw.v
│   ├── tb_pw1.v
│   └── tb_mobilenetv1.v
│
├── VIDEO+IMAGE/
│
└── .gitignore
```

## Tools and Technologies

- Verilog HDL
- Xilinx Vivado
- FPGA Design and Implementation
- Python
- PyTorch
- MobileNetV1
- CIFAR-10
- INT8 Quantization
- UART Communication
- Block RAM
- RTL Simulation and Verification

## Future Improvements

- Further optimization of FPGA resource utilization.
- Improvement of inference throughput and latency.
- Extended hardware verification using SystemVerilog and UVM.
- Additional test scenarios for UART communication and memory interfaces.
- Further optimization of the INT8 datapath.

## Project Objective

The main objective is to demonstrate the implementation and verification of a quantized CNN inference accelerator using RTL hardware design, FPGA memory organization, and software-to-hardware communication.

This project combines digital design, FPGA implementation, embedded machine learning, and hardware verification.

---

**Project:** INT8 MobileNetV1 Hardware Accelerator for FPGA  
**Dataset:** CIFAR-10  
**Target Platform:** Arty A7-100T  
**HDL:** Verilog
