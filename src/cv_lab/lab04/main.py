"""Static DeepFace attribute analysis and verification ranking across references."""

from __future__ import annotations

import logging
from dataclasses import dataclass, replace
from pathlib import Path
from typing import TYPE_CHECKING, cast

import cv2
import numpy as np
from deepface import DeepFace  # pyright: ignore[reportMissingTypeStubs]

if TYPE_CHECKING:
    from cv2.typing import MatLike

logger = logging.getLogger(__name__)

SCRIPT_DIR = Path(__file__).parent
REFERENCES_DIR = SCRIPT_DIR / "references"
ME_DIR = REFERENCES_DIR / "me"
OTHER_DIR = REFERENCES_DIR / "other"

DETECTOR_BACKENDS = ("yunet", "retinaface")
RECOGNITION_MODELS = ("VGG-Face", "ArcFace")
IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}
LANDMARK_KEYS = ("left_eye", "right_eye", "nose", "mouth_left", "mouth_right")

CANVAS_BG = (18, 18, 22)
CARD_BG = (28, 30, 36)
THUMB_BG = (14, 15, 19)
DIVIDER_COLOR = (68, 72, 84)
COLOR_REF = (235, 195, 70)
COLOR_OTHER = (205, 155, 230)
COLOR_MATCH = (80, 215, 100)
COLOR_NO_MATCH = (75, 85, 235)
COLOR_NO_FACE = (120, 122, 132)
COLOR_LANDMARK = (0, 220, 255)
COLOR_TEXT = (240, 240, 244)
COLOR_MUTED = (165, 168, 178)

HEADER_H = 56
ROW_H = 250
ROW_GAP = 14
ATTR_W = 295
REF_W = 180
TILE_W = 160
TILE_GAP = 8
DIVIDER_W = 18
OTHER_SECTION_H = 38
OTHER_ROW_H = 225
OTHER_COLS = 6
OTHER_GAP = 10
MARGIN = 16

RACE_ALIASES = {
    "middle eastern": "mid-east",
    "latino hispanic": "latino",
}


class ImageLoadError(FileNotFoundError):
    """Raised when an image file cannot be read by OpenCV."""

    def __init__(self, path: Path) -> None:
        """Initialize the error with the unreadable image path."""
        msg = f"Could not load image: {path}"
        super().__init__(msg)


@dataclass(frozen=True)
class RunConfig:
    """Detector and recognition model combination for one overview image."""

    detector: str
    model: str


@dataclass
class FaceDetection:
    """Detected bounding box, landmarks, crop, and optional anti-spoofing."""

    box: tuple[int, int, int, int]
    confidence: float
    landmarks: list[tuple[int, int]]
    crop: MatLike
    spoof: tuple[bool, float] | None = None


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
class AnalyzedImage:
    """Cached DeepFace detection, attributes, and embedding for one image."""

    name: str
    group: str
    image: MatLike
    detection: FaceDetection | None
    analysis: AttributeResult | None
    embedding: list[float] | None


@dataclass
class RankedCandidate:
    """Verification comparison of one candidate image against a reference."""

    candidate: AnalyzedImage
    verified: bool | None
    distance: float | None
    threshold: float | None
    confidence: float | None
    metric: str | None


def list_images(directory: Path) -> list[Path]:
    """Return sorted image file paths inside a directory."""
    if not directory.exists():
        return []
    return sorted(
        path
        for path in directory.iterdir()
        if path.is_file() and path.suffix.lower() in IMAGE_EXTS
    )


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
        crop=cast("MatLike", raw_face["face"]),
        spoof=spoof,
    )


def _to_float_scores(raw_scores: object) -> dict[str, float]:
    mapping = cast("dict[str, float]", raw_scores or {})
    return {label: float(val) for label, val in mapping.items()}


def _analyze_attributes(face_crop: MatLike) -> AttributeResult | None:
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
    if not raw_analysis:
        return None
    first = raw_analysis[0]
    return AttributeResult(
        age=float(cast("float", first.get("age", 0.0))),
        dominant_gender=str(first.get("dominant_gender", "?")),
        gender=_to_float_scores(first.get("gender")),
        dominant_emotion=str(first.get("dominant_emotion", "?")),
        emotion=_to_float_scores(first.get("emotion")),
        dominant_race=str(first.get("dominant_race", "?")),
        race=_to_float_scores(first.get("race")),
    )


