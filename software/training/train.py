import os
import time

import torch
import torch.nn as nn
import torch.optim as optim
from torch.utils.data import DataLoader, TensorDataset

from model import MobileNetV1CIFAR10


# ============================================================
# CONFIGURATION
# ============================================================

SMOKE_TEST = False

WIDTH_MULT = 2.0

BATCH_SIZE = 128
EPOCHS = 200

LR = 0.01
MOMENTUM = 0.9
WEIGHT_DECAY = 5e-4


# ============================================================
# DEVICE
# ============================================================

DEVICE = torch.device(
    "cuda" if torch.cuda.is_available() else "cpu"
)


# ============================================================
# PROJECT DIRECTORIES
# ============================================================

SCRIPT_DIR = os.path.dirname(
    os.path.abspath(__file__)
)

PROJECT_ROOT = os.path.dirname(
    SCRIPT_DIR
)


# ============================================================
# OUTPUT DIRECTORY
# ============================================================

OUTPUT_DIR = os.path.join(
    PROJECT_ROOT,
    "outputs",
    "training"
)

os.makedirs(
    OUTPUT_DIR,
    exist_ok=True
)


# ============================================================
# OUTPUT FILES
# ============================================================

BEST_PATH = os.path.join(
    OUTPUT_DIR,
    "best_model.pth"
)

FINAL_PATH = os.path.join(
    OUTPUT_DIR,
    "final_model.pth"
)

LOG_PATH = os.path.join(
    OUTPUT_DIR,
    "training_log.txt"
)


# ============================================================
# DATASET DIRECTORY
# ============================================================

DATA_DIR = os.path.join(
    PROJECT_ROOT,
    "data"
)

os.makedirs(
    DATA_DIR,
    exist_ok=True
)


# ============================================================
# CIFAR-10 DATA LOADERS
# ============================================================

def get_dataloaders():

    # --------------------------------------------------------
    # Smoke test
    # --------------------------------------------------------

    if SMOKE_TEST:

        n_train = 256
        n_val = 64

        train_x = torch.randn(
            n_train,
            3,
            32,
            32
        )

        train_y = torch.randint(
            0,
            10,
            (n_train,)
        )

        val_x = torch.randn(
            n_val,
            3,
            32,
            32
        )

        val_y = torch.randint(
            0,
            10,
            (n_val,)
        )

        train_loader = DataLoader(
            TensorDataset(
                train_x,
                train_y
            ),
            batch_size=BATCH_SIZE,
            shuffle=True
        )

        val_loader = DataLoader(
            TensorDataset(
                val_x,
                val_y
            ),
            batch_size=BATCH_SIZE,
            shuffle=False
        )

        return train_loader, val_loader


    # --------------------------------------------------------
    # CIFAR-10
    # --------------------------------------------------------

    import torchvision
    import torchvision.transforms as T


    # --------------------------------------------------------
    # Training preprocessing
    # --------------------------------------------------------

    train_tf = T.Compose(
        [
            T.RandomCrop(
                32,
                padding=4
            ),

            T.RandomHorizontalFlip(),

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
            ),
        ]
    )


    # --------------------------------------------------------
    # Validation preprocessing
    # --------------------------------------------------------

    val_tf = T.Compose(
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
            ),
        ]
    )


    # --------------------------------------------------------
    # CIFAR-10 datasets
    # --------------------------------------------------------

    print("[INFO] Loading CIFAR-10 dataset...")

    train_set = torchvision.datasets.CIFAR10(
        root=DATA_DIR,
        train=True,
        download=True,
        transform=train_tf
    )

    val_set = torchvision.datasets.CIFAR10(
        root=DATA_DIR,
        train=False,
        download=True,
        transform=val_tf
    )


    # --------------------------------------------------------
    # DataLoader settings
    # --------------------------------------------------------

    if os.name == "nt":
        num_workers = 2
    else:
        num_workers = 4


    train_loader = DataLoader(
        train_set,
        batch_size=BATCH_SIZE,
        shuffle=True,
        num_workers=num_workers,
        pin_memory=torch.cuda.is_available()
    )


    val_loader = DataLoader(
        val_set,
        batch_size=BATCH_SIZE,
        shuffle=False,
        num_workers=num_workers,
        pin_memory=torch.cuda.is_available()
    )


    print(
        f"[INFO] Training samples: {len(train_set)}"
    )

    print(
        f"[INFO] Validation samples: {len(val_set)}"
    )

    print(
        f"[INFO] Batch size: {BATCH_SIZE}"
    )

    print(
        f"[INFO] DataLoader workers: {num_workers}"
    )


    return train_loader, val_loader


