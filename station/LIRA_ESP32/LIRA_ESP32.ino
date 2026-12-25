/*
  LIRA – ESP32-S3 station controller
  ==================================
  The ESP sits in the middle:

     LIRA app (laptop browser)  <── Wi-Fi / WebSocket :81 ──>  ESP32-S3
                                                            │          │
                                          UART1 (9600) ─────┘          └───── UART2 (115200)
                                          Arduino #1: platform              Arduino #2: motor
                                          sends  L:<%>,R:<%>,T:<kg>         sends  A:<deg>,R:<reps>,S:<state>
                                          gets   t  (tare)                  gets   S,<min>,<max>,<reps>,<speed> | X | E | K

  Board settings (Arduino IDE):  ESP32S3 Dev Module, USB CDC On Boot: Enabled
  Library:                       "WebSockets" by Markus Sattler (Library Manager)

  Wiring (both Arduinos run on 5 V, the ESP on 3.3 V):
    Platform Uno TX (D1) ──[1k]──┬── ESP GPIO16 (RX1)      ESP GPIO17 (TX1) ── Platform Uno RX (D0)
                                 [2k]
                                 GND
    Motor Uno    TX (D1) ──[1k]──┬── ESP GPIO4  (RX2)      ESP GPIO5  (TX2) ── Motor Uno RX (D0)
                                 [2k]
                                 GND
    All GNDs connected together.
    (Unplug the D0 wire of an Uno while uploading to it — D0/D1 are shared with USB.)

  Safety on this side:
    - If the app disconnects, or sends nothing for 3 s while the motor runs → motor STOP.
    - The ESP sends a keep-alive 'K' to the motor Uno every 300 ms while running;
      the Uno stops on its own if the keep-alive stops (ESP crash, cable off).
    - The hardware E-stop button on the chair is the real safety: it must work
      even if this code does not.
*/

#include <WiFi.h>
#include <WebServer.h>
#include <WebSocketsServer.h>
#include <ESPmDNS.h>

// ---------------------------------------------------------------- settings
// true  = test at home with the ESP alone: it makes up platform readings and moves a
//         pretend motor, so the app works end to end over the real Wi-Fi.
//         Press the BOOT button to step on / off the pretend platform.
// false = real station with both Arduinos connected.
const bool SIMULATE = true;

const char* WIFI_SSID     = "GP";          // same Wi-Fi as the laptop
const char* WIFI_PASSWORD = "123456789";
const char* MDNS_NAME     = "lira";        // → lira.local
const char* FALLBACK_AP   = "LIRA-Control";
const char* FALLBACK_PASS = "12345678";

const int PLATFORM_RX = 16, PLATFORM_TX = 17;
const int MOTOR_RX    = 4,  MOTOR_TX    = 5;
const long PLATFORM_BAUD = 9600;
const long MOTOR_BAUD    = 115200;

const unsigned long TELEMETRY_MS   = 100;   // 10 Hz to the app
const unsigned long APP_TIMEOUT_MS = 3000;  // no message from the app → stop motor
const unsigned long KEEPALIVE_MS   = 300;   // to the motor Uno
const unsigned long PLATFORM_STALE_MS = 2000;
const unsigned long MOTOR_STALE_MS    = 2000;

// ---------------------------------------------------------------- state
WebServer http(80);
WebSocketsServer ws(81);

HardwareSerial PlatformSerial(1);
HardwareSerial MotorSerial(2);

float leftPct = 50, rightPct = 50, totalKg = 0;
bool  hasTotal = false;
unsigned long lastPlatformMs = 0;

float kneeAngle = 0;
int   motorReps = 0;
String motorState = "idle";     // idle | assisting | holding | estopped
unsigned long lastMotorMs = 0;