def analyze_image(path: Path, group: str, detector: str) -> AnalyzedImage:
    """Load an image and extract its primary face and attributes."""
    img = cv2.imread(str(path))
    if img is None:
        raise ImageLoadError(path)

    raw_faces = cast(
        "list[dict[str, object]]",
        DeepFace.extract_faces(
            img_path=img,
            detector_backend=detector,
            enforce_detection=False,
            color_face="bgr",
            normalize_face=False,
            anti_spoofing=True,
        ),
    )
    valid_faces = [
        face
        for face in raw_faces
        if float(cast("float", face.get("confidence", 0.0))) > 0
        and cast("MatLike", face["face"]).size > 0
    ]
    if not valid_faces:
        return AnalyzedImage(
            name=path.name,
            group=group,
            image=img,
            detection=None,
            analysis=None,
            embedding=None,
        )

    best_raw = max(
        valid_faces,
        key=lambda face: (
            int(cast("dict[str, float]", face["facial_area"])["w"])
            * int(cast("dict[str, float]", face["facial_area"])["h"])
        ),
    )
    detection = _parse_detection(best_raw)
    analysis = _analyze_attributes(detection.crop)

    return AnalyzedImage(
        name=path.name,
        group=group,
        image=img,
        detection=detection,
        analysis=analysis,
        embedding=None,
    )


def attach_embeddings(
    items: list[AnalyzedImage],
    model: str,
) -> list[AnalyzedImage]:
    """Compute recognition embeddings on already-extracted face crops."""
    embedded: list[AnalyzedImage] = []
    for item in items:
        if item.detection is None:
            embedded.append(replace(item, embedding=None))
            continue

        reps = cast(
            "list[dict[str, object]]",
            DeepFace.represent(
                img_path=item.detection.crop,
                model_name=model,
                detector_backend="skip",
                enforce_detection=False,
                align=False,
            ),
        )
        embedding: list[float] | None = None
        if reps:
            raw_emb = cast("list[float]", reps[0]["embedding"])
            embedding = [float(val) for val in raw_emb]
        embedded.append(replace(item, embedding=embedding))
    return embedded


def rank_candidates(
    ref: AnalyzedImage,
    pool: list[AnalyzedImage],
    model: str,
) -> list[RankedCandidate]:
    """Verify and rank all other images in the pool against a reference image."""
    ranked: list[RankedCandidate] = []
    for cand in pool:
        if cand is ref:
            continue
        if ref.embedding is None or cand.embedding is None:
            ranked.append(
                RankedCandidate(
                    candidate=cand,
                    verified=None,
                    distance=None,
                    threshold=None,
                    confidence=None,
                    metric=None,
                ),
            )
            continue

        ver = DeepFace.verify(  # pyright: ignore[reportUnknownMemberType]
            img1_path=ref.embedding,
            img2_path=cand.embedding,
            model_name=model,
            silent=True,
        )
        ranked.append(
            RankedCandidate(
                candidate=cand,
                verified=bool(ver.get("verified")),
                distance=float(ver.get("distance", 0.0)),
                threshold=float(ver.get("threshold", 0.0)),
                confidence=float(ver.get("confidence", 0.0)),
                metric=str(ver.get("similarity_metric", "cosine")),
            ),
        )

    ranked.sort(
        key=lambda item: (
            item.distance is None,
            item.distance if item.distance is not None else float("inf"),
            item.candidate.name,
        ),
    )
    return ranked


def _short_label(label: str) -> str:
    return RACE_ALIASES.get(label, label)


def _top_k_line(scores: dict[str, float], k: int = 3) -> str:
    top = sorted(scores.items(), key=lambda item: item[1], reverse=True)[:k]
    return "  " + " | ".join(f"{_short_label(lbl)} {val:.0f}%" for lbl, val in top)


def _draw_text(
    canvas: MatLike,
    text: str,
    pos: tuple[int, int],
    scale: float = 0.42,
    color: tuple[int, int, int] = COLOR_TEXT,
) -> None:
    cv2.putText(
        canvas,
        text,
        pos,
        cv2.FONT_HERSHEY_SIMPLEX,
        scale,
        color,
        1,
        cv2.LINE_AA,
    )


