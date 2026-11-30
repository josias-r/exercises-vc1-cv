"""Live DeepFace detection, verification, and attribute overlay."""

from __future__ import annotations

import threading
import time
from dataclasses import dataclass
from pathlib import Path
from typing import TYPE_CHECKING, cast

import cv2
from deepface import DeepFace  # pyright: ignore[reportMissingTypeStubs]

if TYPE_CHECKING:
    from cv2.typing import MatLike

DETECTOR_BACKEND = "retinaface"  # "yunet" or "retinaface"
RECOGNITION_MODEL = "ArcFace"
REFERENCE_IMAGE = Path(__file__).parent / "youngjosias.png"
LANDMARK_KEYS = ("left_eye", "right_eye", "nose", "mouth_left", "mouth_right")
BOX_COLOR_SPOOF = (60, 60, 240)
BOX_COLOR_UNVERIFIED = (50, 180, 255)
BOX_COLOR_VERIFIED = (80, 220, 80)
TEXT_COLOR = (238, 238, 242)
PANEL_BG = (18, 18, 22)
LANDMARK_COLOR = (0, 220, 255)


class CameraOpenError(RuntimeError):
    """Raised when the webcam cannot be opened."""

    def __init__(self) -> None:
        """Initialize the camera open error."""
        msg = "Could not open webcam."
        super().__init__(msg)


@dataclass
class FaceDetection:
    """Detected bounding box, landmarks, and optional anti-spoofing result."""

    box: tuple[int, int, int, int]
    confidence: float
    landmarks: list[tuple[int, int]]
    spoof: tuple[bool, float] | None = None


@dataclass
class VerificationResult:
    """Identity verification comparison against the reference embedding."""

    verified: bool
    confidence: float
    distance: float
    threshold: float
    metric: str


@dataclass
class AttributeResult:
    """Predicted facial attributes (age, gender, emotion, race)."""

    age: float
    dominant_gender: str
    gender: dict[str, float]
    dominant_emotion: str
    emotion: dict[str, float]
    dominant_race: str
    race: dict[str, float]


@dataclass
class FaceResult:
    """Combined DeepFace outputs for one detected face."""

    detection: FaceDetection
    embedding_dim: int | None = None
    verification: VerificationResult | None = None
    analysis: AttributeResult | None = None
    error: str | None = None


def load_reference_embedding(ref_path: Path) -> list[float] | None:
    """Compute the reference face embedding from disk if the file exists."""
    if not ref_path.exists():
        return None
    reps = cast(
        "list[dict[str, object]]",
        DeepFace.represent(
            img_path=str(ref_path),
            model_name=RECOGNITION_MODEL,
            detector_backend=DETECTOR_BACKEND,
            enforce_detection=False,
        ),
    )
    if not reps:
        return None
    raw_emb = cast("list[float]", reps[0]["embedding"])
    return [float(v) for v in raw_emb]


def _parse_detection(raw_face: dict[str, object]) -> FaceDetection:
    area = cast("dict[str, object]", raw_face["facial_area"])
    box = (
        int(cast("float", area["x"])),
        int(cast("float", area["y"])),
        int(cast("float", area["w"])),
        int(cast("float", area["h"])),
    )
    landmarks: list[tuple[int, int]] = []
    for key in LANDMARK_KEYS:
        point = cast("tuple[float, float] | None", area.get(key))
        if point is not None:
            landmarks.append((int(point[0]), int(point[1])))

    is_real = cast("bool | None", raw_face.get("is_real"))
    spoof: tuple[bool, float] | None = None
    if is_real is not None:
        score = float(cast("float", raw_face.get("antispoof_score") or 0.0))
        spoof = (is_real, score)

    return FaceDetection(
        box=box,
        confidence=float(cast("float", raw_face.get("confidence", 0.0))),
        landmarks=landmarks,
        spoof=spoof,
    )


def _to_float_scores(raw_scores: object) -> dict[str, float]:
    mapping = cast("dict[str, float]", raw_scores or {})
    return {label: float(val) for label, val in mapping.items()}


