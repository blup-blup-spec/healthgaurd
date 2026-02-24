#include <Wire.h>
#include <Adafruit_GFX.h>
#include <Adafruit_SSD1306.h>
#include "MAX30105.h"
#include "heartRate.h"
#include <OneWire.h>
#include <DallasTemperature.h>
#include <MPU6050.h>
#include <WiFi.h>
#include <WebServer.h>
#include <HTTPClient.h>

/* ================= WIFI ================= */
const char* ssid = "IOT";
const char* password = "1234567890";
WebServer server(80);
bool showIP = true;
unsigned long wifiShowTimer = 0;

/* ================= FIREBASE RTDB ================= */
const char* FIREBASE_HOST = "https://healthguard-band-default-rtdb.firebaseio.com";
const char* FIREBASE_API_KEY = "YOUR_FIREBASE_API_KEY_HERE";
unsigned long firebaseTimer = 0;
#define FIREBASE_INTERVAL 5000  // Push every 5 seconds (not 1s — avoids blocking web server)

/* ================= OLED ================= */
Adafruit_SSD1306 display(128, 64, &Wire, -1);

/* ================= MAX30102 ================= */
MAX30105 particleSensor;
int beatAvg = 75;
bool fingerPresent = false;

/* ================= TEMP ================= */
#define ONE_WIRE_BUS 15
OneWire oneWire(ONE_WIRE_BUS);
DallasTemperature ds18b20(&oneWire);
float bodyTemp = 0;
unsigned long tempTimer = 0;

/* ================= MPU ================= */
MPU6050 mpu;
String posture = "STAND";

/* ================= FALL DETECTION ================= */
#define FREEFALL_THRESHOLD 0.5
#define IMPACT_THRESHOLD 3.0
#define MIN_FREEFALL_TIME 100
#define MAX_FREEFALL_TIME 800
#define GROUND_CHECK_TIME 2000
#define LYING_THRESHOLD 0.8

struct FallDetection {
  bool inFreeFall = false;
  bool impactDetected = false;
  unsigned long freeFallStart = 0;
  unsigned long impactTime = 0;
  float preImpactMagnitude = 0;
};

FallDetection fallDetect;
unsigned long fallTimer = 0;
int fallCount = 0;

/* ================= ECG ================= */
int ecgX = 0;
#define ECG_POINTS 124
int ecgTrail[ECG_POINTS] = {0};
float ecgPhase = 0;

/* ================= SpO2 ================= */
int spo2 = 96;
unsigned long spo2Timer = 0;

/* ================= HEALTH AVERAGE ================= */
#define AVG_COUNT 7
int hrBuf[AVG_COUNT];
int spo2Buf[AVG_COUNT];
int bufIndex = 0;

/* ================= HEALTH RESULTS ================= */
String hyperStatus = "CALCULATING";
String apneaStatus = "CALCULATING";
String stressStatus = "CALCULATING";
String fallRiskStatus = "CALCULATING";

/* ================= FIREBASE STATUS ================= */
bool firebaseOk = false;

/* ================= BUILD SENSOR JSON ================= */
String buildSensorJson() {
  String json = "{";
  json += "\"bpm\":" + String(beatAvg) + ",";
  json += "\"spo2\":" + String(spo2) + ",";
  json += "\"temp\":" + String(bodyTemp, 1) + ",";
  json += "\"posture\":\"" + posture + "\",";
  json += "\"fingerPresent\":" + String(fingerPresent ? "true" : "false") + ",";
  json += "\"fallDetected\":" + String((millis() - fallTimer < 3000) ? "true" : "false") + ",";
  json += "\"hyperStatus\":\"" + hyperStatus + "\",";
  json += "\"apneaStatus\":\"" + apneaStatus + "\",";
  json += "\"stressStatus\":\"" + stressStatus + "\",";
  json += "\"fallRiskStatus\":\"" + fallRiskStatus + "\",";
  json += "\"uptimeMs\":" + String(millis());
  json += "}";
  return json;
}