# ============================================================
# TRAIN ONE EPOCH
# ============================================================

def train_one_epoch(
    model,
    loader,
    criterion,
    optimizer
):

    model.train()

    total_loss = 0.0
    correct = 0
    total = 0


    for x, y in loader:

        x = x.to(DEVICE)
        y = y.to(DEVICE)


        optimizer.zero_grad()


        # Forward
        out = model(x)


        # Loss
        loss = criterion(
            out,
            y
        )


        # Backpropagation
        loss.backward()


        # Update weights
        optimizer.step()


        # Statistics
        total_loss += (
            loss.item() *
            x.size(0)
        )

        correct += (
            out.argmax(1) == y
        ).sum().item()

        total += x.size(0)


    average_loss = (
        total_loss / total
    )

    accuracy = (
        correct / total
    )


    return average_loss, accuracy


# ============================================================
# VALIDATION
# ============================================================

@torch.no_grad()
def evaluate(
    model,
    loader,
    criterion
):

    model.eval()

    total_loss = 0.0
    correct = 0
    total = 0


    for x, y in loader:

        x = x.to(DEVICE)
        y = y.to(DEVICE)


        # Forward
        out = model(x)


        # Loss
        loss = criterion(
            out,
            y
        )


        # Statistics
        total_loss += (
            loss.item() *
            x.size(0)
        )

        correct += (
            out.argmax(1) == y
        ).sum().item()

        total += x.size(0)


    average_loss = (
        total_loss / total
    )

    accuracy = (
        correct / total
    )


    return average_loss, accuracy


# ============================================================
# MAIN TRAINING FUNCTION
# ============================================================

