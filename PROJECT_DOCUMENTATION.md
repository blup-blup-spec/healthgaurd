# HealthGuard — Smart Arm Band Health Monitoring System
## Complete Project Documentation

---

## 1. Project Overview

### 1.1 What is HealthGuard?

HealthGuard is an **IoT-based wearable health monitoring system** consisting of:
- A **smart arm band** powered by the ESP32 microcontroller with sensors
- A **Flutter mobile app** for real-time health data visualization
- **Firebase cloud backend** for data sync, authentication, and storage

### 1.2 Problem Statement

Traditional health monitoring devices are expensive and don't provide real-time data access. Patients often need to visit healthcare facilities for basic vital monitoring. HealthGuard solves this by providing:
- **Continuous vital monitoring** (heart rate, SpO2, temperature, posture)
- **Health risk assessment** (hypertension, sleep apnea, stress, fall risk)
- **Emergency alerts** with automatic notifications
- **AI-powered health insights** via integrated chatbot
- **Remote monitoring** through cloud connectivity

### 1.3 System Architecture

```
┌─────────────────────┐     WiFi/HTTP       ┌──────────────────────┐
│    ESP32 Smart       │ ──────────────────▶ │   Flutter Mobile     │
│    Arm Band          │     (Local)         │   Application        │
│                      │                     │                      │
│  • MAX30102 (HR/SpO2)│                     │  • Dashboard         │
│  • DS18B20 (Temp)    │                     │  • Charts/Analysis   │
│  • MPU6050 (Motion)  │                     │  • AI Chat           │
│  • SSD1306 OLED      │                     │  • GPS Tracking      │
│  • Web Server        │                     │  • Emergency Alerts  │
└────────┬─────────────┘                     └──────────┬───────────┘
         │                                              │
         │  HTTPS/REST                    Firebase SDK  │
         │                                              │
         ▼                                              ▼
┌──────────────────────────────────────────────────────────────────┐
│                    Firebase Cloud Platform                       │
│                                                                  │
│  • Realtime Database (live sensor data sync)                     │
│  • Cloud Firestore (user profiles, emergency contacts)           │
│  • Firebase Auth (login, Google Sign-In)                         │
└──────────────────────────────────────────────────────────────────┘
```

---

## 2. Hardware Components

### 2.1 ESP32 Microcontroller

**Why ESP32?**
| Feature | ESP32 | Arduino Uno | Raspberry Pi Pico | NodeMCU (ESP8266) |
|---------|-------|-------------|-------------------|-------------------|
| WiFi | ✅ Built-in | ❌ Needs shield | ❌ No WiFi | ✅ Built-in |
| Bluetooth | ✅ BLE + Classic | ❌ | ❌ | ❌ |
| CPU Cores | 2 (240 MHz) | 1 (16 MHz) | 2 (133 MHz) | 1 (80 MHz) |
| RAM | 520 KB | 2 KB | 264 KB | 80 KB |
| Flash | 4 MB | 32 KB | 2 MB | 4 MB |
| ADC Pins | 18 | 6 | 3 | 1 |
| I2C | ✅ Multiple | ✅ One | ✅ Multiple | ✅ One |
| Price | ~₹400 | ~₹350 | ~₹350 | ~₹250 |