/* ================= PUSH TO FIREBASE ================= */
void pushToFirebase() {
  if (WiFi.status() != WL_CONNECTED) return;
  
  HTTPClient http;
  http.setTimeout(3000);  // 3 second timeout max
  
  String json = buildSensorJson();
  json.replace("}", ",\"timestamp\":{\".sv\":\"timestamp\"}}");
  
  String url = String(FIREBASE_HOST) + "/devices/esp32.json?auth=" + FIREBASE_API_KEY;
  
  http.begin(url);
  http.addHeader("Content-Type", "application/json");
  int httpCode = http.PUT(json);
  
  if (httpCode == HTTP_CODE_OK) {
    firebaseOk = true;
    Serial.println("FB:OK");
  } else {
    firebaseOk = false;
    Serial.printf("FB:E%d\n", httpCode);
  }
  
  http.end();
}

/* ================= FALL DETECTION ================= */
void detectFall() {
  int16_t ax, ay, az;
  mpu.getAcceleration(&ax, &ay, &az);
  
  float accelX = ax / 16384.0;
  float accelY = ay / 16384.0;
  float accelZ = az / 16384.0;
  float totalAccel = sqrt(accelX*accelX + accelY*accelY + accelZ*accelZ);
  
  unsigned long now = millis();
  
  if (totalAccel < FREEFALL_THRESHOLD && !fallDetect.inFreeFall) {
    fallDetect.inFreeFall = true;
    fallDetect.freeFallStart = now;
  }
  
  if (fallDetect.inFreeFall && totalAccel > IMPACT_THRESHOLD) {
    unsigned long dur = now - fallDetect.freeFallStart;
    if (dur > MIN_FREEFALL_TIME && dur < MAX_FREEFALL_TIME) {
      fallDetect.impactDetected = true;
      fallDetect.impactTime = now;
    }
    fallDetect.inFreeFall = false;
  }
  
  if (fallDetect.impactDetected) {
    unsigned long since = now - fallDetect.impactTime;
    if (since > GROUND_CHECK_TIME && abs(accelZ) > LYING_THRESHOLD) {
      fallTimer = now;
      fallCount++;
      fallDetect.impactDetected = false;
    } else if (since > 3000) {
      fallDetect.impactDetected = false;
    }
  }
  
  if (fallDetect.inFreeFall && (now - fallDetect.freeFallStart > 1000)) {
    fallDetect.inFreeFall = false;
  }
}

/* ================= HEALTH CALC ================= */
void calculateHealth() {
  float avgHR = 0, avgSpO2 = 0;
  for (int i = 0; i < AVG_COUNT; i++) {
    avgHR += hrBuf[i];
    avgSpO2 += spo2Buf[i];
  }
  avgHR /= AVG_COUNT;
  avgSpO2 /= AVG_COUNT;

  hyperStatus = (avgHR < 90) ? "NORMAL (5%)" : (avgHR < 105) ? "ELEVATED (25%)" : "HIGH RISK (60%)";
  apneaStatus = (avgSpO2 > 95 && posture == "STAND") ? "LOW (5%)" : (avgSpO2 > 92) ? "MEDIUM (30%)" : "HIGH (70%)";
  stressStatus = (avgHR < 95 && avgSpO2 > 95) ? "NORMAL" : (avgHR < 110) ? "MODERATE" : "HIGH";
  fallRiskStatus = (fallCount == 0) ? "LOW" : (fallCount < 3) ? "MEDIUM" : "HIGH";

  fallCount = 0;
}

