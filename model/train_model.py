import pandas as pd
from sklearn.ensemble import RandomForestClassifier
from sklearn.preprocessing import LabelEncoder
from sklearn.metrics import accuracy_score
import joblib

# Load dataset
data = pd.read_csv("data/rocks_samples.csv")

# Features = RGB only
X = data[['R', 'G', 'B']]

# Labels = rock name
y = data['name']

# Encode labels
le_name = LabelEncoder()
y_encoded = le_name.fit_transform(y)

# Train RandomForest on all data (no split)
model = RandomForestClassifier(n_estimators=100, random_state=42)
model.fit(X, y_encoded)

# Evaluate on same data (for small dataset)
y_pred = model.predict(X)
accuracy = accuracy_score(y_encoded, y_pred)

print("Model trained successfully!")
print(f"Training accuracy: {accuracy * 100:.2f}%")

# Save model + encoder
joblib.dump(model, "model/model.pkl")
joblib.dump(le_name, "model/le_name.pkl")