def _build_attr_rows(
    item: AnalyzedImage,
    config: RunConfig,
    top_k: int = 3,
) -> list[tuple[str, tuple[int, int, int]]]:
    rows: list[tuple[str, tuple[int, int, int]]] = []
    if item.detection is None:
        rows.append(("Face: NO FACE DETECTED", COLOR_NO_MATCH))
    else:
        det = item.detection
        rows.append((f"Det ({config.detector}): {det.confidence:.2f}", COLOR_TEXT))
        if det.spoof is not None:
            spoof_ok = det.spoof[0]
            spoof_label = "REAL" if spoof_ok else "SPOOF"
            spoof_color = COLOR_MATCH if spoof_ok else COLOR_NO_MATCH
            rows.append((f"Spoof: {spoof_label} ({det.spoof[1]:.2f})", spoof_color))

    if item.analysis is not None:
        ana = item.analysis
        g_pct = ana.gender.get(ana.dominant_gender, 0.0)
        e_pct = ana.emotion.get(ana.dominant_emotion, 0.0)
        r_pct = ana.race.get(ana.dominant_race, 0.0)
        rows.extend(
            [
                (f"Age: {ana.age:.0f} yrs", COLOR_TEXT),
                (f"Gender: {ana.dominant_gender} ({g_pct:.0f}%)", COLOR_TEXT),
                (f"Emotion: {ana.dominant_emotion} ({e_pct:.0f}%)", COLOR_TEXT),
                (_top_k_line(ana.emotion, top_k), COLOR_MUTED),
                (
                    f"Race: {_short_label(ana.dominant_race)} ({r_pct:.0f}%)",
                    COLOR_TEXT,
                ),
                (_top_k_line(ana.race, top_k), COLOR_MUTED),
            ],
        )

    if item.embedding is not None:
        rows.append(
            (f"Embed: {config.model} ({len(item.embedding)}d)", COLOR_MUTED),
        )
    return rows


def _draw_attr_card(
    canvas: MatLike,
    ref: AnalyzedImage,
    rect: tuple[int, int, int, int],
    config: RunConfig,
) -> None:
    rx, ry, rw, rh = rect
    cv2.rectangle(canvas, (rx, ry), (rx + rw, ry + rh), CARD_BG, -1)
    cv2.rectangle(canvas, (rx, ry), (rx + rw, ry + rh), COLOR_REF, 1)
    cv2.rectangle(canvas, (rx, ry), (rx + rw, ry + 4), COLOR_REF, -1)

    stem = Path(ref.name).stem
    _draw_text(canvas, f"DEEPFACE: me/{stem}", (rx + 10, ry + 24), 0.48, COLOR_REF)

    ty = ry + 48
    for line, color in _build_attr_rows(ref, config, top_k=3):
        _draw_text(canvas, line, (rx + 10, ty), 0.40, color)
        ty += 21


def _draw_other_card(
    canvas: MatLike,
    item: AnalyzedImage,
    rect: tuple[int, int, int, int],
    config: RunConfig,
) -> None:
    rx, ry, rw, rh = rect
    accent = COLOR_OTHER if item.detection is not None else COLOR_NO_FACE
    cv2.rectangle(canvas, (rx, ry), (rx + rw, ry + rh), CARD_BG, -1)
    cv2.rectangle(canvas, (rx, ry), (rx + rw, ry + rh), accent, 1)
    cv2.rectangle(canvas, (rx, ry), (rx + rw, ry + 24), accent, -1)

    stem = Path(item.name).stem
    _draw_text(canvas, f"other/{stem}", (rx + 8, ry + 17), 0.44, (16, 18, 22))

    thumb_w = 132
    thumb_rect = (rx + 8, ry + 32, thumb_w, rh - 40)
    _draw_fitted_thumb(canvas, item, thumb_rect, accent)

    tx = rx + thumb_w + 18
    ty = ry + 48
    for line, color in _build_attr_rows(item, config, top_k=2):
        _draw_text(canvas, line, (tx, ty), 0.37, color)
        ty += 19


def _draw_fitted_thumb(
    canvas: MatLike,
    item: AnalyzedImage,
    rect: tuple[int, int, int, int],
    box_color: tuple[int, int, int],
) -> None:
    tx, ty, tw, th = rect
    cv2.rectangle(canvas, (tx, ty), (tx + tw, ty + th), THUMB_BG, -1)

    img_h, img_w = item.image.shape[:2]
    scale = min(tw / img_w, th / img_h)
    new_w = max(1, round(img_w * scale))
    new_h = max(1, round(img_h * scale))
    resized = cv2.resize(item.image, (new_w, new_h), interpolation=cv2.INTER_AREA)

    ox = tx + (tw - new_w) // 2
    oy = ty + (th - new_h) // 2
    canvas[oy : oy + new_h, ox : ox + new_w] = resized

    if item.detection is None:
        return

    bx, by, bw, bh = item.detection.box
    sx1, sy1 = round(ox + bx * scale), round(oy + by * scale)
    sx2, sy2 = round(ox + (bx + bw) * scale), round(oy + (by + bh) * scale)
    cv2.rectangle(canvas, (sx1, sy1), (sx2, sy2), box_color, 2)
    for lx, ly in item.detection.landmarks:
        pt = (round(ox + lx * scale), round(oy + ly * scale))
        cv2.circle(canvas, pt, 2, COLOR_LANDMARK, -1)


