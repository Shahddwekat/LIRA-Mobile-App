/*
  LIRA – Arduino #2: knee motor (chair)
  =====================================
  Stepper motor (NEMA 23 + gearbox) through a step/dir driver (TB6600 / DM542 / similar).
  Knee angle comes from a sensor on the chair joint (potentiometer on A0 by default).

  Talks to the ESP32 on hardware Serial (D0/D1) at 115200:
    from ESP:  S,<minDeg>,<maxDeg>,<reps>,<speedDegPerS>   start
               X                                           stop (goes back to min, then idle)
               E                                           emergency stop (stops right away, no move)
               K                                           keep-alive while running
               C                                           print the raw sensor value (calibration)
    to ESP:    A:<angle>,R:<reps>,S:<state>,W:<raw>         10 times a second
               state = idle | assisting | holding | estopped

  Unplug the D0 wire while uploading (D0/D1 are shared with USB).
  You can test without the ESP from the Serial Monitor (115200, "Newline"):
    type  S,10,60,5,8  then  K  every second, or set REQUIRE_KEEPALIVE to false for bench tests.

  ── SAFETY ─────────────────────────────────────────────────────────────────
  This code stops the motor when: the E-stop input opens, the angle goes outside
  the hard limits, the sensor reads like it is unplugged, the joint does not move
  while the motor is stepping (stall), or the ESP stops sending keep-alives.
  The physical E-stop must ALSO cut the driver power or its ENABLE line in hardware.
  Test everything with the leg-rest EMPTY first, at low speed.
*/

// ------------------------------------------------------------ pins
const int PIN_STEP  = 3;
const int PIN_DIR   = 4;
const int PIN_EN    = 5;
const int PIN_ESTOP = 2;     // E-stop contact (NC) between D2 and GND → pressed = open = HIGH
const int PIN_ANGLE = A0;    // potentiometer wiper (ends to 5V and GND)

const int  EN_ACTIVE      = LOW;   // most TB6600/DM542 wired ENA- to pin: LOW = enabled. Flip if yours is the opposite.
const bool DIR_UP_LEVEL   = HIGH;  // DIR level that INCREASES the knee angle. Flip if the motor goes the wrong way.
const bool USE_ESTOP_PIN  = true;  // false only for bench tests without the button
const bool REQUIRE_KEEPALIVE = true;

// ------------------------------------------------------------ mechanics
const float STEPS_PER_REV = 200.0 * 8;   // 1.8° motor × 8 microsteps (match the driver DIP switches)
const float GEAR_RATIO    = 10.0;        // gearbox ratio, e.g. 10:1
const float STEPS_PER_DEG = STEPS_PER_REV * GEAR_RATIO / 360.0;

// ------------------------------------------------------------ angle sensor calibration
// Put the joint at 0° and at 90°, send 'C', note the raw value, write it here.
const int RAW_AT_0  = 200;
const int RAW_AT_90 = 650;

// ------------------------------------------------------------ limits
const float HARD_MIN_DEG   = -5;    // outside these → emergency stop
const float HARD_MAX_DEG   = 125;
const float MAX_SPEED      = 20;    // deg/s
const float TURN_MARGIN    = 1.0;   // deg, how close to min/max counts as "reached"
const unsigned long KEEPALIVE_TIMEOUT_MS = 1500;
const unsigned long STALL_TIME_MS = 2500;   // stepping but angle moved < STALL_DEG in this time
const float STALL_DEG = 2.0;
const unsigned long HOLD_MS = 500;   // short pause at each end of the movement
const unsigned long REPORT_MS = 100;

// ------------------------------------------------------------ state
enum State { IDLE, MOVING_UP, MOVING_DOWN, HOLD_TOP, HOLD_BOTTOM, RETURNING, ESTOPPED };
State state = IDLE;

float minDeg = 10, maxDeg = 60, speedDegS = 8;
int   targetReps = 10, reps = 0;
float angle = 0;
int   rawAngle = 0;

unsigned long stepIntervalUs = 10000;
unsigned long lastStepUs = 0;
unsigned long lastKeepAliveMs = 0;
unsigned long holdStartMs = 0;
unsigned long lastReportMs = 0;
unsigned long stallCheckMs = 0;
float stallCheckAngle = 0;