def main():

    # --------------------------------------------------------
    # Information
    # --------------------------------------------------------

    print("=" * 70)
    print("MobileNetV1 CIFAR-10 Training")
    print("=" * 70)

    print(
        f"[INFO] Device        : {DEVICE}"
    )

    print(
        f"[INFO] Width Mult    : {WIDTH_MULT}"
    )

    print(
        f"[INFO] Batch Size    : {BATCH_SIZE}"
    )

    print(
        f"[INFO] Epochs        : {EPOCHS}"
    )

    print(
        f"[INFO] Learning Rate : {LR}"
    )

    print(
        f"[INFO] Momentum      : {MOMENTUM}"
    )

    print(
        f"[INFO] Weight Decay  : {WEIGHT_DECAY}"
    )

    print(
        f"[INFO] Output Dir    : {OUTPUT_DIR}"
    )

    print("=" * 70)


    # --------------------------------------------------------
    # Data
    # --------------------------------------------------------

    train_loader, val_loader = (
        get_dataloaders()
    )


    # --------------------------------------------------------
    # Model
    # --------------------------------------------------------

    model = MobileNetV1CIFAR10(
        num_classes=10,
        width_mult=WIDTH_MULT
    ).to(DEVICE)


    # --------------------------------------------------------
    # Parameter count
    # --------------------------------------------------------

    total_params = sum(
        p.numel()
        for p in model.parameters()
    )


    trainable_params = sum(
        p.numel()
        for p in model.parameters()
        if p.requires_grad
    )


    print(
        f"[INFO] Total parameters    : "
        f"{total_params:,}"
    )

    print(
        f"[INFO] Trainable parameters: "
        f"{trainable_params:,}"
    )


    # --------------------------------------------------------
    # Loss
    # --------------------------------------------------------

    criterion = nn.CrossEntropyLoss()


    # --------------------------------------------------------
    # Optimizer
    # --------------------------------------------------------

    optimizer = optim.SGD(
        model.parameters(),
        lr=LR,
        momentum=MOMENTUM,
        weight_decay=WEIGHT_DECAY
    )


    # --------------------------------------------------------
    # Epoch count
    # --------------------------------------------------------

    epochs = (
        2 if SMOKE_TEST
        else EPOCHS
    )


    # --------------------------------------------------------
    # Learning-rate scheduler
    # --------------------------------------------------------

    scheduler = (
        optim.lr_scheduler.CosineAnnealingLR(
            optimizer,
            T_max=epochs
        )
    )


    # --------------------------------------------------------
    # Best accuracy
    # --------------------------------------------------------

    best_acc = 0.0


    # --------------------------------------------------------
    # Start fresh training log
    # --------------------------------------------------------

    with open(
        LOG_PATH,
        "w"
    ) as f:

        f.write(
            "MobileNetV1 CIFAR-10 Training Log\n"
        )

        f.write(
            "=" * 70 + "\n"
        )

        f.write(
            f"Device: {DEVICE}\n"
        )

        f.write(
            f"Width Multiplier: {WIDTH_MULT}\n"
        )

        f.write(
            f"Batch Size: {BATCH_SIZE}\n"
        )

        f.write(
            f"Epochs: {epochs}\n"
        )

        f.write(
            f"Learning Rate: {LR}\n"
        )

        f.write(
            f"Momentum: {MOMENTUM}\n"
        )

        f.write(
            f"Weight Decay: {WEIGHT_DECAY}\n"
        )

        f.write(
            "=" * 70 + "\n"
        )


    # ========================================================
    # TRAINING LOOP
    # ========================================================

    for epoch in range(
        1,
        epochs + 1
    ):

        start_time = time.time()


        # ----------------------------------------------------
        # Training
        # ----------------------------------------------------

        train_loss, train_acc = (
            train_one_epoch(
                model,
                train_loader,
                criterion,
                optimizer
            )
        )


        # ----------------------------------------------------
        # Validation
        # ----------------------------------------------------

        val_loss, val_acc = (
            evaluate(
                model,
                val_loader,
                criterion
            )
        )


        # ----------------------------------------------------
        # Update learning rate
        # ----------------------------------------------------

        scheduler.step()


        elapsed = (
            time.time() -
            start_time
        )


        current_lr = (
            optimizer.param_groups[0]["lr"]
        )


        # ----------------------------------------------------
        # Console output
        # ----------------------------------------------------

        print(
            f"Epoch {epoch:3d}/{epochs} | "
            f"Train Loss: {train_loss:.4f} | "
            f"Train Acc: {train_acc:.4f} | "
            f"Val Loss: {val_loss:.4f} | "
            f"Val Acc: {val_acc:.4f} | "
            f"LR: {current_lr:.6f} | "
            f"Time: {elapsed:.1f}s"
        )


        # ----------------------------------------------------
        # Save training log
        # ----------------------------------------------------

        with open(
            LOG_PATH,
            "a"
        ) as f:

            f.write(
                f"Epoch {epoch:3d}/{epochs} | "
                f"Train Loss: {train_loss:.6f} | "
                f"Train Acc: {train_acc:.6f} | "
                f"Val Loss: {val_loss:.6f} | "
                f"Val Acc: {val_acc:.6f} | "
                f"LR: {current_lr:.8f} | "
                f"Time: {elapsed:.1f}s\n"
            )


        # ----------------------------------------------------
        # Save best model
        # ----------------------------------------------------

        if val_acc > best_acc:

            best_acc = val_acc

            torch.save(
                model.state_dict(),
                BEST_PATH
            )

            print(
                f"[CHECKPOINT] New best model saved: "
                f"{best_acc:.4f}"
            )


    # ========================================================
    # SAVE FINAL MODEL
    # ========================================================

    torch.save(
        model.state_dict(),
        FINAL_PATH
    )


    # ========================================================
    # FINAL INFORMATION
    # ========================================================

    print()
    print("=" * 70)

    print(
        f"[SUCCESS] Training complete."
    )

    print(
        f"[SUCCESS] Best Val Accuracy: "
        f"{best_acc:.4f}"
    )

    print(
        f"[SUCCESS] Best model:"
    )

    print(
        f"          {BEST_PATH}"
    )

    print(
        f"[SUCCESS] Final model:"
    )

    print(
        f"          {FINAL_PATH}"
    )

    print(
        f"[SUCCESS] Training log:"
    )

    print(
        f"          {LOG_PATH}"
    )

    print("=" * 70)


# ============================================================
# ENTRY POINT
# ============================================================

if __name__ == "__main__":
    main()