bool  motorRunning = false;     // what we asked the motor to do
float targetMax = 0;
unsigned long lastAppMsgMs = 0;
unsigned long startCmdMs = 0;     // the motor may still say "idle" right after a start
unsigned long lastKeepAliveMs = 0;
unsigned long lastTelemetryMs = 0;
int   clientsConnected = 0;

String platformLine, motorLine;

// ---------------------------------------------------------------- helpers
// Reads a number after "key": in a small JSON text. Good enough for our own messages.
bool jsonNumber(const String& json, const char* key, float& out) {
  String k = String("\"") + key + "\"";
  int i = json.indexOf(k);
  if (i < 0) return false;
  i = json.indexOf(':', i + k.length());
  if (i < 0) return false;
  i++;
  while (i < (int)json.length() && json[i] == ' ') i++;
  out = json.substring(i).toFloat();
  return true;
}

String jsonString(const String& json, const char* key) {
  String k = String("\"") + key + "\"";
  int i = json.indexOf(k);
  if (i < 0) return "";
  i = json.indexOf(':', i + k.length());
  if (i < 0) return "";
  int a = json.indexOf('"', i + 1);
  int b = json.indexOf('"', a + 1);
  if (a < 0 || b < 0) return "";
  return json.substring(a + 1, b);
}

// ---------------------------------------------------------------- simulation (SIMULATE = true)
void parsePlatformLine(const String& line);
void parseMotorLine(const String& line);

const int BOOT_PIN = 0;
bool  simOnPlatform = true;
float simDrift = 0;
enum SimState { SIM_IDLE, SIM_UP, SIM_DOWN, SIM_HOLD_TOP, SIM_HOLD_BOTTOM, SIM_ESTOP };
SimState simState = SIM_IDLE;
float simAngle = 10, simMin = 10, simMax = 60, simSpeed = 8;
int   simReps = 0, simTarget = 10;
bool  simWasTop = false;
unsigned long simHoldMs = 0, simLastK = 0, simLastStep = 0, simLastReport = 0, simLastPlatform = 0;
bool  simLastButton = HIGH;

void simCommand(const String& line) {
  char c = line.length() ? line[0] : ' ';
  if (c == 'K') simLastK = millis();
  else if (c == 'E') simState = SIM_ESTOP;
  else if (c == 'X') simState = SIM_IDLE;
  else if (c == 'S') {
    // S,<min>,<max>,<reps>,<speed>
    float v[4];
    int from = 0;
    for (int i = 0; i < 4; i++) {
      from = line.indexOf(',', from) + 1;
      v[i] = line.substring(from).toFloat();
    }
    simMin = v[0]; simMax = v[1]; simTarget = (int)v[2]; simSpeed = v[3];
    simReps = 0;
    simWasTop = false;
    simLastK = millis();
    simState = simAngle > simMin + 1 ? SIM_DOWN : SIM_UP;
  }
}