def _draw_tile(
    canvas: MatLike,
    item: AnalyzedImage,
    rect: tuple[int, int, int, int],
    header_footer: tuple[str, list[tuple[str, tuple[int, int, int]]]],
    border_color: tuple[int, int, int],
) -> None:
    tx, ty, tw, th = rect
    header_text, footer_lines = header_footer
    cv2.rectangle(canvas, (tx, ty), (tx + tw, ty + th), CARD_BG, -1)
    cv2.rectangle(canvas, (tx, ty), (tx + tw, ty + th), border_color, 2)
    cv2.rectangle(canvas, (tx, ty), (tx + tw, ty + 24), border_color, -1)
    _draw_text(canvas, header_text, (tx + 6, ty + 17), 0.42, (16, 18, 22))

    thumb_rect = (tx + 6, ty + 30, tw - 12, th - 84)
    _draw_fitted_thumb(canvas, item, thumb_rect, border_color)

    fy = ty + th - 36
    for text, color in footer_lines:
        _draw_text(canvas, text, (tx + 7, fy), 0.38, color)
        fy += 15


def _candidate_tile_meta(
    rank_idx: int,
    cand: RankedCandidate,
) -> tuple[str, list[tuple[str, tuple[int, int, int]]], tuple[int, int, int]]:
    item = cand.candidate
    stem = Path(item.name).stem[:11]
    header = f"#{rank_idx} {stem} [{item.group}]"

    if cand.verified is None or cand.distance is None or cand.threshold is None:
        footer = [
            ("NO FACE", COLOR_NO_FACE),
            (f"group: {item.group}", COLOR_MUTED),
        ]
        return header, footer, COLOR_NO_FACE

    border = COLOR_MATCH if cand.verified else COLOR_NO_MATCH
    status = "MATCH" if cand.verified else "NO MATCH"
    conf = cand.confidence or 0.0
    spoof_tag = ""
    if item.detection is not None and item.detection.spoof is not None:
        spoof_tag = "REAL" if item.detection.spoof[0] else "SPOOF"
    footer = [
        (f"{status} {conf:.0f}% | {spoof_tag}", border),
        (f"cos: {cand.distance:.3f} / {cand.threshold:.3f}", COLOR_TEXT),
    ]
    return header, footer, border


def _draw_header(canvas: MatLike, canvas_w: int, config: RunConfig) -> None:
    title = (
        f"DeepFace Reference Ranking  |  Detector: {config.detector}"
        f"  |  Model: {config.model} (cosine)"
    )
    _draw_text(canvas, title, (MARGIN, 34), 0.62, COLOR_TEXT)

    legend = [
        ("REF", COLOR_REF),
        ("OTHER", COLOR_OTHER),
        ("MATCH", COLOR_MATCH),
        ("NO MATCH", COLOR_NO_MATCH),
        ("NO FACE", COLOR_NO_FACE),
    ]
    lx = canvas_w - MARGIN - 430
    for label, color in legend:
        cv2.rectangle(canvas, (lx, 20), (lx + 14, 34), color, -1)
        _draw_text(canvas, label, (lx + 20, 32), 0.42, COLOR_MUTED)
        lx += len(label) * 9 + 34


def _draw_other_section(
    canvas: MatLike,
    other_items: list[AnalyzedImage],
    start_y: int,
    config: RunConfig,
) -> None:
    canvas_w = int(canvas.shape[1])
    cv2.line(
        canvas,
        (MARGIN, start_y + 6),
        (canvas_w - MARGIN, start_y + 6),
        DIVIDER_COLOR,
        2,
    )
    _draw_text(
        canvas,
        f"OTHER IMAGES  |  DeepFace Attribute Summary ({config.detector})",
        (MARGIN, start_y + 28),
        0.54,
        COLOR_OTHER,
    )

    cols = min(OTHER_COLS, len(other_items))
    usable_w = canvas_w - 2 * MARGIN
    card_w = (usable_w - (cols - 1) * OTHER_GAP) // cols
    grid_y = start_y + OTHER_SECTION_H

    for idx, item in enumerate(other_items):
        row = idx // OTHER_COLS
        col = idx % OTHER_COLS
        cx = MARGIN + col * (card_w + OTHER_GAP)
        cy = grid_y + row * (OTHER_ROW_H + ROW_GAP)
        _draw_other_card(canvas, item, (cx, cy, card_w, OTHER_ROW_H), config)