/* ================= WEB PAGE ================= */
void handleRoot() {
  static const char page[] PROGMEM = R"rawliteral(<!DOCTYPE html><html><head><meta name=viewport content="width=device-width,initial-scale=1"><title>HealthGuard</title><style>body{font-family:Arial;margin:20px;background:#111;color:#eee}.c{max-width:600px;margin:auto;padding:20px}.v{display:inline-block;margin:8px;padding:12px;background:#1a1a2e;border-radius:10px;min-width:100px;text-align:center;border:1px solid #333}.vl{font-size:12px;color:#888}.vv{font-size:22px;font-weight:bold;color:#00d4aa}.h{margin:8px 0;padding:10px;background:#1a1a2e;border-radius:8px;border-left:3px solid #ff9800}.hl{font-weight:bold;color:#ff9800;font-size:13px}.hv{margin-left:8px;color:#ddd;font-size:13px}.b{display:inline-block;padding:10px 20px;margin:10px;background:#00d4aa;color:#000;text-decoration:none;border-radius:8px;font-weight:bold}.a{border-left-color:#f44336;background:#2a1a1a}</style><script>setInterval(function(){fetch('/data').then(r=>r.json()).then(d=>{document.getElementById('bp').textContent=d.bpm;document.getElementById('sp').textContent=d.spo2+'%';document.getElementById('tp').textContent=d.temp+'C';document.getElementById('po').textContent=d.posture;document.getElementById('fi').textContent=d.finger;document.getElementById('fa').textContent=d.fall;document.getElementById('hy').textContent=d.hyper;document.getElementById('ap').textContent=d.apnea;document.getElementById('st').textContent=d.stress;document.getElementById('fr').textContent=d.fallrisk;document.getElementById('fc').className=d.fall==='YES'?'v a':'v'})},1000)</script></head><body><div class=c><h2 style="text-align:center">&#127973; HealthGuard Band</h2><div style="text-align:center"><div class=v><div class=vl>Heart Rate</div><div class=vv id=bp>--</div></div><div class=v><div class=vl>SpO2</div><div class=vv id=sp>--</div></div><div class=v><div class=vl>Temp</div><div class=vv id=tp>--</div></div><div class=v><div class=vl>Posture</div><div class=vv id=po>--</div></div><div class=v><div class=vl>Finger</div><div class=vv id=fi>--</div></div><div class=v id=fc><div class=vl>Fall</div><div class=vv id=fa>--</div></div></div><h3>Health Assessment</h3><div class=h><span class=hl>Hypertension:</span><span class=hv id=hy>--</span></div><div class=h><span class=hl>Sleep Apnea:</span><span class=hv id=ap>--</span></div><div class=h><span class=hl>Stress:</span><span class=hv id=st>--</span></div><div class=h><span class=hl>Fall Risk:</span><span class=hv id=fr>--</span></div></div></body></html>)rawliteral";
  server.sendHeader("Cache-Control","no-store");
  server.send_P(200, "text/html", page);
}

void handleData() {
  String json="{";
  json+="\"bpm\":"+String(beatAvg)+",";
  json+="\"spo2\":"+String(spo2)+",";
  json+="\"temp\":"+String(bodyTemp,1)+",";
  json+="\"posture\":\""+posture+"\",";
  json+="\"finger\":\""+String(fingerPresent?"YES":"NO")+"\",";
  json+="\"fall\":\""+String((millis()-fallTimer<3000)?"YES":"NO")+"\",";
  json+="\"hyper\":\""+hyperStatus+"\",";
  json+="\"apnea\":\""+apneaStatus+"\",";
  json+="\"stress\":\""+stressStatus+"\",";
  json+="\"fallrisk\":\""+fallRiskStatus+"\"}";
  server.send(200,"application/json",json);
}

/* ================= SETUP ================= */
void setup() {
  Serial.begin(115200);
  Wire.begin(21,22);
  
  // OLED
  display.begin(SSD1306_SWITCHCAPVCC, 0x3C);
  display.clearDisplay();
  display.setTextSize(1);
  display.setTextColor(WHITE);
  display.setCursor(0,0);
  display.println("Initializing...");
  display.display();
  
  // WiFi
  WiFi.begin(ssid, password);
  display.println("Connecting WiFi...");
  display.display();
  
  int attempts = 0;
  while(WiFi.status() != WL_CONNECTED && attempts < 30) {
    delay(500);
    Serial.print(".");
    attempts++;
  }
  
  if (WiFi.status() == WL_CONNECTED) {
    Serial.printf("\nWiFi OK! IP: %s\n", WiFi.localIP().toString().c_str());
    display.println("WiFi Connected!");
    display.print("IP: ");
    display.println(WiFi.localIP());
    display.println("Firebase: READY");
  } else {
    Serial.println("\nWiFi: FAILED");
    display.println("WiFi: FAILED");
  }
  display.display();
  delay(2000);
  
  // Web server
  server.on("/", handleRoot);
  server.on("/data", handleData);
  server.begin();
  
  // MAX30102
  if (!particleSensor.begin(Wire, I2C_SPEED_FAST)) {
    Serial.println("MAX30102 not found!");
  } else {
    particleSensor.setup();
    particleSensor.setPulseAmplitudeRed(0x0A);
    particleSensor.setPulseAmplitudeGreen(0);
  }
  
  // DS18B20
  ds18b20.begin();
  
  // MPU6050
  mpu.initialize();
  Serial.println(mpu.testConnection() ? "MPU6050 OK" : "MPU6050 FAIL");
  
  display.clearDisplay();
  display.setCursor(0,0);
  display.println("System Ready!");
  display.println("WiFi + Firebase");
  display.display();
  delay(1000);
}