void simLoop() {
  unsigned long now = millis();

  // BOOT button: step on / off the platform
  bool b = digitalRead(BOOT_PIN);
  if (b == LOW && simLastButton == HIGH) {
    simOnPlatform = !simOnPlatform;
    Serial.println(simOnPlatform ? "[sim] patient on the platform" : "[sim] platform empty");
  }
  simLastButton = b;

  // platform, 10 Hz: about 45 % on the left, small sway
  if (now - simLastPlatform >= 100) {
    simLastPlatform = now;
    simDrift = constrain(simDrift + random(-30, 31) / 100.0, -2.0, 2.0);
    float l = 45 + simDrift;
    String line = simOnPlatform ? "L:" + String(l, 1) + ",R:" + String(100 - l, 1) + ",T:72.0"
                                : String("L:50.0,R:50.0,T:0.3");
    parsePlatformLine(line);
  }

  // motor, 50 Hz
  if (now - simLastStep >= 20) {
    float dt = (now - simLastStep) / 1000.0;
    simLastStep = now;
    bool running = simState != SIM_IDLE && simState != SIM_ESTOP;
    if (running && now - simLastK > 1500) {
      simState = SIM_IDLE;
      Serial.println("[sim] keep-alive lost, motor stopped");
    }
    switch (simState) {
      case SIM_UP:
        simAngle += simSpeed * dt;
        if (simAngle >= simMax) { simAngle = simMax; simState = SIM_HOLD_TOP; simHoldMs = now; simWasTop = true; }
        break;
      case SIM_DOWN:
        simAngle -= simSpeed * dt;
        if (simAngle <= simMin) {
          simAngle = simMin; simState = SIM_HOLD_BOTTOM; simHoldMs = now;
          if (simWasTop) { simReps++; simWasTop = false; }
        }
        break;
      case SIM_HOLD_TOP:
        if (now - simHoldMs > 500) simState = SIM_DOWN;
        break;
      case SIM_HOLD_BOTTOM:
        if (now - simHoldMs > 500) simState = simReps >= simTarget ? SIM_IDLE : SIM_UP;
        break;
      default:
        break;
    }
  }

  if (now - simLastReport >= 100) {
    simLastReport = now;
    const char* st = simState == SIM_ESTOP ? "estopped"
                   : simState == SIM_IDLE ? "idle"
                   : (simState == SIM_HOLD_TOP || simState == SIM_HOLD_BOTTOM) ? "holding" : "assisting";
    parseMotorLine("A:" + String(simAngle + random(-3, 4) / 10.0, 1) + ",R:" + String(simReps) + ",S:" + st);
  }
}

void motorSend(const String& line) {
  if (SIMULATE) {
    simCommand(line);
    Serial.print("→ motor (sim): ");
    Serial.println(line);
    return;
  }
  MotorSerial.print(line);
  MotorSerial.print('\n');
  Serial.print("→ motor: ");
  Serial.println(line);
}

void stopMotor(const char* why) {
  if (motorRunning) {
    Serial.print("Motor stop: ");
    Serial.println(why);
  }
  motorRunning = false;
  motorSend("X");
}

void estopMotor(const char* why) {
  Serial.print("E-STOP: ");
  Serial.println(why);
  motorRunning = false;
  for (int i = 0; i < 3; i++) motorSend("E");   // send it a few times, it must arrive
  motorState = "estopped";
}

// ---------------------------------------------------------------- serial input
// Platform: "L:47.5,R:52.5,T:71.8"   (L/R in %, T total kg; T optional)
void parsePlatformLine(const String& line) {
  int l = line.indexOf("L:"), r = line.indexOf("R:"), t = line.indexOf("T:");
  if (l < 0 || r < 0) return;
  leftPct  = line.substring(l + 2).toFloat();
  rightPct = line.substring(r + 2).toFloat();
  if (t >= 0) {
    totalKg = line.substring(t + 2).toFloat();
    hasTotal = true;
  }
  lastPlatformMs = millis();
}

// Motor: "A:35.2,R:3,S:assisting"
void parseMotorLine(const String& line) {
  int a = line.indexOf("A:"), r = line.indexOf("R:"), s = line.indexOf("S:");
  if (a >= 0) kneeAngle = line.substring(a + 2).toFloat();
  if (r >= 0) motorReps = line.substring(r + 2).toInt();
  if (s >= 0) {
    String st = line.substring(s + 2);
    int comma = st.indexOf(',');
    if (comma >= 0) st = st.substring(0, comma);
    st.trim();
    motorState = st;
    if (st == "estopped") motorRunning = false;
    if (st == "idle" && millis() - startCmdMs > 800) motorRunning = false;   // finished or stopped
  }
  lastMotorMs = millis();
}

void readLines(Stream& port, String& buf, void (*handle)(const String&)) {
  while (port.available()) {
    char c = port.read();
    if (c == '\n') {
      buf.trim();
      if (buf.length()) handle(buf);
      buf = "";
    } else if (c != '\r') {
      buf += c;
      if (buf.length() > 120) buf = "";   // garbage protection
    }
  }
}

