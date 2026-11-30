import torch
import torch.nn as nn


class ConvBNReLU(nn.Module):
    def __init__(self, in_channels, out_channels, kernel_size=3, stride=1):
        super().__init__()

        padding = kernel_size // 2

        self.conv = nn.Conv2d(
            in_channels,
            out_channels,
            kernel_size=kernel_size,
            stride=stride,
            padding=padding,
            bias=False
        )

        self.bn = nn.BatchNorm2d(out_channels)
        self.relu = nn.ReLU(inplace=True)

    def forward(self, x):
        return self.relu(self.bn(self.conv(x)))


class DepthwiseSeparableConv(nn.Module):
    def __init__(self, in_channels, out_channels, stride=1):
        super().__init__()

        self.depthwise = nn.Conv2d(
            in_channels,
            in_channels,
            kernel_size=3,
            stride=stride,
            padding=1,
            groups=in_channels,
            bias=False
        )

        self.dw_bn = nn.BatchNorm2d(in_channels)
        self.dw_relu = nn.ReLU(inplace=True)

        self.pointwise = nn.Conv2d(
            in_channels,
            out_channels,
            kernel_size=1,
            stride=1,
            padding=0,
            bias=False
        )

        self.pw_bn = nn.BatchNorm2d(out_channels)
        self.pw_relu = nn.ReLU(inplace=True)

    def forward(self, x):
        x = self.depthwise(x)
        x = self.dw_bn(x)
        x = self.dw_relu(x)

        x = self.pointwise(x)
        x = self.pw_bn(x)
        x = self.pw_relu(x)

        return x


class MobileNetV1CIFAR10(nn.Module):
    def __init__(self, num_classes=10, width_mult=2.0):
        super().__init__()

        def channels(c):
            return int(c * width_mult)

        # --------------------------------------------------
        # STEM
        # 3 -> 64
        # 32x32 -> 32x32
        # --------------------------------------------------
        self.stem = ConvBNReLU(
            3,
            channels(32),
            kernel_size=3,
            stride=1
        )

        # --------------------------------------------------
        # DW1 / PW1
        # 64 -> 64
        # 32x32 -> 32x32
        # --------------------------------------------------
        self.dw_sep_1 = DepthwiseSeparableConv(
            channels(32),
            channels(32),
            stride=1
        )

        # --------------------------------------------------
        # DW2 / PW2
        # 64 -> 128
        # 32x32 -> 16x16
        # --------------------------------------------------
        self.dw_sep_2 = DepthwiseSeparableConv(
            channels(32),
            channels(64),
            stride=2
        )

        # --------------------------------------------------
        # DW3 / PW3
        # 128 -> 128
        # 16x16 -> 16x16
        # --------------------------------------------------
        self.dw_sep_3 = DepthwiseSeparableConv(
            channels(64),
            channels(64),
            stride=1
        )

        # --------------------------------------------------
        # DW4 / PW4
        # 128 -> 256
        # 16x16 -> 8x8
        # --------------------------------------------------
        self.dw_sep_4 = DepthwiseSeparableConv(
            channels(64),
            channels(128),
            stride=2
        )

        # --------------------------------------------------
        # DW5 / PW5
        # 256 -> 256
        # 8x8 -> 8x8
        # --------------------------------------------------
        self.dw_sep_5 = DepthwiseSeparableConv(
            channels(128),
            channels(128),
            stride=1
        )

        # --------------------------------------------------
        # DW6 / PW6
        # 256 -> 256
        # 8x8 -> 8x8
        # --------------------------------------------------
        self.dw_sep_6 = DepthwiseSeparableConv(
            channels(128),
            channels(128),
            stride=1
        )

        # --------------------------------------------------
        # DW7 / PW7
        # 256 -> 256
        # 8x8 -> 8x8
        # --------------------------------------------------
        self.dw_sep_7 = DepthwiseSeparableConv(
            channels(128),
            channels(128),
            stride=1
        )

        # --------------------------------------------------
        # GLOBAL AVERAGE POOL
        # --------------------------------------------------
        self.avgpool = nn.AdaptiveAvgPool2d((1, 1))

        # --------------------------------------------------
        # CLASSIFIER
        # 256 -> 10
        # --------------------------------------------------
        self.fc = nn.Linear(
            channels(128),
            num_classes
        )

    def forward(self, x):

        x = self.stem(x)

        x = self.dw_sep_1(x)
        x = self.dw_sep_2(x)
        x = self.dw_sep_3(x)
        x = self.dw_sep_4(x)
        x = self.dw_sep_5(x)
        x = self.dw_sep_6(x)
        x = self.dw_sep_7(x)

        x = self.avgpool(x)
        x = torch.flatten(x, 1)

        x = self.fc(x)

        return x