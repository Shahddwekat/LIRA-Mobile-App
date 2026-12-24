"""
LIRA camera – exercise tracking on the laptop
=============================================
Uses the USB camera + MediaPipe Pose to measure the knee and hip angles and
count the repetitions of each exercise. The LIRA app (in the browser on the
same laptop) connects to ws://localhost:8765 and tells it which exercise to track.

Run:
    pip install -r requirements.txt
    python lira_camera.py               # camera 0
    python lira_camera.py --camera 1    # if the USB camera is the second one

A window opens with the camera image, the skeleton, the reps and a short hint for
the patient. Press  q  in the window to quit.

Messages from the app:
    {"cmd":"start","exercise":"squat","side":"L"}   side = L | R | none (injured leg)
    {"cmd":"stop"}    {"cmd":"ping"}
Messages to the app (10 times a second):
    {"type":"status","camera":true,"person":true,"active":true,
     "exercise":"squat","reps":3,"hold_s":0,"best_hold_s":0,
     "knee_deg":151.2,"hip_deg":170.4,"phase":"up","feedback":"go_down"}
"""

import argparse
import asyncio
import json
import math
import threading
import time

import os
import urllib.request

import cv2
import mediapipe as mp
import websockets
from mediapipe.tasks.python import BaseOptions, vision

from counters import EXERCISES, Counter

PORT = 8765
MODEL_URL = ("https://storage.googleapis.com/mediapipe-models/pose_landmarker/"
             "pose_landmarker_full/float16/latest/pose_landmarker_full.task")
MODEL_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pose_landmarker_full.task")

# MediaPipe pose landmark numbers
L_SHOULDER, L_HIP, L_KNEE, L_ANKLE = 11, 23, 25, 27
R_SHOULDER, R_HIP, R_KNEE, R_ANKLE = 12, 24, 26, 28

# ------------------------------------------------------------------ shared state
lock = threading.Lock()
state = {
    "camera": False,
    "person": False,
    "active": False,
    "side": "none",
    "knee_deg": None,
    "hip_deg": None,
}
counter: Counter | None = None

HINTS = {  # shown in the camera window (English; the app shows Arabic/English)
    "get_ready": "Get ready",
    "not_visible": "Step back - whole body in view",
    "go_down": "Squat down",
    "go_lower": "Lower...",
    "good_stand_up": "Good - stand up",
    "not_deep_enough": "A bit deeper next time",
    "good": "Good!",
    "stand_up": "Stand up",
    "sit_down": "Sit down",
    "hold": "Hold it",
    "stand_straight": "Stand up straight",
    "straighten": "Straighten your knee",
    "bend": "Bend your knee",
}


def angle(a, b, c) -> float:
    """Angle at b (degrees) between b→a and b→c."""
    ab = (a[0] - b[0], a[1] - b[1])
    cb = (c[0] - b[0], c[1] - b[1])
    dot = ab[0] * cb[0] + ab[1] * cb[1]
    n = math.hypot(*ab) * math.hypot(*cb)
    if n == 0:
        return 180.0
    return math.degrees(math.acos(max(-1.0, min(1.0, dot / n))))


# ------------------------------------------------------------------ WebSocket server
clients: set = set()


async def handler(ws, *_):
    global counter
    clients.add(ws)
    try:
        async for raw in ws:
            try:
                msg = json.loads(raw)
            except ValueError:
                continue
            cmd = msg.get("cmd")
            with lock:
                if cmd == "start" and msg.get("exercise") in EXERCISES:
                    counter = Counter(msg["exercise"])
                    state["active"] = True
                    state["side"] = msg.get("side", "none")
                    print(f"Start: {msg['exercise']} (injured leg {state['side']})")
                elif cmd == "stop":
                    state["active"] = False
                    print("Stop")
    finally:
        clients.discard(ws)


async def broadcaster():
    while True:
        await asyncio.sleep(0.1)
        if not clients:
            continue
        with lock:
            payload = {"type": "status", **{k: v for k, v in state.items() if k != "side"}}
            if counter is not None:
                payload.update(counter.to_dict())
        text = json.dumps(payload)
        for ws in list(clients):
            try:
                await ws.send(text)
            except Exception:
                clients.discard(ws)


async def serve():
    async with websockets.serve(handler, "localhost", PORT):
        print(f"Waiting for the LIRA app on ws://localhost:{PORT}")
        await broadcaster()


def start_server_thread():
    t = threading.Thread(target=lambda: asyncio.run(serve()), daemon=True)
    t.start()


# ------------------------------------------------------------------ camera loop
def ensure_model():
    """Download the pose model once (about 9 MB) and keep it next to this file."""
    if not os.path.exists(MODEL_PATH):
        print("Downloading the pose model (first run only)...")
        urllib.request.urlretrieve(MODEL_URL, MODEL_PATH)
    return MODEL_PATH


def pick_side(lm, wanted: str):
    left = (L_SHOULDER, L_HIP, L_KNEE, L_ANKLE)
    right = (R_SHOULDER, R_HIP, R_KNEE, R_ANKLE)
    if wanted == "L":
        return left
    if wanted == "R":
        return right
    vis = lambda ids: sum(lm[i].visibility for i in ids)
    return left if vis(left) >= vis(right) else right