def _analyze_crop(
    face_crop: MatLike,
    detection: FaceDetection,
    ref_embedding: list[float] | None,
) -> FaceResult:
    result = FaceResult(detection=detection)
    try:
        raw_analysis = cast(
            "list[dict[str, object]]",
            DeepFace.analyze(
                img_path=face_crop,
                actions=("age", "gender", "emotion", "race"),
                detector_backend="skip",
                enforce_detection=False,
                align=False,
                silent=True,
            ),
        )
        if raw_analysis:
            first = raw_analysis[0]
            result.analysis = AttributeResult(
                age=float(cast("float", first.get("age", 0.0))),
                dominant_gender=str(first.get("dominant_gender", "?")),
                gender=_to_float_scores(first.get("gender")),
                dominant_emotion=str(first.get("dominant_emotion", "?")),
                emotion=_to_float_scores(first.get("emotion")),
                dominant_race=str(first.get("dominant_race", "?")),
                race=_to_float_scores(first.get("race")),
            )

        reps = cast(
            "list[dict[str, object]]",
            DeepFace.represent(
                img_path=face_crop,
                model_name=RECOGNITION_MODEL,
                detector_backend="skip",
                enforce_detection=False,
                align=False,
            ),
        )
        if reps:
            embedding = [float(v) for v in cast("list[float]", reps[0]["embedding"])]
            result.embedding_dim = len(embedding)
            if ref_embedding is not None:
                ver = DeepFace.verify(  # pyright: ignore[reportUnknownMemberType]
                    img1_path=embedding,
                    img2_path=ref_embedding,
                    model_name=RECOGNITION_MODEL,
                    silent=True,
                )
                result.verification = VerificationResult(
                    verified=bool(ver.get("verified")),
                    confidence=float(ver.get("confidence", 0.0)),
                    distance=float(ver.get("distance", 0.0)),
                    threshold=float(ver.get("threshold", 0.0)),
                    metric=str(ver.get("similarity_metric", "cosine")),
                )
    except (ValueError, RuntimeError, cv2.error) as exc:
        result.error = str(exc)
    return result


def analyze_frame(
    frame: MatLike,
    ref_embedding: list[float] | None,
) -> list[FaceResult]:
    """Detect faces and run anti-spoofing, attribute analysis, and verification."""
    raw_faces = cast(
        "list[dict[str, object]]",
        DeepFace.extract_faces(
            img_path=frame,
            detector_backend=DETECTOR_BACKEND,
            enforce_detection=False,
            color_face="bgr",
            normalize_face=False,
            anti_spoofing=True,
        ),
    )

    results: list[FaceResult] = []
    for raw_face in raw_faces:
        conf = float(cast("float", raw_face.get("confidence", 0.0)))
        face_crop = cast("MatLike", raw_face["face"])
        if conf <= 0 or face_crop.size == 0:
            continue
        detection = _parse_detection(raw_face)
        results.append(_analyze_crop(face_crop, detection, ref_embedding))
    return results


def _top_k_summary(scores: dict[str, float], k: int = 3) -> str:
    top = sorted(scores.items(), key=lambda item: item[1], reverse=True)[:k]
    return " | ".join(f"{label} {val:.0f}%" for label, val in top)


def _build_overlay_lines(face: FaceResult) -> list[str]:
    det = face.detection
    if det.spoof is None:
        spoof_text = "Spoof: N/A"
    else:
        status = "REAL" if det.spoof[0] else "SPOOF"
        spoof_text = f"{status} ({det.spoof[1]:.2f})"

    lines = [f"Det ({DETECTOR_BACKEND}): {det.confidence:.2f} | {spoof_text}"]

    ver = face.verification
    emb_dim = face.embedding_dim
    if ver is not None:
        match_str = "MATCH" if ver.verified else "NO MATCH"
        ref_name = REFERENCE_IMAGE.name
        lines.append(f"Verify: {match_str} ({ref_name}) {ver.confidence:.0f}%")
        dist_str = f"{ver.distance:.3f}/{ver.threshold:.3f}"
        lines.append(f"  {RECOGNITION_MODEL} ({emb_dim}d) {ver.metric}: {dist_str}")
    elif emb_dim is not None:
        lines.append(f"Embed: {RECOGNITION_MODEL} ({emb_dim}d)")

    analysis = face.analysis
    if analysis is not None:
        gender_pct = analysis.gender.get(analysis.dominant_gender, 0.0)
        gender_str = f"{analysis.dominant_gender} ({gender_pct:.0f}%)"
        lines.append(f"Age: {analysis.age:.0f} | Gender: {gender_str}")

        emo_pct = analysis.emotion.get(analysis.dominant_emotion, 0.0)
        lines.append(f"Emotion: {analysis.dominant_emotion} ({emo_pct:.0f}%)")
        if analysis.emotion:
            lines.append(f"  {_top_k_summary(analysis.emotion, 3)}")

        race_pct = analysis.race.get(analysis.dominant_race, 0.0)
        lines.append(f"Race: {analysis.dominant_race} ({race_pct:.0f}%)")
        if analysis.race:
            lines.append(f"  {_top_k_summary(analysis.race, 3)}")
    elif face.error is not None:
        lines.append(f"Error: {face.error[:42]}")

    return lines


