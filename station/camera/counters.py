"""
Rep counting for the LIRA exercises, from joint angles (degrees).

  knee angle: hip–knee–ankle   (180 = leg straight)
  hip angle:  shoulder–hip–knee (180 = standing straight, ~90 = sitting)

Each counter gets one update per camera frame and keeps:
  reps     completed repetitions
  hold_s   seconds held in the right position (full stand only)
  phase    where the patient is now
  feedback a short code the app turns into Arabic/English text
"""

from dataclasses import dataclass, field
import time


@dataclass
class Thresholds:
    # Squat
    squat_up_knee: float = 160      # standing
    squat_down_knee: float = 115    # deep enough to count
    squat_partial_knee: float = 140 # started going down
    # Sit to stand
    sit_knee: float = 110
    sit_hip: float = 120
    stand_knee: float = 160
    stand_hip: float = 160
    # Full stand (hold)
    straight_knee: float = 165
    straight_hip: float = 165
    # Seated knee extension
    seated_hip_max: float = 130     # still sitting
    seated_bent_knee: float = 110
    seated_straight_knee: float = 150


EXERCISES = ("full_stand", "squat", "sit_to_stand", "seated")


@dataclass
class Counter:
    exercise: str
    th: Thresholds = field(default_factory=Thresholds)
    reps: int = 0
    hold_s: float = 0.0
    best_hold_s: float = 0.0
    phase: str = "start"
    feedback: str = "get_ready"
    min_knee_in_rep: float = 180.0
    _hold_started: float | None = None
    _last_t: float | None = None

    def update(self, knee: float | None, hip: float | None, now: float | None = None) -> None:
        now = time.monotonic() if now is None else now
        if knee is None or hip is None:
            self.feedback = "not_visible"
            self._stop_hold(now)
            self._last_t = now
            return
        getattr(self, "_" + self.exercise)(knee, hip, now)
        self._last_t = now

    # ---------------------------------------------------------------- squat
    def _squat(self, knee: float, hip: float, now: float) -> None:
        t = self.th
        if self.phase in ("start", "up"):
            if knee < t.squat_partial_knee:
                self.phase = "down"
                self.min_knee_in_rep = knee
                self.feedback = "go_lower"
            else:
                self.phase = "up"
                if self.feedback not in ("good", "not_deep_enough"):  # keep the last result while standing
                    self.feedback = "go_down"
        elif self.phase == "down":
            self.min_knee_in_rep = min(self.min_knee_in_rep, knee)
            if knee <= t.squat_down_knee:
                self.feedback = "good_stand_up"
            if knee >= t.squat_up_knee:
                if self.min_knee_in_rep <= t.squat_down_knee:
                    self.reps += 1
                    self.feedback = "good"
                else:
                    self.feedback = "not_deep_enough"
                self.phase = "up"

    # ---------------------------------------------------------------- sit to stand
    def _sit_to_stand(self, knee: float, hip: float, now: float) -> None:
        t = self.th
        sitting = knee <= t.sit_knee and hip <= t.sit_hip
        standing = knee >= t.stand_knee and hip >= t.stand_hip
        if sitting:
            if self.phase != "sitting":
                self.phase = "sitting"
            self.feedback = "stand_up"
        elif standing:
            if self.phase == "sitting":
                self.reps += 1
                self.feedback = "good"
            elif self.phase == "start":
                self.feedback = "sit_down"
            self.phase = "standing"
            if self.feedback != "good":
                self.feedback = "sit_down"
        # in between: keep the phase, no change

    # ---------------------------------------------------------------- full stand (hold)
    def _full_stand(self, knee: float, hip: float, now: float) -> None:
        t = self.th
        straight = knee >= t.straight_knee and hip >= t.straight_hip
        if straight:
            if self._hold_started is None:
                self._hold_started = now
            self.phase = "holding"
            self.feedback = "hold"
            current = now - self._hold_started
            self.best_hold_s = max(self.best_hold_s, current)
            if self._last_t is not None:
                self.hold_s += max(0.0, now - self._last_t)
        else:
            self._stop_hold(now)
            self.phase = "not_straight"
            self.feedback = "stand_straight"

    def _stop_hold(self, now: float) -> None:
        self._hold_started = None

    # ---------------------------------------------------------------- seated knee extension
    def _seated(self, knee: float, hip: float, now: float) -> None:
        t = self.th
        if hip > t.seated_hip_max:
            self.feedback = "sit_down"
            return
        if knee <= t.seated_bent_knee:
            self.phase = "bent"
            self.feedback = "straighten"
        elif knee >= t.seated_straight_knee:
            if self.phase == "bent":
                self.reps += 1
                self.feedback = "good"
            elif self.feedback != "good":
                self.feedback = "bend"
            self.phase = "straight"

    def to_dict(self) -> dict:
        return {
            "exercise": self.exercise,
            "reps": self.reps,
            "hold_s": round(self.hold_s, 1),
            "best_hold_s": round(self.best_hold_s, 1),
            "phase": self.phase,
            "feedback": self.feedback,
        }
