#include <Wire.h>
#include "Adafruit_TCS34725.h"
#include <LiquidCrystal_I2C.h>
#include <ArduinoJson.h>
#include "SPIFFS.h"

// ================= I2C Configuration =================
#define I2C_SDA 21
#define I2C_SCL 22

// ================= UART Camera Configuration =================
#define CAM_RX 16
#define CAM_TX 17
HardwareSerial CamSerial(2);

// ================= Hardware Objects =================
LiquidCrystal_I2C lcd(0x27, 16, 2);
Adafruit_TCS34725 tcs(
  TCS34725_INTEGRATIONTIME_50MS,
  TCS34725_GAIN_4X
);

// ================= Camera Input Variables =================
int camBrightness = -1;
long camEdges = -1;

// Previous values for change detection
int prevBrightness = -1;
long prevEdges = -1;
uint16_t prevR = 0, prevG = 0, prevB = 0;

// ================= Rock Structure =================
struct Rock {
  String name;
  int r, g, b;
  String texture;
  int brightness;
  long edges;
};

Rock rocks[3];
int rockCount = 0;

// ================= Load Rocks from JSON =================
void loadRocks() {
  File file = SPIFFS.open("/rocks.json");
  if (!file) {
    Serial.println("Failed to open rocks.json");
    lcd.clear();
    lcd.print("JSON Error");
    return;
  }
  
  JsonDocument doc;
  deserializeJson(doc, file);
  rockCount = 0;
  
  for (JsonPair kv : doc.as<JsonObject>()) {
    rocks[rockCount].name = kv.key().c_str();
    rocks[rockCount].r = kv.value()["rgb"][0];
    rocks[rockCount].g = kv.value()["rgb"][1];
    rocks[rockCount].b = kv.value()["rgb"][2];
    rocks[rockCount].texture = kv.value()["texture"].as<String>();
    rocks[rockCount].brightness = kv.value()["brightness"];
    rocks[rockCount].edges = kv.value()["edges"];
    
    Serial.print("Loaded: ");
    Serial.print(rocks[rockCount].name);
    Serial.print(" - RGB(");
    Serial.print(rocks[rockCount].r);
    Serial.print(",");
    Serial.print(rocks[rockCount].g);
    Serial.print(",");
    Serial.print(rocks[rockCount].b);
    Serial.print(") B:");
    Serial.print(rocks[rockCount].brightness);
    Serial.print(" E:");
    Serial.println(rocks[rockCount].edges);
    
    rockCount++;
  }
  file.close();
  
  Serial.print("Total loaded: ");
  Serial.print(rockCount);
  Serial.println(" rocks\n");
}
// ================= Read Camera Data =================
bool readCamera() {
  if (!CamSerial.available()) return false;
  
  String line = CamSerial.readStringUntil('\n');
  line.trim();
  
  int b = line.indexOf("B:");
  int e = line.indexOf(",E:");
  
  if (b == -1  e == -1) return false;
  
  camBrightness = line.substring(b + 2, e).toInt();
  camEdges = line.substring(e + 3).toInt();
  
  return true;
}

// ================= Detect Color Name with High Accuracy =================
String detectColorName(uint16_t r, uint16_t g, uint16_t b) {
  // Handle sensor error
  if (r == 0 && g == 0 && b == 0) {
    Serial.println("⚠️ Sensor returning zeros!");
    return "error";
  }
  
  // Normalize values
  float total = r + g + b;
  if (total == 0) return "error";
  
  float rNorm = (r / total) * 100;
  float gNorm = (g / total) * 100;
  float bNorm = (b / total) * 100;
  
  int brightness = (r + g + b) / 3;
  
  Serial.print("Normalized - R:");
  Serial.print(rNorm);
  Serial.print("% G:");
  Serial.print(gNorm);
  Serial.print("% B:");
  Serial.print(bNorm);
  Serial.print("% Brightness:");
  Serial.println(brightness);
  
  // Black: basalt RGB(35, 43, 44) - very dark, balanced
  if (brightness < 150) {
    Serial.println("→ Detected: BLACK");
    return "black";
  }
  
  // Yellow: sulfur RGB(246, 172, 41) - high R, medium G, low B
  if (rNorm > 40 && gNorm > 25 && bNorm < 20) {
    Serial.println("→ Detected: YELLOW");
    return "yellow";
  }
  
  // White: chert RGB(244, 245, 230) - high brightness, balanced
  if (brightness > 200 && abs(rNorm - gNorm) < 5 && abs(rNorm - bNorm) < 10) {
    Serial.println("→ Detected: WHITE");
    return "white";
  }
  
  Serial.println("→ Detected: UNKNOWN");
  return "unknown";
}
// ================= Detect Rock Type =================
int detectRock(uint16_t r, uint16_t g, uint16_t b, String colorName) {
  // First: Try to match by color
  for (int i = 0; i < rockCount; i++) {
    if (colorName == "black" && rocks[i].name == "basalt") {
      Serial.println("✓ Matched by color: basalt");
      return i;
    }
    if (colorName == "yellow" && rocks[i].name == "sulfur") {
      Serial.println("✓ Matched by color: sulfur");
      return i;
    }
    if (colorName == "white" && rocks[i].name == "chert") {
      Serial.println("✓ Matched by color: chert");
      return i;
    }
  }
  
  // Second: Try to match by all parameters
  long bestScore = LONG_MAX;
  int bestIndex = -1;
  
  Serial.println("Matching by RGB + Brightness + Edges:");
  
  for (int i = 0; i < rockCount; i++) {
    long dR = abs(r - rocks[i].r);
    long dG = abs(g - rocks[i].g);
    long dB = abs(b - rocks[i].b);
    long dRGB = dR + dG + dB;
    
    long dBrightness = abs(camBrightness - rocks[i].brightness);
    long dEdges = abs(camEdges - rocks[i].edges) / 5000;
    
    long score = (dRGB * 3) + (dBrightness * 2) + dEdges;
    
    Serial.print("  ");
    Serial.print(rocks[i].name);
    Serial.print(": score=");
    Serial.println(score);
    
    if (score < bestScore) {
      bestScore = score;
      bestIndex = i;
    }
  }
  
  if (bestScore < 800 && bestIndex >= 0) {
    Serial.print("✓ Matched: ");
    Serial.println(rocks[bestIndex].name);
    return bestIndex;
  }
  
  Serial.println("✗ No match found");
  return -1;
}