def _face_color(face: FaceResult) -> tuple[int, int, int]:
    if face.detection.spoof is not None and not face.detection.spoof[0]:
        return BOX_COLOR_SPOOF
    if face.verification is not None and not face.verification.verified:
        return BOX_COLOR_UNVERIFIED
    return BOX_COLOR_VERIFIED


def _draw_overlay_panel(
    frame: MatLike,
    box: tuple[int, int, int, int],
    lines: list[str],
    color: tuple[int, int, int],
) -> None:
    frame_h, frame_w = frame.shape[:2]
    font = cv2.FONT_HERSHEY_SIMPLEX
    font_scale = 0.45
    pad = 8
    line_gap = 6

    sizes = [cv2.getTextSize(line, font, font_scale, 1)[0] for line in lines]
    line_h = max((sz[1] for sz in sizes), default=12)
    panel_w = min(frame_w - 16, max((sz[0] for sz in sizes), default=120) + 2 * pad)
    panel_h = len(lines) * line_h + max(0, len(lines) - 1) * line_gap + 2 * pad

    x, y, w, _h = box
    if x + w + 8 + panel_w <= frame_w:
        px, py = x + w + 8, y
    elif x - 8 - panel_w >= 0:
        px, py = x - 8 - panel_w, y
    else:
        px, py = x + 6, y + 6

    px = max(8, min(px, frame_w - panel_w - 8))
    py = max(8, min(py, frame_h - panel_h - 8))

    overlay = frame.copy()
    cv2.rectangle(overlay, (px, py), (px + panel_w, py + panel_h), PANEL_BG, -1)
    cv2.addWeighted(overlay, 0.72, frame, 0.28, 0, dst=frame)
    cv2.rectangle(frame, (px, py), (px + panel_w, py + panel_h), color, 1)

    ty = py + pad + line_h
    for idx, line in enumerate(lines):
        text_color = color if idx == 0 else TEXT_COLOR
        cv2.putText(
            frame,
            line,
            (px + pad, ty),
            font,
            font_scale,
            text_color,
            1,
            cv2.LINE_AA,
        )
        ty += line_h + line_gap


def draw_faces(frame: MatLike, faces: list[FaceResult]) -> None:
    """Draw face bounding boxes, landmarks, and DeepFace attribute overlays."""
    for face in faces:
        x, y, w, h = face.detection.box
        color = _face_color(face)
        cv2.rectangle(frame, (x, y), (x + w, y + h), color, 2)
        for pt in face.detection.landmarks:
            cv2.circle(frame, pt, 3, LANDMARK_COLOR, -1)
        lines = _build_overlay_lines(face)
        _draw_overlay_panel(frame, face.detection.box, lines, color)


def main() -> None:
    """Run the threaded webcam capture and DeepFace overlay loop."""
    ref_embedding = load_reference_embedding(REFERENCE_IMAGE)
    lock = threading.Lock()
    latest_frame: MatLike | None = None
    latest_faces: list[FaceResult] = []
    stop_event = threading.Event()

    def detection_worker() -> None:
        nonlocal latest_faces
        while not stop_event.is_set():
            with lock:
                frame_copy = None if latest_frame is None else latest_frame.copy()

            if frame_copy is None:
                time.sleep(0.5)
                continue

            valid_faces = analyze_frame(frame_copy, ref_embedding)
            with lock:
                latest_faces = valid_faces

    cap = cv2.VideoCapture(0)
    if not cap.isOpened():
        raise CameraOpenError

    worker = threading.Thread(target=detection_worker, daemon=True)
    worker.start()

    try:
        while True:
            ret, frame = cap.read()
            if not ret:
                break

            with lock:
                latest_frame = frame
                faces_to_draw = list(latest_faces)

            draw_faces(frame, faces_to_draw)
            cv2.imshow("DeepFace Live", frame)

            if cv2.waitKey(1) & 0xFF == ord("q"):
                break
    finally:
        stop_event.set()
        worker.join(timeout=2)
        cap.release()
        cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