def leg_angles(lm, w, h, side):
    """Knee and hip angle of one leg, or None if the leg is not clearly visible."""
    # The image is mirrored, so the patient's left leg is the model's right one.
    mirrored = {"L": "R", "R": "L"}.get(side, "none")
    ids = pick_side(lm, mirrored)
    pts = [(lm[i].x * w, lm[i].y * h) for i in ids]
    if min(lm[i].visibility for i in ids[1:]) < 0.5:
        return None, None, pts
    return angle(pts[1], pts[2], pts[3]), angle(pts[0], pts[1], pts[2]), pts


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--camera", type=int, default=0)
    ap.add_argument("--width", type=int, default=1280)
    ap.add_argument("--height", type=int, default=720)
    args = ap.parse_args()

    landmarker = vision.PoseLandmarker.create_from_options(vision.PoseLandmarkerOptions(
        base_options=BaseOptions(model_asset_path=ensure_model()),
        running_mode=vision.RunningMode.VIDEO,
        min_pose_detection_confidence=0.5,
        min_tracking_confidence=0.5,
    ))
    connections = [(c.start, c.end) for c in vision.PoseLandmarksConnections.POSE_LANDMARKS]

    start_server_thread()

    cap = cv2.VideoCapture(args.camera)
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, args.width)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, args.height)
    if not cap.isOpened():
        print(f"Could not open camera {args.camera}. Try --camera 1")
        return

    smooth_knee = smooth_hip = None
    ALPHA = 0.4  # smoothing (0..1, higher = faster)
    t0 = time.monotonic()
    last_ts = -1

    while True:
        ok, frame = cap.read()
        with lock:
            state["camera"] = ok
        if not ok:
            time.sleep(0.05)
            continue

        frame = cv2.flip(frame, 1)  # mirror, like looking in a mirror
        h, w = frame.shape[:2]
        ts = int((time.monotonic() - t0) * 1000)
        if ts <= last_ts:
            ts = last_ts + 1
        last_ts = ts
        image = mp.Image(image_format=mp.ImageFormat.SRGB, data=cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
        result = landmarker.detect_for_video(image, ts)

        knee = hip = None
        if result.pose_landmarks:
            lm = result.pose_landmarks[0]
            for a, b in connections:  # thin full skeleton
                pa, pb = lm[a], lm[b]
                if pa.visibility > 0.5 and pb.visibility > 0.5:
                    cv2.line(frame, (int(pa.x * w), int(pa.y * h)), (int(pb.x * w), int(pb.y * h)), (220, 220, 220), 1)
            with lock:
                side = state["side"]
            k, hh, pts = leg_angles(lm, w, h, side)
            if k is not None:
                smooth_knee = k if smooth_knee is None else smooth_knee + ALPHA * (k - smooth_knee)
                smooth_hip = hh if smooth_hip is None else smooth_hip + ALPHA * (hh - smooth_hip)
                knee, hip = smooth_knee, smooth_hip
                for a, b in ((0, 1), (1, 2), (2, 3)):  # the tracked leg, thick
                    cv2.line(frame, tuple(map(int, pts[a])), tuple(map(int, pts[b])), (187, 193, 161), 6)
                for p in pts:
                    cv2.circle(frame, tuple(map(int, p)), 8, (161, 195, 255), -1)
        if knee is None:
            smooth_knee = smooth_hip = None

        with lock:
            state["person"] = knee is not None
            state["knee_deg"] = None if knee is None else round(knee, 1)
            state["hip_deg"] = None if hip is None else round(hip, 1)
            active = state["active"] and counter is not None
            if active:
                counter.update(knee, hip)
            info = counter.to_dict() if counter is not None else None

        # ---- overlay for the patient ----
        cv2.rectangle(frame, (0, 0), (w, 90), (87, 91, 65), -1)
        if active and info:
            title = info["exercise"].replace("_", " ").upper()
            big = f"{info['hold_s']:.0f} s" if info["exercise"] == "full_stand" else f"{info['reps']} reps"
            cv2.putText(frame, title, (20, 38), cv2.FONT_HERSHEY_SIMPLEX, 1.0, (255, 255, 255), 2)
            cv2.putText(frame, HINTS.get(info["feedback"], ""), (20, 76), cv2.FONT_HERSHEY_SIMPLEX, 0.9, (161, 195, 255), 2)
            cv2.putText(frame, big, (w - 260, 64), cv2.FONT_HERSHEY_SIMPLEX, 1.6, (255, 255, 255), 3)
        else:
            cv2.putText(frame, "LIRA - waiting for the therapist", (20, 56), cv2.FONT_HERSHEY_SIMPLEX, 1.0, (255, 255, 255), 2)
        if knee is not None:
            cv2.putText(frame, f"knee {knee:.0f}  hip {hip:.0f}", (20, h - 20), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (255, 255, 255), 2)

        cv2.imshow("LIRA camera", frame)
        if cv2.waitKey(1) & 0xFF == ord("q"):
            break

    cap.release()
    cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
