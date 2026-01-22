import cv2
import numpy as np
import os
import json

rock_folders = {
    "basalt": "basalt_images",
    "sulfur": "sulfur_images",
    "chert": "chert_images"
}

results = {}

for rock_name, folder in rock_folders.items():

    brightness_values = []
    edge_values = []

    print(f"\nProcessing {rock_name}...")

    for file in os.listdir(folder):
        path = os.path.join(folder, file)

        # skip non-image files
        if not file.lower().endswith((".jpg", ".png", ".jpeg")):
            continue

        img = cv2.imread(path, cv2.IMREAD_GRAYSCALE)

        if img is None:
            print(f"⚠️ Skipped unreadable file: {file}")
            continue

        # brightness
        brightness = int(np.mean(img))

        # edges
        edges = cv2.Canny(img, 50, 150)
        edge_count = int(np.sum(edges > 0))

        brightness_values.append(brightness)
        edge_values.append(edge_count)

        print(f"{file}  ->  brightness={brightness}, edges={edge_count}")

    # compute min / max stats
    results[rock_name] = {
        "brightness_min": int(min(brightness_values)),
        "brightness_max": int(max(brightness_values)),
        "edges_min": int(min(edge_values)),
        "edges_max": int(max(edge_values))
    }

# save to json file
with open("rock_stats.json", "w") as f:
    json.dump(results, f, indent=4)

print("\nDone! Stats saved to rock_stats.json")