**Why not the alternatives?**
- **Arduino Uno**: Only 2 KB RAM — not enough for WiFi + Firebase + 3 sensors + OLED. No built-in WiFi.
- **NodeMCU (ESP8266)**: Only 1 ADC pin, less RAM, single core — can't run web server + sensors simultaneously without lag.
- **Raspberry Pi Pico**: No built-in WiFi (requires Pico W which costs more). Less community support for health sensors.
- **ESP32 wins** because: dual-core (sensor reading + WiFi don't block each other), built-in WiFi, adequate RAM/Flash, massive Arduino library support, low cost.

### 2.2 MAX30102 — Heart Rate & SpO2 Sensor

**What it does:** Uses red and infrared LEDs to detect blood volume changes through the skin (photoplethysmography — PPG). Measures:
- **Heart Rate (BPM)** — from pulse wave intervals
- **SpO2 (%)** — from ratio of red vs infrared light absorption

**Why MAX30102?**
| Sensor | Heart Rate | SpO2 | I2C | Accuracy | Price |
|--------|-----------|-------|-----|----------|-------|
| MAX30102 | ✅ | ✅ | ✅ | ±2 BPM | ~₹200 |
| MAX30100 | ✅ | ✅ | ✅ | ±3 BPM | ~₹150 |
| Pulse Sensor | ✅ | ❌ | ❌ (Analog) | ±5 BPM | ~₹100 |
| AD8232 (ECG) | ✅ | ❌ | ❌ (Analog) | ±1 BPM | ~₹300 |

**Why not the alternatives?**
- **MAX30100**: Older version, less accurate, harder to find genuine parts. MAX30102 is pin-compatible and better.
- **Pulse Sensor**: Analog output only (uses up the ADC), no SpO2 measurement, less accurate.
- **AD8232 (ECG)**: Measures actual ECG waveform (more accurate) but needs 3 electrode pads stuck to skin — not suitable for a wristband form factor. Also no SpO2.

**Library used:** `SparkFun MAX3010x` — most maintained and well-documented library for this sensor family.

### 2.3 DS18B20 — Temperature Sensor

**What it does:** Digital temperature sensor using 1-Wire protocol. Measures body temperature when placed near the skin.

**Why DS18B20?**
| Sensor | Protocol | Accuracy | Range | Waterproof | Price |
|--------|----------|----------|-------|------------|-------|
| DS18B20 | 1-Wire | ±0.5°C | -55 to 125°C | Available | ~₹60 |
| DHT11 | Custom | ±2°C | 0 to 50°C | ❌ | ~₹50 |
| DHT22 | Custom | ±0.5°C | -40 to 80°C | ❌ | ~₹120 |
| LM35 | Analog | ±0.5°C | -55 to 150°C | ❌ | ~₹40 |
| MLX90614 | I2C | ±0.5°C | -40 to 125°C | ❌ | ~₹400 |
| TMP117 | I2C | ±0.1°C | -55 to 150°C | ❌ | ~₹600 |

**Why not the alternatives?**
- **DHT11/22**: Measures humidity too (we don't need it), larger size, DHT11 is inaccurate (±2°C is medical-grade unusable).
- **LM35**: Analog output — would need ADC channel and adds noise. Digital is cleaner.
- **MLX90614**: Infrared (non-contact) — more expensive. Better for forehead thermometers but we need continuous skin-contact readings.
- **TMP117**: Most accurate but very expensive for this project.
- **DS18B20 wins** because: uses only 1 GPIO pin (1-Wire), tiny size, waterproof version exists (good for sweat), accurate enough for health monitoring, dirt cheap.

**Libraries used:**
- `OneWire` — handles 1-Wire communication protocol
- `DallasTemperature` — high-level API for DS18B20 family sensors

### 2.4 MPU6050 — Motion/Posture Sensor

**What it does:** 6-axis Inertial Measurement Unit (IMU) with:
- **3-axis accelerometer** — detects gravity direction, movement, falls
- **3-axis gyroscope** — detects rotation speed

Used for: **posture detection** (standing vs sleeping) and **fall detection**.

**Why MPU6050?**
| Sensor | Axes | Accel | Gyro | Magnetometer | DMP | Price |
|--------|------|-------|------|--------------|-----|-------|
| MPU6050 | 6 | ✅ | ✅ | ❌ | ✅ | ~₹80 |
| MPU9250 | 9 | ✅ | ✅ | ✅ | ✅ | ~₹250 |
| ADXL345 | 3 | ✅ | ❌ | ❌ | ❌ | ~₹70 |
| LSM6DS3 | 6 | ✅ | ✅ | ❌ | ❌ | ~₹200 |
| BNO055 | 9 | ✅ | ✅ | ✅ | ✅ | ~₹1500 |

**Why not the alternatives?**
- **ADXL345**: Accelerometer only — no gyroscope means no rotation detection, harder to distinguish fall from quick arm movement.
- **MPU9250**: Has magnetometer (compass) — unnecessary for posture/fall detection. More expensive, discontinued by InvenSense.
- **BNO055**: Best IMU available (has onboard sensor fusion) but ₹1500 is overkill for stand/sleep detection.
- **MPU6050 wins** because: I2C (same bus as MAX30102 and OLED), onboard Digital Motion Processor, massive library support, cheapest option with gyro+accel.

**Library used:** `MPU6050` by Electronic Cats — lightweight, stable I2C driver.

### 2.5 SSD1306 OLED Display (128×64)

**What it does:** Shows real-time vitals (HR, SpO2, temp), ECG waveform, posture status, and connection info on the wristband.

**Why SSD1306?**
| Display | Resolution | Protocol | Power | Visibility | Price |
|---------|-----------|----------|-------|------------|-------|
| SSD1306 OLED | 128×64 | I2C/SPI | ~20mA | Excellent (sunlight) | ~₹150 |
| LCD 16×2 | 16 chars × 2 rows | Parallel/I2C | ~40mA | Poor in sunlight | ~₹80 |
| Nokia 5110 | 84×48 | SPI | ~10mA | Good | ~₹100 |
| TFT ST7735 | 128×128 color | SPI | ~50mA | Good | ~₹250 |
| E-Paper | 200×200 | SPI | ~0 (static) | Perfect | ~₹500 |

**Why not the alternatives?**
- **LCD 16×2**: Can only show text — no ECG waveform, no custom graphics. Too large for wristband.
- **Nokia 5110**: Lower resolution (84×48), monochrome but LCD — not as sharp.
- **TFT Color**: Draws more power (bad for wearable battery life), needs SPI (more pins).
- **E-Paper**: Perfect contrast but very slow refresh (1-2 seconds) — can't show live ECG waveform.
- **SSD1306 wins** because: tiny 0.96" form factor (fits wristband), high contrast (each pixel is its own light), I2C (saves pins — shared bus with MPU6050 and MAX30102), low power for OLED.

**Libraries used:**
- `Adafruit_GFX` — graphics primitives (lines, text, pixels)
- `Adafruit_SSD1306` — SSD1306 driver using GFX base class

---

## 3. ESP32 Firmware Architecture

### 3.1 Communication Protocol: WiFi + HTTP

**Architecture chosen:** ESP32 runs a **web server** (HTTP on port 80) and pushes data to **Firebase RTDB via REST API**.

**Why WiFi + HTTP? (vs alternatives)**

| Method | Range | Speed | Power | Phone Support | Complexity |
|--------|-------|-------|-------|---------------|------------|
| WiFi + HTTP | 30-50m | Fast | High | Universal | Medium |
| BLE (Bluetooth Low Energy) | 10m | Slow | Very Low | Needs library | High |
| MQTT | Internet-wide | Fast | Medium | Needs broker | Medium |
| ESP-NOW | 200m | Fast | Low | ❌ ESP only | Low |
| LoRa | 10+ km | Very Slow | Low | ❌ Needs gateway | High |

**Why not BLE?**
- We **tried BLE** (NimBLE) but the ESP32's flash was too small for WiFi + BLE + Firebase + Sensors + OLED firmware. Size exceeded the 1.31 MB partition limit.
- BLE requires a Flutter library (`flutter_blue_plus`) that adds complexity and platform-specific issues.
- WiFi gives us **both** local access (web server for same-network devices) **and** cloud access (Firebase push).

**Why not MQTT?**
- MQTT requires a **separate broker server** (Mosquitto, HiveMQ, etc.). Firebase already acts as our real-time sync layer.
- MQTT is ideal for many-device IoT systems, but for a single wearable → single phone, it's unnecessary overhead.

**Why not ESP-NOW?**
- ESP-NOW only works between ESP32/ESP8266 devices. The phone can't receive ESP-NOW packets — we'd need a gateway device.

### 3.2 Web Server Endpoints

The ESP32 hosts 2 HTTP endpoints:

| Endpoint | Method | Response | Purpose |
|----------|--------|----------|---------|
| `/` | GET | HTML page | Full dashboard accessible from any browser |
| `/data` | GET | JSON | Raw sensor data for the Flutter app |

**Why a web server on the device?**
- **Direct connectivity**: When phone and ESP32 are on the same WiFi, data flows directly without internet — **zero latency**, works offline.
- **Browser access**: Anyone on the network can open the ESP32's IP in a browser to see live vitals — no app needed.
- **Debugging**: Easy to verify sensor output by opening `http://ESP32_IP/` in Chrome.

### 3.3 Firebase RTDB Push (Cloud Mode)

**How it works:**
1. ESP32 builds a JSON payload with all sensor data
2. Sends HTTP PUT to `https://healthguard-band-default-rtdb.firebaseio.com/devices/esp32.json`
3. Firebase RTDB stores the data
4. Flutter app listens via `onValue` stream — gets updates in real-time

**Push interval: 5 seconds**
- **Why not 1 second?** ESP32 is single-threaded for network operations. The HTTPS call to Firebase takes 1-3 seconds (SSL handshake + data transfer). During this time, the web server can't respond to the phone's HTTP requests → causes WiFi mode to show "Offline".
- **Why not 10 seconds?** Data would feel stale. 5 seconds is a good balance between freshness and not blocking the web server.

### 3.4 Fall Detection Algorithm

```
Phase 1: Free-fall detection (accel < 0.5g for 100-800ms)
    ↓
Phase 2: Impact detection (accel > 3.0g after free-fall)
    ↓
Phase 3: Ground check (lying down for 2+ seconds after impact)
    ↓
FALL CONFIRMED → Alert sent
```

**Why this 3-phase approach?**
- **Single-threshold detection** (just checking for high acceleration) gives false positives: clapping, tapping the device, jumping.
- The **free-fall → impact → lying** sequence is unique to actual falls and is the standard algorithm used in medical fall detection systems.

### 3.5 Health Risk Calculations

| Risk Factor | Calculation Basis | Why |
|------------|-------------------|-----|
| **Hypertension Risk** | Average HR (7-sample window) | Sustained high HR correlates with high blood pressure |
| **Sleep Apnea Risk** | SpO2 level + posture | Low SpO2 while lying down indicates breathing interruption |
| **Stress Level** | HR + SpO2 combination | High HR with normal SpO2 indicates sympathetic nervous system activation |
| **Fall Risk** | Historical fall count | Previous falls are the #1 predictor of future falls |

---

## 4. Flutter Mobile Application

### 4.1 Why Flutter?

| Framework | Language | Platform Support | Performance | Dev Speed | Size |
|-----------|----------|-----------------|-------------|-----------|------|
| **Flutter** | Dart | iOS + Android + Web | Near-native | Fast | ~15 MB |
| React Native | JavaScript | iOS + Android | Good | Fast | ~20 MB |
| Kotlin (Native Android) | Kotlin | Android only | Native | Slow | ~5 MB |
| Swift (Native iOS) | Swift | iOS only | Native | Slow | ~5 MB |
| Xamarin | C# | iOS + Android | Good | Medium | ~15 MB |

**Why Flutter over React Native?**
- **Performance**: Flutter compiles to native ARM code. React Native uses a JS bridge — slower for real-time sensor data display.
- **Firebase integration**: First-party FlutterFire plugins maintained by Google (same company). React Native relies on community packages.
- **UI consistency**: Flutter renders its own pixels — looks identical on all Android devices. React Native uses native UI components that can look different across devices.
- **Charts/animations**: `fl_chart` and Flutter's animation system are smoother than React Native alternatives.

**Why not native Android (Kotlin)?**
- This project targets only Android now, but Flutter allows easy iOS expansion later.
- Development speed: one codebase, hot reload, declarative UI.
- Rich widget library reduces custom code.

### 4.2 State Management: Provider

**Why Provider?**

| Approach | Complexity | Boilerplate | Reactivity | Learning Curve |
|----------|-----------|-------------|------------|----------------|
| **Provider** | Low | Low | ✅ `ChangeNotifier` | Easy |
| Riverpod | Medium | Medium | ✅ Better | Medium |
| BLoC | High | High | ✅ Streams | Hard |
| GetX | Low | Very Low | ✅ `.obs` | Easy (but opinionated) |
| setState | Very Low | None | Manual | Trivial |

**Why not the alternatives?**
- **setState**: Works for one screen, but we need sensor data shared across 5 tabs (Home, Analysis, AI, GPS, Settings). setState doesn't share state between widgets.
- **BLoC**: Overkill — requires Events, States, Blocs, Cubits. For a single data stream (sensor readings), Provider's `ChangeNotifier` is simpler and does exactly what we need.
- **Riverpod**: Better architecture than Provider but adds complexity. For this project size, Provider is sufficient.
- **GetX**: Too "magic" — auto-generates things that make debugging harder. Provider is explicit and predictable.

**How Provider is used in HealthGuard:**
```dart
// In main.dart — wraps entire app
ChangeNotifierProvider(
  create: (_) => Esp32Service(),
  child: MaterialApp(...)
)

// In any screen — reads data reactively
Consumer<Esp32Service>(
  builder: (context, esp, _) {
    return Text('BPM: ${esp.data.bpm}');
  }
)
```

`Esp32Service` extends `ChangeNotifier`. When sensor data arrives (via WiFi poll or Firebase stream), it calls `notifyListeners()`, and all UI widgets rebuild automatically.

### 4.3 Application Screens

#### Login Screen (`login_screen.dart`)
- **Email/Password login** via Firebase Auth
- **Google Sign-In** via `google_sign_in` package
- **Why Firebase Auth?** Free tier supports 10K monthly active users. Handles password hashing, email verification, and token management — we don't write any security code.

#### Dashboard Screen (`dashboard_screen.dart`)
5-tab bottom navigation:

| Tab | Purpose | Key Widget |
|-----|---------|------------|
| **Home** | Live vitals, ECG chart, health cards | `Consumer<Esp32Service>`, `fl_chart` |
| **Analysis** | Historical charts, trends | `LineChart` from `fl_chart` |
| **AI** | Health chatbot | `ChatScreen` |
| **GPS** | Location tracking | `LocationScreen` with `geolocator` |
| **Settings** | Profile, emergency contacts, logout | `ProfileScreen` |

#### Chat Screen (`chat_screen.dart`)
- Integrates with **Groq API** (LLaMA 3.3 70B model)
- Sends current sensor data as context so the AI can give health-specific advice

**Why Groq (LLaMA) instead of OpenAI GPT?**
| API | Model | Speed | Cost | Context |
|-----|-------|-------|------|---------|
| **Groq** | LLaMA 3.3 70B | ~500 tokens/sec | Free tier available | 128K tokens |
| OpenAI | GPT-4o | ~100 tokens/sec | $5-15/million tokens | 128K tokens |
| Gemini | Gemini Pro | ~200 tokens/sec | Free tier available | 1M tokens |
| Anthropic | Claude 3.5 | ~150 tokens/sec | $3-15/million tokens | 200K tokens |

- **Groq is the fastest** inference API available — responses feel instant.
- Free tier is generous enough for a prototype/educational project.
- LLaMA 3.3 70B is a strong open-source model — comparable to GPT-4 for health Q&A.

#### Location Screen (`location_screen.dart`)
- Uses phone's GPS via `geolocator` package
- Real-time tracking: latitude, longitude, speed, altitude, accuracy
- Distance calculation between trail points
- Location saved to Firestore under user's profile

**Why `geolocator` instead of `location` package?**
- `geolocator` is the most popular Flutter GPS package (4000+ pub.dev likes)
- Built-in distance calculation (`Geolocator.distanceBetween`)
- Better permission handling API
- Stream-based position updates with distance filter

#### Profile Screen (`profile_screen.dart`)
- Emergency contact management (phone + email)
- Age-based health standards adjustment
- Activity mode toggle (resting vs exercise)
- Logout functionality

### 4.4 Key Packages

| Package | Version | Purpose | Why This One |
|---------|---------|---------|-------------|
| `firebase_core` | ^3.12.1 | Firebase initialization | Required for all Firebase services |
| `firebase_auth` | ^5.5.1 | User authentication | Free, secure, handles tokens |
| `cloud_firestore` | ^5.6.5 | User data storage | Flexible NoSQL, real-time sync |
| `firebase_database` | ^11.3.4 | Sensor data sync | Real-time streams, low latency |
| `http` | ^1.3.0 | WiFi polling to ESP32 | Simplest HTTP client, no overhead |
| `fl_chart` | ^0.70.2 | Charts (ECG, history) | Beautiful, customizable, performant |
| `google_sign_in` | ^6.2.2 | Google OAuth login | Official Google package |
| `provider` | ^6.1.2 | State management | Simple, reactive, perfect for this scale |
| `url_launcher` | ^6.3.1 | Emergency calls/SMS | Opens phone dialer for SOS |
| `geolocator` | ^13.0.2 | GPS location tracking | Most popular, stream-based, distance calc |
| `shared_preferences` | ^2.3.4 | Local key-value storage | Stores user age, settings locally |
| `google_fonts` | ^6.2.1 | Inter font family | Clean, modern, medical-app feel |

---

## 5. Firebase Backend

### 5.1 Why Firebase? (vs Alternatives)

| Backend | Real-time DB | Auth | Free Tier | Flutter SDK | Hosting |
|---------|-------------|------|-----------|-------------|---------|
| **Firebase** | ✅ RTDB + Firestore | ✅ Built-in | Generous | Official | ✅ |
| Supabase | ✅ Postgres + Realtime | ✅ Built-in | Good | Community | ✅ |
| AWS IoT | ✅ IoT Core | Cognito | Complex | Community | ✅ |
| ThingSpeak | ✅ Channels | ❌ | Limited | ❌ | ❌ |
| Blynk | ✅ Virtual pins | OAuth | Limited | ❌ | ❌ |
| Custom (Node.js + MongoDB) | Manual | Manual | Self-hosted | Manual | Manual |

**Why not the alternatives?**
- **Supabase**: Good alternative but Flutter SDK is community-maintained. Firebase's Flutter SDK is maintained by Google — more stable, better documented.
- **AWS IoT**: Enterprise-grade but extremely complex setup. IAM policies, MQTT certificates, Lambda functions — overkill for a college project.
- **ThingSpeak**: Great for IoT data logging but no authentication system, no mobile SDK.
- **Blynk**: Proprietary, limited free tier, no custom UI — we can't design our own dashboard.
- **Custom backend**: Would need to build auth, real-time sync, hosting from scratch. Firebase gives all of this free with zero server management.

### 5.2 Firebase Services Used

#### Realtime Database (RTDB) — for Live Sensor Data
```
healthguard-band-default-rtdb/
  └── devices/
        └── esp32/
              ├── bpm: 78
              ├── spo2: 97
              ├── temp: 36.5
              ├── posture: "STAND"
              ├── fingerPresent: true
              ├── fallDetected: false
              ├── hyperStatus: "NORMAL (5%)"
              ├── apneaStatus: "LOW (5%)"
              ├── stressStatus: "NORMAL"
              ├── fallRiskStatus: "LOW"
              └── timestamp: 1708881234567
```

**Why RTDB instead of Firestore for sensor data?**
| Feature | RTDB | Firestore |
|---------|------|-----------|
| **Latency** | ~100ms | ~300ms |
| **Real-time listeners** | `onValue` — instant | `snapshots()` — slightly delayed |
| **Write speed** | Very fast | Fast |
| **Cost model** | Bandwidth-based | Read/write count |
| **Data structure** | JSON tree | Collections/Documents |

- RTDB is **faster for frequent small writes** (sensor data every 5 seconds).
- RTDB's `onValue` stream is more reliable for real-time monitoring.
- Firestore charges per read/write operation — with 12 writes/minute from ESP32, RTDB is cheaper.

#### Cloud Firestore — for User Data
```
users/
  └── {uid}/
        ├── emergencyPhone: "+91-9876543210"
        ├── emergencyEmail: "family@email.com"
        ├── age: 25
        └── lastLocation/
              ├── latitude: 20.2961
              ├── longitude: 85.8245
              ├── speed: 0.5
              ├── altitude: 45.0
              └── timestamp: ...
```

**Why Firestore for user data instead of RTDB?**
- Firestore has **better querying** (where clauses, indexes) — useful for finding users, filtering data.
- Firestore has **per-document security rules** — we can ensure users only read their own data: `allow read: if request.auth.uid == resource.data.uid`.
- User data is structured (collections → documents → fields) — Firestore's document model fits better than RTDB's flat JSON tree.

#### Firebase Authentication
Supports:
- **Email/Password** — traditional signup
- **Google Sign-In** — one-tap login

**Why Firebase Auth?**
- Handles **password hashing** (bcrypt), **email verification**, **password reset** — we write zero security code.
- **Free tier**: 10,000 monthly active users.
- Integrates with Firestore/RTDB security rules — `auth.uid` is automatically available.
- Manages **JWT tokens** — app stays logged in across sessions without us implementing token refresh.

### 5.3 Security Rules

**RTDB Rules:**
```json
{
  "rules": {
    "devices": {
      ".read": true,    // Anyone can read sensor data
      ".write": true    // ESP32 can write without auth
    },
    "users": {
      "$uid": {
        ".read": "auth != null && auth.uid == $uid",
        ".write": "auth != null && auth.uid == $uid"
      }
    }
  }
}
```

**Design decision:** `devices` is open read/write because:
1. The ESP32 uses REST API without Firebase Auth SDK (not available for Arduino) — it can't generate auth tokens. So `.write: true` is needed.
2. The Flutter app needs to read sensor data. Making `.read: true` avoids timing issues where the Firebase stream starts before auth completes.
3. Sensor data is not personal — it's the same for anyone looking at the arm band.

User data (`users/$uid`) is locked down — only the authenticated user can read/write their own profile and emergency contacts.

---

## 6. Communication Flow

### 6.1 WiFi Mode (Local/Direct)

```
Phone ──HTTP GET──▶ ESP32 Web Server (port 80)
         /data         │
Phone ◀──JSON────── Response: {bpm, spo2, temp, ...}
```

- **Polling interval**: Every 3 seconds
- **Timeout**: 5 seconds per request
- **Failure tolerance**: 5 consecutive failures before showing "Offline"
- **Requirement**: Phone and ESP32 must be on the **same WiFi network**

### 6.2 Firebase Cloud Mode (Remote)

```
ESP32 ──HTTPS PUT──▶ Firebase RTDB ◀──onValue stream── Phone
        (every 5s)      │                │
                    stores data      real-time push
```

- **Push interval**: Every 5 seconds (ESP32 → Firebase)
- **Receive**: Instant (Firebase → Phone via WebSocket)
- **Advantage**: Works from anywhere in the world — phone doesn't need same WiFi as ESP32
- **Auto-reconnect**: If stream drops, reconnects after 3 seconds

### 6.3 Why Two Modes?

| Scenario | Best Mode | Why |
|----------|----------|-----|
| At home, same WiFi | **WiFi** | Faster (no cloud round-trip), works without internet |
| Doctor checking remotely | **Cloud** | Phone and ESP32 on different networks |
| No internet available | **WiFi** | Still works locally |
| ESP32 at hospital, phone at home | **Cloud** | Physical distance doesn't matter |

Having both modes gives the user **maximum flexibility**.

---

## 7. Data Model

### 7.1 HealthData Class

```dart
class HealthData {
  final int bpm;           // Heart rate (0-220)
  final int spo2;          // Blood oxygen (0-100%)
  final double temp;       // Body temperature (°C)
  final String posture;    // "STAND" or "SLEEP"
  final bool fingerPresent;// Is finger on sensor?
  final bool fallDetected; // Fall in last 3 seconds?
  final String hyperStatus;   // Hypertension risk
  final String apneaStatus;   // Sleep apnea risk
  final String stressStatus;  // Stress level
  final String fallRiskStatus;// Fall risk assessment
}
```

### 7.2 HealthStandards — Age-Based Ranges

Different age groups have different "normal" ranges:

| Vital | Child (0-12) | Teen (13-17) | Adult (18-64) | Senior (65+) |
|-------|-------------|-------------|---------------|-------------|
| HR (bpm) | 70-120 | 60-100 | 60-100 | 60-100 |
| SpO2 (%) | ≥95 | ≥95 | ≥95 | ≥93 |
| Temp (°C) | 36.1-37.8 | 36.1-37.5 | 36.1-37.2 | 35.8-37.2 |

The dashboard uses these ranges to color-code values (green = normal, yellow = warning, red = danger).

---

## 8. Emergency Alert System

### How it works:
1. **Auto-detection**: Every time sensor data updates, the app checks if vitals are critical:
   - HR > 150 or HR < 40
   - SpO2 < 90%
   - Fall detected
2. **Alert dialog**: Shows immediately with an option to call emergency contact
3. **Emergency call**: Uses `url_launcher` to open phone dialer with the saved emergency number
4. **Cooldown**: Only one alert per 30 seconds to prevent spam

**Why `url_launcher` for emergency calls?**
- It's the standard Flutter way to open phone/SMS/email intents
- Works on all Android devices without special permissions
- Opens the native phone dialer — the user confirms the call (safer than auto-dialing)

---

## 9. Theme & Design

### 9.1 Dark Theme Choice

**Why dark theme?**
- **Medical apps convention**: Dark backgrounds reduce eye strain during prolonged monitoring (especially at night in hospitals)
- **OLED phones**: True blacks save battery on OLED screens
- **Contrast**: Green vitals on black background have excellent readability
- **Professional look**: Dark UI conveys seriousness appropriate for health monitoring

### 9.2 Color Palette

| Color | Hex | Usage |
|-------|-----|-------|
| Background | `#000000` | Scaffold background |
| Card | `#0A0A0A` | Card backgrounds |
| Primary | `#10B981` | Highlights, connected status, buttons |
| Success | `#34D399` | Normal vital ranges |
| Warning | `#FBBF24` | Elevated readings |
| Danger | `#EF4444` | Critical readings, fall alerts |
| Text | `#FFFFFF` | Primary text |
| Muted | `#A3A3A3` | Secondary text, labels |

### 9.3 Font: Inter (via Google Fonts)

**Why Inter?**
- Designed specifically for screens and UI
- Excellent readability at small sizes (important for stat cards)
- Clean, modern, medical-appropriate feel
- Free and open source via Google Fonts

---

## 10. GPS Tracking Feature

### 10.1 Package: `geolocator`

**Features used:**
- `getCurrentPosition()` — get initial location
- `getPositionStream()` — live tracking with distance filter
- `distanceBetween()` — calculate distance between two coordinates
- Permission handling — request location permission

**Distance filter: 5 meters**
- Only triggers update when user moves 5+ meters
- Prevents battery drain from constant GPS polling
- Smooth tracking without jitter from GPS noise

### 10.2 Data Stored in Firestore

Every location update saves to `users/{uid}/lastLocation`:
- Latitude, Longitude
- Speed (m/s → converted to km/h in UI)
- Altitude
- Server timestamp

**Why store location?** Enables remote tracking — a caregiver can check where the patient is from their own device (future feature).

---

## 11. File Structure

```
healthguard/
├── android/
│   └── app/
│       ├── google-services.json    # Firebase Android config
│       └── src/main/
│           └── AndroidManifest.xml # Permissions
│
├── esp32_firmware/
│   └── smart_armband_firebase.ino  # ESP32 firmware (538 lines)
│
├── lib/
│   ├── main.dart                   # App entry point, Firebase init
│   ├── firebase_options.dart       # Firebase config (auto-generated + databaseURL)
│   │
│   ├── models/
│   │   ├── health_data.dart        # HealthData model class
│   │   └── health_standards.dart   # Age-based vital ranges
│   │
│   ├── screens/
│   │   ├── login_screen.dart       # Email/Google login
│   │   ├── signup_screen.dart      # New user registration
│   │   ├── dashboard_screen.dart   # Main app (5 tabs)
│   │   ├── chat_screen.dart        # AI health chatbot
│   │   ├── location_screen.dart    # GPS tracking
│   │   └── profile_screen.dart     # Settings & emergency contacts
│   │
│   ├── services/
│   │   ├── esp32_service.dart      # WiFi/Cloud connection manager
│   │   ├── auth_service.dart       # Firebase Auth wrapper
│   │   ├── firestore_service.dart  # Firestore CRUD operations
│   │   └── gemini_service.dart     # Groq AI API integration
│   │
│   └── theme/
│       └── app_theme.dart          # Dark theme, colors, typography
│
├── database.rules.json             # Firebase RTDB security rules
├── firestore.rules                 # Firestore security rules
├── firebase.json                   # Firebase CLI config
└── pubspec.yaml                    # Dependencies
```

---

## 12. Build & Deployment

### 12.1 ESP32 Firmware Upload
1. Open `smart_armband_firebase.ino` in Arduino IDE
2. Select Board: **ESP32 Dev Module**
3. Select Port: COM port of ESP32
4. Click Upload
5. Open Serial Monitor at 115200 baud to verify

### 12.2 Flutter APK Build
```bash
flutter clean
flutter pub get
flutter build apk --debug
```
Output: `build/app/outputs/flutter-apk/app-debug.apk`

### 12.3 Firebase Rules Deployment
```bash
firebase deploy --only database    # RTDB rules
firebase deploy --only firestore   # Firestore rules
```

---

## 13. Known Limitations & Future Improvements

| Current Limitation | Possible Improvement |
|-------------------|---------------------|
| ESP32 uses estimated SpO2 (not clinical-grade) | Use medical-certified MAX30102 configuration |
| No historical data storage | Store hourly/daily averages in Firestore |
| GPS map is placeholder (grid) | Integrate Google Maps SDK (`google_maps_flutter`) |
| Single device support | Add device ID system for multi-user |
| WiFi credentials hardcoded | Add WiFi manager for runtime configuration |
| No notification system | Add Firebase Cloud Messaging (FCM) for push notifications |
| AI uses external API (Groq) | On-device ML with TensorFlow Lite for offline AI |
| No data encryption | Add end-to-end encryption for sensitive health data |

---

## 14. References

- ESP32 Documentation: https://docs.espressif.com/projects/esp-idf/en/latest/esp32/
- MAX30102 Datasheet: https://datasheets.maximintegrated.com/en/ds/MAX30102.pdf
- Flutter Documentation: https://docs.flutter.dev/
- Firebase Documentation: https://firebase.google.com/docs
- MPU6050 Datasheet: https://invensense.tdk.com/products/motion-tracking/6-axis/mpu-6050/
- DS18B20 Datasheet: https://www.analog.com/media/en/technical-documentation/data-sheets/ds18b20.pdf
- Geolocator Package: https://pub.dev/packages/geolocator
- Fall Detection Algorithm: WHO Guidelines on Fall Prevention (2007)

---

*This documentation was generated for the HealthGuard Smart Arm Band project. Last updated: February 2026.*