// ---------------------------------------------------------------- app → ESP
// {"cmd":"start","config":{"rom_min":10,"rom_max":60,"target_reps":10,"speed_deg_s":8,...}}
// {"cmd":"stop"} {"cmd":"estop"} {"cmd":"tare"} {"cmd":"ping"}
void handleAppMessage(uint8_t client, const String& msg) {
  lastAppMsgMs = millis();
  String cmd = jsonString(msg, "cmd");

  if (cmd == "start") {
    float romMin = 10, romMax = 60, reps = 10, speed = 8;
    jsonNumber(msg, "rom_min", romMin);
    jsonNumber(msg, "rom_max", romMax);
    jsonNumber(msg, "target_reps", reps);
    jsonNumber(msg, "speed_deg_s", speed);
    // Basic sanity before anything moves. The motor Uno checks again.
    if (romMin < 0 || romMax > 120 || romMin >= romMax || reps < 1 || speed <= 0 || speed > 20) {
      ws.sendTXT(client, "{\"type\":\"error\",\"message\":\"bad_config\"}");
      return;
    }
    if (millis() - lastMotorMs > MOTOR_STALE_MS) {
      ws.sendTXT(client, "{\"type\":\"error\",\"message\":\"motor_not_responding\"}");
      return;
    }
    targetMax = romMax;
    motorReps = 0;
    motorRunning = true;
    startCmdMs = millis();
    motorSend("S," + String(romMin, 1) + "," + String(romMax, 1) + "," + String((int)reps) + "," + String(speed, 1));
    ws.sendTXT(client, "{\"type\":\"ack\",\"cmd\":\"start\"}");
  } else if (cmd == "stop") {
    stopMotor("app");
    ws.sendTXT(client, "{\"type\":\"ack\",\"cmd\":\"stop\"}");
  } else if (cmd == "estop") {
    estopMotor("app");
    ws.sendTXT(client, "{\"type\":\"ack\",\"cmd\":\"estop\"}");
  } else if (cmd == "tare") {
    if (SIMULATE) simDrift = 0; else PlatformSerial.print("t\n");
    ws.sendTXT(client, "{\"type\":\"ack\",\"cmd\":\"tare\"}");
  }
  // "ping" only refreshes lastAppMsgMs
}

void onWsEvent(uint8_t num, WStype_t type, uint8_t* payload, size_t length) {
  switch (type) {
    case WStype_CONNECTED:
      clientsConnected++;
      lastAppMsgMs = millis();
      Serial.printf("App connected (#%u)\n", num);
      break;
    case WStype_DISCONNECTED:
      if (clientsConnected > 0) clientsConnected--;
      Serial.printf("App disconnected (#%u)\n", num);
      if (clientsConnected == 0 && motorRunning) stopMotor("app disconnected");
      break;
    case WStype_TEXT:
      handleAppMessage(num, String((const char*)payload, length));
      break;
    default:
      break;
  }
}

// ---------------------------------------------------------------- ESP → app
void sendTelemetry() {
  bool platformOk = millis() - lastPlatformMs < PLATFORM_STALE_MS;
  bool motorOk    = millis() - lastMotorMs < MOTOR_STALE_MS;

  // The app expects four corner loads; this platform has a left and a right plate,
  // so the front corners carry the whole side and the back corners are 0.
  float total = hasTotal ? totalKg : (leftPct + rightPct);   // without T we can't tell if it's empty
  float leftKg  = platformOk ? total * leftPct / 100.0 : 0;
  float rightKg = platformOk ? total * rightPct / 100.0 : 0;

  char buf[360];
  snprintf(buf, sizeof(buf),
           "{\"type\":\"reading\",\"ts\":%lu,"
           "\"knee\":{\"angle_deg\":%.1f,\"force_n\":0},"
           "\"platform\":{\"fl\":%.2f,\"fr\":%.2f,\"bl\":0,\"br\":0,\"ok\":%s},"
           "\"motor\":{\"state\":\"%s\",\"target_deg\":%.1f,\"assist_pct\":0,\"ok\":%s},"
           "\"session\":{\"reps\":%d}}",
           millis(), kneeAngle, leftKg, rightKg, platformOk ? "true" : "false",
           motorState.c_str(), targetMax, motorOk ? "true" : "false", motorReps);
  ws.broadcastTXT(buf);
}