char rxBuf[48];
byte rxLen = 0;

// ------------------------------------------------------------ helpers
float readAngle() {
  long sum = 0;
  for (int i = 0; i < 4; i++) sum += analogRead(PIN_ANGLE);
  rawAngle = sum / 4;
  return (rawAngle - RAW_AT_0) * 90.0 / (float)(RAW_AT_90 - RAW_AT_0);
}

void driverEnable(bool on) {
  digitalWrite(PIN_EN, on ? EN_ACTIVE : !EN_ACTIVE);
}

bool isMoving() {
  return state == MOVING_UP || state == MOVING_DOWN || state == RETURNING;
}

bool isRunning() {
  return state != IDLE && state != ESTOPPED;
}

const char* stateName() {
  switch (state) {
    case IDLE: return "idle";
    case MOVING_UP: case MOVING_DOWN: case RETURNING: return "assisting";
    case HOLD_TOP: case HOLD_BOTTOM: return "holding";
    case ESTOPPED: return "estopped";
  }
  return "idle";
}

void report() {
  Serial.print("A:");
  Serial.print(angle, 1);
  Serial.print(",R:");
  Serial.print(reps);
  Serial.print(",S:");
  Serial.print(stateName());
  Serial.print(",W:");
  Serial.println(rawAngle);
}

void emergencyStop(const char* why) {
  state = ESTOPPED;
  driverEnable(false);   // release the motor immediately
  Serial.print("#ESTOP ");
  Serial.println(why);
  report();
}

void startMove(State s) {
  state = s;
  if (s != HOLD_TOP && s != HOLD_BOTTOM) {
    digitalWrite(PIN_DIR, (s == MOVING_UP) ? DIR_UP_LEVEL : !DIR_UP_LEVEL);
    stallCheckMs = millis();
    stallCheckAngle = angle;
  }
}

void setSpeed(float degS) {
  if (degS < 0.5) degS = 0.5;
  if (degS > MAX_SPEED) degS = MAX_SPEED;
  speedDegS = degS;
  stepIntervalUs = (unsigned long)(1000000.0 / (speedDegS * STEPS_PER_DEG));
}

// ------------------------------------------------------------ commands
void handleCommand(char* line) {
  char c = line[0];
  if (c == 'K') {
    lastKeepAliveMs = millis();
  } else if (c == 'E') {
    emergencyStop("command");
  } else if (c == 'X') {
    if (state == ESTOPPED) {
      state = IDLE;               // an E-stop is cleared by a normal stop (from the app, when safe)
    } else if (isRunning()) {
      // Back to the bottom of the range slowly, then idle.
      setSpeed(min(speedDegS, 6.0f));
      if (angle > minDeg + TURN_MARGIN) startMove(RETURNING);
      else { state = IDLE; driverEnable(false); }
    }
    report();
  } else if (c == 'C') {
    readAngle();
    Serial.print("#RAW ");
    Serial.print(rawAngle);
    Serial.print("  angle ");
    Serial.println(readAngle(), 1);
  } else if (c == 'S') {
    // S,<min>,<max>,<reps>,<speed>
    float v[4] = {0, 0, 0, 0};
    int n = 0;
    char* p = strchr(line, ',');
    while (p && n < 4) {
      v[n++] = atof(p + 1);
      p = strchr(p + 1, ',');
    }
    if (n < 4 || v[0] < 0 || v[1] > 120 || v[0] >= v[1] || v[2] < 1) {
      Serial.println("#ERR bad start");
      return;
    }
    if (USE_ESTOP_PIN && digitalRead(PIN_ESTOP) == HIGH) {
      Serial.println("#ERR estop pressed");
      emergencyStop("button");
      return;
    }
    if (state == ESTOPPED) {
      Serial.println("#ERR clear estop first (send X)");
      return;
    }
    minDeg = v[0];
    maxDeg = v[1];
    targetReps = (int)v[2];
    setSpeed(v[3]);
    reps = 0;
    lastKeepAliveMs = millis();
    driverEnable(true);
    // First move to the start of the range, then work between min and max.
    startMove(angle < minDeg - TURN_MARGIN ? MOVING_UP : MOVING_DOWN);
    if (angle >= minDeg - TURN_MARGIN && angle <= minDeg + TURN_MARGIN) startMove(MOVING_UP);
    report();
  }
}

