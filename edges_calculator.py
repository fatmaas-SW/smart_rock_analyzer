import cv2
import numpy as np

rocks = ["basalt.jpg", "sulfur.jpg", "chert.jpg"]

for rock in rocks:
    img = cv2.imread(rock, cv2.IMREAD_GRAYSCALE)

    edges = cv2.Canny(img, 50, 150)
    edge_count = np.sum(edges > 0)

    brightness = int(np.mean(img))

    print(f"{rock}:")
    print(f"  Brightness = {brightness}")
    print(f"  Edges = {edge_count}\n")