// ---------------------------------------------------------------- Wi-Fi
void startWifi() {
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.printf("Connecting to Wi-Fi \"%s\"", WIFI_SSID);
  unsigned long t0 = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - t0 < 15000) {
    delay(300);
    Serial.print('.');
  }
  Serial.println();
  if (WiFi.status() == WL_CONNECTED) {
    Serial.print("Connected. Station address: ");
    Serial.println(WiFi.localIP());
    if (MDNS.begin(MDNS_NAME)) Serial.printf("Also reachable as %s.local\n", MDNS_NAME);
  } else {
    // Fallback so you can still reach the station (no internet for the app in this mode).
    WiFi.disconnect();
    WiFi.mode(WIFI_AP);
    WiFi.softAP(FALLBACK_AP, FALLBACK_PASS);
    Serial.print("Wi-Fi failed. Own network started: ");
    Serial.print(FALLBACK_AP);
    Serial.print("  address: ");
    Serial.println(WiFi.softAPIP());
  }
}

void handleRoot() {
  String ip = WiFi.getMode() == WIFI_AP ? WiFi.softAPIP().toString() : WiFi.localIP().toString();
  String html = "<!doctype html><meta charset=utf-8><meta name=viewport content='width=device-width'>"
                "<body style='font-family:sans-serif;padding:24px;background:#EBF9F7;color:#2F4441'>"
                "<h2>LIRA station</h2><p>Address for the app: <b>" + ip + "</b></p>"
                "<p>Platform: " + String(millis() - lastPlatformMs < PLATFORM_STALE_MS ? "OK" : "no data") +
                " &middot; Motor: " + String(millis() - lastMotorMs < MOTOR_STALE_MS ? motorState : "no data") +
                "</p></body>";
  http.send(200, "text/html", html);
}

// ---------------------------------------------------------------- main
void setup() {
  Serial.begin(115200);
  delay(300);
  PlatformSerial.begin(PLATFORM_BAUD, SERIAL_8N1, PLATFORM_RX, PLATFORM_TX);
  MotorSerial.begin(MOTOR_BAUD, SERIAL_8N1, MOTOR_RX, MOTOR_TX);
  motorSend("X");   // make sure the motor is stopped after a reset

  startWifi();
  http.on("/", handleRoot);
  http.begin();
  ws.begin();
  ws.onEvent(onWsEvent);
  if (SIMULATE) {
    pinMode(BOOT_PIN, INPUT_PULLUP);
    Serial.println("SIMULATION MODE: no Arduinos needed. BOOT button = step on/off the platform.");
  }
  Serial.println("Ready. WebSocket on port 81.");
}

void loop() {
  http.handleClient();
  ws.loop();
  if (SIMULATE) {
    simLoop();
  } else {
    readLines(PlatformSerial, platformLine, parsePlatformLine);
    readLines(MotorSerial, motorLine, parseMotorLine);
  }

  unsigned long now = millis();

  if (motorRunning) {
    if (now - lastAppMsgMs > APP_TIMEOUT_MS) stopMotor("app silent");
    if (now - lastKeepAliveMs > KEEPALIVE_MS) {
      MotorSerial.print("K\n");
      lastKeepAliveMs = now;
    }
  }

  if (now - lastTelemetryMs >= TELEMETRY_MS) {
    lastTelemetryMs = now;
    if (clientsConnected > 0) sendTelemetry();
  }
}