// ================= Check if Data Changed =================
bool hasDataChanged(uint16_t r, uint16_t g, uint16_t b) {
  int rgbDiff = abs(r - prevR) + abs(g - prevG) + abs(b - prevB);
  int brightDiff = abs(camBrightness - prevBrightness);
  long edgesDiff = abs(camEdges - prevEdges);
  
  if (rgbDiff > 100  brightDiff > 30 edgesDiff > 10000) {
    prevR = r;
    prevG = g;
    prevB = b;
    prevBrightness = camBrightness;
    prevEdges = camEdges;
    return true;
  }
  
  return false;
}

// ================= SETUP =================
void setup() {
  Serial.begin(115200);
  delay(1000);
  Serial.println("\n=== Smart Rock Analyzer System ===");
  
  CamSerial.begin(115200, SERIAL_8N1, CAM_RX, CAM_TX);
  Wire.begin(I2C_SDA, I2C_SCL);
  
  lcd.init();
  lcd.backlight();
  lcd.clear();
  lcd.setCursor(0, 0);
  lcd.print("Smart Rock");
  lcd.setCursor(0, 1);
  lcd.print("Analyzer");
  
  Serial.println("LCD initialized");
  
  Serial.println("Initializing Color Sensor...");
  if (!tcs.begin()) {
    Serial.println("ERROR: Color Sensor not found!");
    lcd.clear();
    lcd.print("Sensor Error!");
    while (1) {
      delay(1000);
    }
  }
  Serial.println("✓ Color Sensor OK");
  
  tcs.setInterrupt(false);
  
  Serial.println("Initializing SPIFFS...");
  if (!SPIFFS.begin(true)) {
    Serial.println("ERROR: SPIFFS failed!");
    lcd.clear();
    lcd.print("SPIFFS Error");
    while (1);
  }
  Serial.println("✓ SPIFFS OK");
  
  loadRocks();
  
  // Show startup message for 5 seconds
  delay(5000);
  lcd.clear();
  
  Serial.println("System Ready!\n");
}

// ================= LOOP =================
void loop() {
  // Read camera data
  readCamera();
  
  // Check if camera data is available
  if (camBrightness < 0  camEdges < 0) {
    Serial.println("Waiting for camera data...");
    delay(1000);
    return;
  }
  
  // Get RGB reading
  uint16_t r, g, b, c;
  tcs.getRawData(&r, &g, &b, &c);
  
  // Debug output
  Serial.println("\n========================================");
  Serial.print("Raw RGB: R=");
  Serial.print(r);
  Serial.print(", G=");
  Serial.print(g);
  Serial.print(", B=");
  Serial.print(b);
  Serial.print(", Clear=");
  Serial.println(c);
  Serial.print("Camera: Brightness=");
  Serial.print(camBrightness);
  Serial.print(", Edges=");
  Serial.println(camEdges);
  
  // Check if sensor is working
  if (r == 0 && g == 0 && b == 0 && c == 0) {
    Serial.println("⚠️ ERROR: Sensor not reading!");
    Serial.println("Check wiring and try again.");
    lcd.clear();
    lcd.setCursor(0, 0);
    lcd.print("Sensor Error!");
    lcd.setCursor(0, 1);
    lcd.print("Check wiring");
    delay(3000);
    return;
  }
  
  // Only update if data changed
  if (!hasDataChanged(r, g, b)) {
    delay(500);
    return;
  }
  
  // Detect color and rock
  String colorName = detectColorName(r, g, b);
  int rockIndex = detectRock(r, g, b, colorName);
  
  // Display on LCD
  lcd.clear();
  
  if (rockIndex >= 0) {
    // Rock identified
    Serial.println("\n========== ROCK IDENTIFIED ==========");
    Serial.print("Name: ");
    Serial.println(rocks[rockIndex].name);
    Serial.print("Texture: ");
    Serial.println(rocks[rockIndex].texture);
    Serial.print("Color: ");
    Serial.println(colorName);
    Serial.println("=====================================\n");
    
    // Line 1: color, texture
    lcd.setCursor(0, 0);
    lcd.print(colorName);
    lcd.print(", ");
    lcd.print(rocks[rockIndex].texture);
    
    // Line 2: rock name
    lcd.setCursor(0, 1);
    lcd.print(rocks[rockIndex].name);
    
  } else {
    // Unknown rock
    Serial.println("\n========== UNKNOWN ROCK ==========");
    Serial.print("Color detected: ");
    Serial.println(colorName);
    Serial.println("==================================\n");
    
    // Line 1: color
    lcd.setCursor(0, 0);
    lcd.print(colorName);
    
    // Line 2: Unknown
    lcd.setCursor(0, 1);
    lcd.print("Unknown");
  }
  
  delay(500);
}