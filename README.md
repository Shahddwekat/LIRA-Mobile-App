<p align="center">
  <img src="web/icons/Icon-192.png" width="96" alt="LIRA logo">
</p>

<h1 align="center">LIRA</h1>
<p align="center"><b>Smart Rehabilitation Station for ACL knee rehab</b><br>
Graduation project: hardware station, ESP32-S3 firmware and a companion Flutter app</p>

---

## What is LIRA?

LIRA is a rehab station for patients recovering from an ACL (anterior cruciate ligament) knee injury or surgery. It has three parts:

- a **force platform** that measures how the patient's weight is split between the left and right leg,
- a **motorised chair** that moves the knee through a set range of motion,
- a **camera** that follows the patient while they do functional exercises.

This app is what the therapist uses to manage patients and run sessions on the station. Patients can sign in to follow their own progress.

## How a session works

The therapist runs every session from the app, step by step:

| Step | What happens |
|------|--------------|
| **1. Measure** | The patient stands on the platform with one foot on each plate. Once the reading has been steady for 3 seconds, the app captures the left/right weight split (%) and the total weight. |
| **2. Motor session** | The patient sits on the chair. The app sends the measurement and the injured leg to the station, and the motor drives the knee. Knee angle, reps, force and time are shown live, with **Stop** and **Emergency stop** buttons. The patient can also stop the motor from their phone. |
| **3. Exercises** | The patient does full stand, squat, sit to stand and a seated exercise in front of the camera. The camera program counts the reps (or the hold time) and sends them to the app; the therapist can also enter them by hand. |
| **4. Summary** | The therapist checks the results, adds a note and saves the session to the patient's file. |

## System architecture

```
          ┌──────────────────┐        Wi-Fi         ┌──────────────────────┐
          │  LIRA app        │ ◄──────────────────► │  ESP32-S3            │
          │  (Flutter, web / │                      │  (main controller)   │
          │  Android / iOS)  │                      └───┬──────────────┬───┘
          └────────┬─────────┘                     Serial1│        Serial2│
                   │                                      ▼              ▼
                   │ Firebase              ┌────────────────────┐ ┌────────────────────┐
                   ▼                       │ Arduino #1         │ │ Arduino #2         │
          ┌──────────────────┐             │ Platform           │ │ Motor              │
          │ Firebase Auth +  │             │ load cells + HX711 │ │ step/dir driver,   │
          │ Cloud Firestore  │             │ (L/R weight)       │ │ NEMA 23 + gearbox  │
          └──────────────────┘             └────────────────────┘ └────────────────────┘

          Laptop + USB camera (Python) ── exercise tracking ── app (ws://localhost:8765)
```

- **Arduino #1 (platform):** reads the load cells through HX711 amplifiers and sends lines like `L:..,R:..,T:..`.
- **Arduino #2 (motor):** drives the stepper motor on the chair.
- **ESP32-S3:** talks to both Arduinos over serial and to the app over Wi-Fi.
- **Laptop + USB camera:** counts the reps of each exercise with MediaPipe and sends them to the app.

## App features

**Therapist**
- Create an account and sign in with email and password
- Add patients with a 4-step wizard: personal info, injury and surgery, platform target, login
- Create patient logins (the patient's credentials are shown once, ready to copy)
- Patient file with injury details, graft type, associated injuries and restrictions
- Progress checks for knee bend, straightening lag, pain, swelling and rehab phase, with charts
- Run 4-step station sessions and browse each patient's session history
- Archive and restore patients

**Patient**
- Sign in with the username the therapist created
- See their platform target, rehab phase, progress and sessions (read only)
- Change their password

**General**
- Arabic (right-to-left) and English, switchable in the app
- Works on web (laptop), Android and iOS; on a wide screen the layout stays centred

## Tech stack

| | |
|---|---|
| App | Flutter, Dart 3 |
| State | Riverpod 2 |
| Backend | Firebase Authentication, Cloud Firestore |
| Firmware | ESP32-S3 (Arduino core), Arduino Uno |
| Station link | Wi-Fi (ESP32), serial between ESP32 and the Arduinos |
| Camera | Python, OpenCV, MediaPipe Pose |

## Project structure

```
lib/
├── core/            theme, Arabic/English strings, Riverpod providers
├── data/
│   ├── models/      patient, progress entry, live reading, session models
│   └── repositories auth, patients (Firestore), station (mock for now)
├── features/
│   ├── auth/        login, therapist sign-up
│   ├── therapist/   patient list, add-patient wizard, patient file, progress
│   ├── patient/     patient home, session history
│   ├── session/     4-step station session
│   └── common/      shared widgets, logo
└── main.dart
design/brand/        LIRA "Balance" logo files and brand notes
firestore.rules      Firestore security rules
```

## Getting started

### Requirements
- Flutter (stable channel)
- A Firebase project with **Email/Password** sign-in and **Cloud Firestore** enabled
- [FlutterFire CLI](https://firebase.google.com/docs/flutter/setup) and Firebase CLI

### Run the app

```bash
git clone https://github.com/Shahddwekat/LIRA-Mobile-App.git
cd LIRA-Mobile-App
flutter pub get

# Connect your own Firebase project (creates lib/firebase_options.dart)
flutterfire configure

flutter run -d chrome      # or an Android/iOS device
```

See [`SETUP_FIREBASE.md`](SETUP_FIREBASE.md) for the full Firebase setup.

### Deploy the Firestore rules

```bash
firebase deploy --only firestore:rules --project <your-project-id>
```

The rules make sure that:
- therapists can only read and edit their own patients,
- patients can only read their own file, progress and sessions,
- only therapists can record progress checks.

## Station hardware and camera

Firmware for the ESP32-S3 and the motor Arduino, plus the Python camera program,
are in [`station/`](station/README.md). In the app, the therapist picks the real station
or demo mode from the menu (**Station settings**).

## Data model (Firestore)

```
users/{uid}                     role (therapist | patient), name, email
patients/{patientId}            profile, injury, target, phase, therapistId
  ├── progress/{entryId}        date, flexion, extensionLag, pain, swelling, phase
  ├── live/current              running, angleDeg, reps, stopRequested (during a session)
  └── sessions/{sessionId}      measure {leftPct, rightPct, totalKg},
                                motor {reps, maxAngleDeg, peakForceN, durationS, endedBy},
                                exercises [{code, status, reps}], note, durationS
```

## Status and roadmap

- [x] Therapist and patient accounts (Firebase)
- [x] Patient files, progress checks and charts
- [x] Arabic / English
- [x] 4-step station session
- [x] Wi-Fi link between the app and the ESP32-S3 (demo mode still available)
- [x] Motor range, reps and speed per patient
- [x] Camera exercise tracking on the laptop (Python + MediaPipe)
- [x] Patient stop button during a session, session trend charts
- [ ] Motor assistance based on the measured left/right split
- [ ] Live camera view for the therapist in the app

## Team

LIRA graduation project team.

---

<p align="center"><sub>Built with Flutter and Firebase</sub></p>