def render_results_canvas(
    rows: list[tuple[AnalyzedImage, list[RankedCandidate]]],
    other_items: list[AnalyzedImage],
    config: RunConfig,
) -> MatLike:
    """Render reference rankings and non-reference attribute cards into one image."""
    max_cands = max((len(cands) for _ref, cands in rows), default=0)
    cands_w = max_cands * TILE_W + max(0, max_cands - 1) * TILE_GAP
    canvas_w = 2 * MARGIN + ATTR_W + TILE_GAP + REF_W + DIVIDER_W + cands_w
    me_h = HEADER_H + len(rows) * ROW_H + max(0, len(rows) - 1) * ROW_GAP

    n_other_rows = (
        (len(other_items) + OTHER_COLS - 1) // OTHER_COLS if other_items else 0
    )
    other_h = (
        OTHER_SECTION_H
        + n_other_rows * OTHER_ROW_H
        + max(0, n_other_rows - 1) * ROW_GAP
        if n_other_rows
        else 0
    )
    extra_gap = ROW_GAP if other_h else 0
    canvas_h = me_h + extra_gap + other_h + MARGIN
    canvas = np.full((canvas_h, canvas_w, 3), CANVAS_BG, dtype=np.uint8)
    _draw_header(canvas, canvas_w, config)

    for row_idx, (ref, cands) in enumerate(rows):
        ry = HEADER_H + row_idx * (ROW_H + ROW_GAP)
        _draw_attr_card(canvas, ref, (MARGIN, ry, ATTR_W, ROW_H), config)

        ref_x = MARGIN + ATTR_W + TILE_GAP
        ref_stem = Path(ref.name).stem[:14]
        ref_spoof = ""
        if ref.detection is not None and ref.detection.spoof is not None:
            ref_spoof = f" | {'REAL' if ref.detection.spoof[0] else 'SPOOF'}"
        ref_det_line = (
            f"det {ref.detection.confidence:.2f}{ref_spoof}"
            if ref.detection is not None
            else "NO FACE"
        )
        ref_footer = [("REFERENCE (me)", COLOR_REF), (ref_det_line, COLOR_MUTED)]
        _draw_tile(
            canvas,
            ref,
            (ref_x, ry, REF_W, ROW_H),
            (f"REF: {ref_stem}", ref_footer),
            COLOR_REF,
        )

        div_x = ref_x + REF_W + DIVIDER_W // 2
        cv2.line(canvas, (div_x, ry + 8), (div_x, ry + ROW_H - 8), DIVIDER_COLOR, 2)

        cx = ref_x + REF_W + DIVIDER_W
        for rank_idx, cand in enumerate(cands, start=1):
            header, footer, border = _candidate_tile_meta(rank_idx, cand)
            _draw_tile(
                canvas,
                cand.candidate,
                (cx, ry, TILE_W, ROW_H),
                (header, footer),
                border,
            )
            cx += TILE_W + TILE_GAP

    if other_items:
        _draw_other_section(canvas, other_items, me_h + ROW_GAP, config)

    return canvas


def main() -> None:
    """Run all detector x recognition model combinations and save each result."""
    logging.basicConfig(level=logging.INFO, format="%(message)s")

    me_paths = list_images(ME_DIR)
    other_paths = list_images(OTHER_DIR)
    if not me_paths:
        logger.warning("No images found in %s", ME_DIR)
        return

    for detector in DETECTOR_BACKENDS:
        me_base = [analyze_image(path, "me", detector) for path in me_paths]
        other_base = [analyze_image(path, "other", detector) for path in other_paths]

        for model in RECOGNITION_MODELS:
            config = RunConfig(detector=detector, model=model)
            me_embedded = attach_embeddings(me_base, model)
            other_embedded = attach_embeddings(other_base, model)
            pool = me_embedded + other_embedded

            rows = [(ref, rank_candidates(ref, pool, model)) for ref in me_embedded]
            out_path = SCRIPT_DIR / f"results_{detector}_{model.lower()}.png"
            canvas = render_results_canvas(rows, other_embedded, config)
            cv2.imwrite(str(out_path), canvas)

            matches = sum(1 for _r, cands in rows for c in cands if c.verified is True)
            logger.info(
                "[%s + %s] total matches=%d -> saved %s",
                detector,
                model,
                matches,
                out_path.name,
            )


if __name__ == "__main__":
    main()
