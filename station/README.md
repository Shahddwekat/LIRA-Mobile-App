# LIRA station

| Folder | Runs on | What it does |
|---|---|---|
| `LIRA_ESP32/` | ESP32-S3 | Joins the Wi-Fi, talks to the app (WebSocket, port 81) and to both Arduinos |
| `LIRA_Motor/` | Arduino #2 (Uno) | Drives the stepper on the chair, reads the knee angle sensor, safety stops |
| `camera/` | Laptop (Python) | USB camera + MediaPipe: counts exercise reps, app connects on `ws://localhost:8765` |

The platform Arduino (#1) keeps its own sketch. It sends `L:<%>,R:<%>,T:<kg>` and tares on `t`.

## Testing at home (ESP32 only)

In `LIRA_ESP32.ino` set `SIMULATE = true` and your home Wi-Fi name and password. The ESP then makes up platform
readings and moves a pretend motor, so the app can be tested end to end without the Arduinos.
The BOOT button steps the pretend patient on and off the platform. Set `SIMULATE = false` at the real station.

## Wiring

```
Platform Uno TX ─[1k]─┬─ ESP GPIO16      ESP GPIO17 ── Platform Uno RX
                     [2k]
                     GND
Motor Uno    TX ─[1k]─┬─ ESP GPIO4       ESP GPIO5  ── Motor Uno RX
                     [2k]
                     GND
Motor Uno: D3 STEP · D4 DIR · D5 ENABLE · D2 E-stop (NC to GND) · A0 angle sensor
All grounds connected.
```

## Messages

App → ESP: `{"cmd":"start","config":{"rom_min":10,"rom_max":60,"target_reps":10,"speed_deg_s":8,...}}`,
`{"cmd":"stop"}`, `{"cmd":"estop"}`, `{"cmd":"tare"}`, `{"cmd":"ping"}` (every second)

ESP → Motor Uno: `S,<min>,<max>,<reps>,<speed>` · `X` stop · `E` e-stop · `K` keep-alive

Motor Uno → ESP: `A:<angle>,R:<reps>,S:<idle|assisting|holding|estopped>,W:<raw sensor>`

## Safety layers

1. Hardware E-stop on the chair cuts the driver power or its ENABLE line.
2. Motor Uno: E-stop input, hard angle limits, sensor-unplugged check, stall check, keep-alive timeout.
3. ESP: stops the motor if the app disconnects or is silent for 3 s.
4. App: Stop and E-stop buttons for the therapist, Stop button on the patient's phone.

## Camera

```bash
cd station/camera
pip install -r requirements.txt
python lira_camera.py            # or --camera 1
python test_counters.py          # rep-counting checks, no camera needed
```
The pose model (~9 MB) is downloaded on the first run.
