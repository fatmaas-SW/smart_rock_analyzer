import joblib
import numpy as np
import pandas as pd

# Load model + label encoder
model = joblib.load("model/model.pkl")
le_name = joblib.load("model/le_name.pkl")

print("\n=== Rock Prediction System ===")

# إدخالات RGB من المستخدم
R = int(input("Enter R value: "))
G = int(input("Enter G value: "))
B = int(input("Enter B value: "))

# Predict rock name (RGB only)
features = np.array([[R, G, B]])
pred = model.predict(features)[0]
rock_name = le_name.inverse_transform([pred])[0]

# Load dataset to get texture (output only)
data = pd.read_csv("data/rocks_samples.csv")
texture_value = data[data['name'] == rock_name].iloc[0]['texture']

print("\n--- Prediction Result ---")
print(f"Rock Type: {rock_name}")
print(f"Color: R={R}, G={G}, B={B}")
print(f"Texture (output only): {texture_value}")


