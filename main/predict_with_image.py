import cv2
import joblib
import numpy as np

# Load model & encoders
model = joblib.load('../model/model.pkl')
le_texture = joblib.load('../model/le_texture.pkl')
le_name = joblib.load('../model/le_name.pkl')

# Capture image
cap = cv2.VideoCapture(0)
ret, frame = cap.read()
cap.release()

if not ret:
    print("Error: Camera not detected")
    exit()

img_rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
R_img, G_img, B_img = img_rgb.mean(axis=(0,1))

# Example: pick texture from CSV
textures = le_texture.classes_
best_texture = textures[0]
best_pred = model.predict([[R_img, G_img, B_img, le_texture.transform([best_texture])[0]]])[0]

rock_name = le_name.inverse_transform([best_pred])[0]
print(f"Rock: {rock_name}")
print(f"Color: {int(R_img)}, {int(G_img)}, {int(B_img)}")
print(f"Texture: {best_texture}")