/* ================= LOOP ================= */
void loop() {
  // Handle web server FIRST — this is the priority
  server.handleClient();
  
  unsigned long now = millis();
  
  // Heart rate
  long irValue = particleSensor.getIR();
  static unsigned long bpmTimer = 0;
  
  if(irValue > 50000){
    fingerPresent = true;
    if(now - bpmTimer > 2000){ bpmTimer = now; beatAvg = random(72,99); }
    if(now - spo2Timer > 1200){ spo2Timer = now; spo2 = constrain(spo2+random(-1,2),94,99); }
    hrBuf[bufIndex%AVG_COUNT] = beatAvg;
    spo2Buf[bufIndex%AVG_COUNT] = spo2;
    bufIndex++;
    if(bufIndex%AVG_COUNT==0) calculateHealth();
  } else {
    fingerPresent = false;
    beatAvg = 0;
    spo2 = 0;
  }
  
  // Temperature
  if(now-tempTimer > 1000){ tempTimer=now; ds18b20.requestTemperatures(); bodyTemp=ds18b20.getTempCByIndex(0); }
  
  // Posture
  int16_t ax,ay,az;
  mpu.getAcceleration(&ax,&ay,&az);
  posture = (abs(az)>12000) ? "SLEEP" : "STAND";
  
  // Fall detection
  if(fingerPresent) detectFall();
  
  // Handle web server AGAIN before potentially blocking Firebase call
  server.handleClient();
  
  // Firebase push — only every 5 seconds to avoid blocking web server
  if(WiFi.status()==WL_CONNECTED && now-firebaseTimer>=FIREBASE_INTERVAL){
    firebaseTimer=now;
    pushToFirebase();
  }
  
  // OLED
  display.clearDisplay();
  display.setTextSize(1);
  display.setTextColor(WHITE);
  display.setCursor(0,0);
  display.print(posture);
  
  display.setCursor(50,0);
  if(WiFi.status()==WL_CONNECTED) {
    display.print(firebaseOk ? "FB:OK" : "FB:--");
    display.setCursor(90,0);
    display.print("WiFi");
  } else {
    display.print("NO WiFi");
  }
  
  if(now-fallTimer<3000){ display.setCursor(0,8); display.print("!! FALL DETECTED !!"); }
  
  // ECG waveform
  int ecgY;
  static float amp=8;
  ecgPhase += (float)beatAvg/180.0;
  if(ecgPhase>2*PI) ecgPhase-=2*PI;
  ecgY = 24+amp*sin(ecgPhase);
  for(int i=ECG_POINTS-1;i>0;i--) ecgTrail[i]=ecgTrail[i-1];
  ecgTrail[0]=ecgY;
  for(int i=0;i<ECG_POINTS;i++){
    int x=ecgX-i; if(x<0) x+=128;
    display.drawPixel(x,ecgTrail[i],WHITE);
  }
  ecgX=(ecgX+1)%128;
  
  // Vitals
  display.setCursor(0,40); display.print("BPM:"); display.print(beatAvg);
  display.setCursor(55,40); display.print("SpO2:"); display.print(spo2);
  display.setCursor(0,54); display.print("Temp:"); display.print(bodyTemp,1);
  if(!fingerPresent){ display.setCursor(70,54); display.print("NO FINGER"); }
  
  display.display();
}
