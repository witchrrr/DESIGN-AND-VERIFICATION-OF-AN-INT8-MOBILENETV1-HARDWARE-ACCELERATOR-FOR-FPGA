
import os
import pickle
import numpy as np
from PIL import Image

# Folder containing the extracted CIFAR-10 dataset
dataset_folder = r"C:\Users\PRATYUSH KUMAR\Downloads\cifar-10-batches-py"
output_folder = r"C:\Users\PRATYUSH KUMAR\Downloads\CIFAR10_Print_Images"

os.makedirs(output_folder, exist_ok=True)

class_names = [
    "airplane", "automobile", "bird", "cat", "deer",
    "dog", "frog", "horse", "ship", "truck"
]

# Load the official test batch
with open(os.path.join(dataset_folder, "test_batch"), "rb") as f:
    batch = pickle.load(f, encoding="bytes")

images = batch[b"data"]
labels = batch[b"labels"]

# Save one original test image for each class
for class_id, class_name in enumerate(class_names):
    index = labels.index(class_id)

    # Convert CIFAR-10 channel layout to RGB image layout
    image = images[index].reshape(3, 32, 32).transpose(1, 2, 0)

    # Enlarge for printing while preserving the original pixels
    picture = Image.fromarray(image.astype(np.uint8))
    picture = picture.resize((320, 320), Image.Resampling.NEAREST)

    filename = f"class_{class_id}_{class_name}.png"
    picture.save(os.path.join(output_folder, filename))

    print(f"Saved: {filename}")

print("Finished! Check C:\\CIFAR10_Print_Images")
