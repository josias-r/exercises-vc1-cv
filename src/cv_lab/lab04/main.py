import threading
import time

import cv2
from deepface import DeepFace

LANDMARK_KEYS = ("left_eye", "right_eye", "nose", "mouth_left", "mouth_right")

lock = threading.Lock()
latest_frame = None
latest_faces = []
stop_event = threading.Event()


def detection_worker():
    global latest_faces

    while not stop_event.is_set():
        with lock:
            frame_copy = None if latest_frame is None else latest_frame.copy()

        if frame_copy is None:
            time.sleep(0.01)
            continue

        faces = DeepFace.extract_faces(
            img_path=frame_copy,
            detector_backend="yunet",
            enforce_detection=False,
        )

        valid_faces = [f for f in faces if f.get("confidence", 0) > 0]

        with lock:
            latest_faces = valid_faces


cap = cv2.VideoCapture(0)
if not cap.isOpened():
    raise RuntimeError("Could not open webcam.")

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

        for face in faces_to_draw:
            area = face["facial_area"]
            x, y, w, h = area["x"], area["y"], area["w"], area["h"]

            cv2.rectangle(frame, (x, y), (x + w, y + h), (255, 255, 255), 1)

            for key in LANDMARK_KEYS:
                point = area.get(key)
                if point is not None:
                    cv2.circle(
                        frame, (int(point[0]), int(point[1])), 2, (0, 0, 255), -1
                    )

        cv2.imshow("RetinaFace Live (Threaded)", frame)

        if cv2.waitKey(1) & 0xFF == ord("q"):
            break
finally:
    stop_event.set()
    worker.join(timeout=2)
    cap.release()
    cv2.destroyAllWindows()