void readSerial() {
  while (Serial.available()) {
    char ch = Serial.read();
    if (ch == '\n' || ch == '\r') {
      if (rxLen) {
        rxBuf[rxLen] = 0;
        handleCommand(rxBuf);
        rxLen = 0;
      }
    } else if (rxLen < sizeof(rxBuf) - 1) {
      rxBuf[rxLen++] = ch;
    } else {
      rxLen = 0;  // too long → drop
    }
  }
}

// ------------------------------------------------------------ main
void setup() {
  pinMode(PIN_STEP, OUTPUT);
  pinMode(PIN_DIR, OUTPUT);
  pinMode(PIN_EN, OUTPUT);
  pinMode(PIN_ESTOP, INPUT_PULLUP);
  driverEnable(false);
  Serial.begin(115200);
  angle = readAngle();
  Serial.println("#LIRA motor ready");
}

void loop() {
  readSerial();
  unsigned long nowMs = millis();
  angle = readAngle();

  // ---- safety checks, every loop ----
  if (state != ESTOPPED) {
    if (USE_ESTOP_PIN && digitalRead(PIN_ESTOP) == HIGH && isRunning()) emergencyStop("button");
    else if (rawAngle < 5 || rawAngle > 1018) { if (isRunning()) emergencyStop("sensor"); }
    else if (angle < HARD_MIN_DEG || angle > HARD_MAX_DEG) { if (isRunning()) emergencyStop("angle limit"); }
    else if (REQUIRE_KEEPALIVE && isRunning() && state != RETURNING && nowMs - lastKeepAliveMs > KEEPALIVE_TIMEOUT_MS) {
      // Lost the ESP: stop where we are (do not move without supervision).
      state = IDLE;
      driverEnable(false);
      Serial.println("#STOP keepalive lost");
    }
  }

  // ---- stall check: stepping but the joint does not follow ----
  if (isMoving() && nowMs - stallCheckMs > STALL_TIME_MS) {
    // Expect at least 30 % of the distance the speed should have covered.
    float expected = speedDegS * STALL_TIME_MS / 1000.0;
    float needed = max(0.5f, min(STALL_DEG, 0.3f * expected));
    if (fabs(angle - stallCheckAngle) < needed) emergencyStop("stall");
    stallCheckMs = nowMs;
    stallCheckAngle = angle;
  }

  // ---- movement ----
  switch (state) {
    case MOVING_UP:
      if (angle >= maxDeg - TURN_MARGIN) {
        state = HOLD_TOP;
        holdStartMs = nowMs;
      }
      break;
    case MOVING_DOWN:
      if (angle <= minDeg + TURN_MARGIN) {
        state = HOLD_BOTTOM;
        holdStartMs = nowMs;
      }
      break;
    case RETURNING:
      if (angle <= minDeg + TURN_MARGIN) {
        state = IDLE;
        driverEnable(false);
        report();
      }
      break;
    case HOLD_TOP:
      if (nowMs - holdStartMs >= HOLD_MS) startMove(MOVING_DOWN);
      break;
    case HOLD_BOTTOM:
      if (nowMs - holdStartMs >= HOLD_MS) {
        // A rep = min → max → back to min. The first arrival at min is not a rep.
        if (reps >= targetReps) {
          state = IDLE;
          driverEnable(false);
          report();
        } else {
          startMove(MOVING_UP);
        }
      }
      break;
    default:
      break;
  }

  // Count the rep when the joint comes back down after reaching the top.
  static bool wasAtTop = false;
  if (state == HOLD_TOP) wasAtTop = true;
  if (state == HOLD_BOTTOM && wasAtTop) {
    reps++;
    wasAtTop = false;
  }
  if (!isRunning()) wasAtTop = false;

  // ---- step pulses (non-blocking) ----
  if (isMoving()) {
    unsigned long nowUs = micros();
    if (nowUs - lastStepUs >= stepIntervalUs) {
      lastStepUs = nowUs;
      digitalWrite(PIN_STEP, HIGH);
      delayMicroseconds(4);
      digitalWrite(PIN_STEP, LOW);
    }
  }

  if (nowMs - lastReportMs >= REPORT_MS) {
    lastReportMs = nowMs;
    report();
  }
}
