"""AI River Watch - prototipe pengukuran tinggi air berwarna (OpenCV).

Mode demo menggunakan gambar sintetis, bukan kondisi sungai sungguhan.
Mode kamera menggunakan ROI yang dipilih pengguna dan skala 0..N cm yang
harus benar-benar terlihat pada bidang ROI sebelum hasil dianggap valid.

Jalankan:
    python detect_water_level.py --demo
    python detect_water_level.py --camera --height-cm 20

Tombol: Q keluar; R pilih ulang ROI (mode webcam).
"""
from __future__ import annotations

import argparse
import csv
from datetime import datetime
from pathlib import Path
import time

import cv2
import numpy as np

WINDOW = "AI River Watch - Prototipe"
DATA_DIR = Path(__file__).resolve().parent / "data"
CSV_PATH = DATA_DIR / "riwayat_pembacaan.csv"


def water_mask(bgr: np.ndarray) -> np.ndarray:
    """Mask biru/cyan, hanya cocok untuk air yang sengaja diwarnai biru."""
    hsv = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV)
    # HSV OpenCV: Hue 0-179. Blue/cyan ~85-135; sengaja cukup jenuh.
    mask = cv2.inRange(hsv, np.array([85, 65, 45]), np.array([135, 255, 255]))
    kernel = np.ones((3, 3), dtype=np.uint8)
    return cv2.morphologyEx(mask, cv2.MORPH_OPEN, kernel)


def measure_blue_water(roi: np.ndarray, height_cm: float):
    """Cari permukaan air dari segmen biru kontinu sampai dasar ROI.

    Mengembalikan (cm, y_relative, confidence) atau (None, None, confidence).
    Ini *bukan* model AI dan bukan detektor air bening universal.
    """
    if roi.size == 0 or roi.shape[0] < 40 or roi.shape[1] < 20:
        return None, None, 0.0
    mask = water_mask(roi)
    h, w = mask.shape
    # Abaikan ujung kiri-kanan agar dinding wadah/penggaris tidak mengganggu.
    x0, x1 = int(w * 0.15), max(int(w * 0.85), int(w * 0.15) + 1)
    fraction = (mask[:, x0:x1] > 0).mean(axis=1)
    is_blue = fraction >= 0.55
    # Permukaan harus tersambung dengan dasar (toleransi garis horizontal kecil).
    bottom_window = is_blue[max(0, h - 12):]
    if bottom_window.mean() < 0.65:
        return None, None, float(bottom_window.mean())
    y = h - 1
    misses = 0
    while y >= 0:
        if not is_blue[y]:
            misses += 1
            if misses > 3:
                break
        else:
            misses = 0
        y -= 1
    surface_y = max(0, y + misses + 1)
    # Validasi: air tidak memenuhi semua ROI dan setidaknya 3% tingginya.
    if surface_y <= 2 or surface_y >= int(h * .97):
        return None, None, 0.0
    segment_fraction = fraction[surface_y:]
    confidence = float(np.mean(segment_fraction)) if len(segment_fraction) else 0.0
    if confidence < 0.55:
        return None, None, confidence
    cm = (h - surface_y) / h * height_cm
    return round(cm, 1), surface_y, round(confidence, 2)


def demo_frame(t: float, height_cm: float):
    """Buat wadah virtual yang volumenya berubah naik turun."""
    canvas = np.full((640, 960, 3), (242, 247, 249), dtype=np.uint8)
    cv2.putText(canvas, "WADAH VIRTUAL - BUKAN PEMBACAAN KAMERA", (120, 65),
                cv2.FONT_HERSHEY_SIMPLEX, 0.75, (50, 65, 70), 2)
    # ROI sengaja sesuai area 0..height_cm; air biru pada bagian bawah.
    x, y, w, h = 330, 140, 280, 380
    level_cm = 3 + (height_cm - 6) * (0.5 + 0.5 * np.sin(t * 0.65))
    top = y + int(h * (1 - level_cm / height_cm))
    cv2.rectangle(canvas, (x, y), (x + w, y + h), (225, 240, 248), -1)
    cv2.rectangle(canvas, (x + 2, top), (x + w - 2, y + h - 1), (225, 145, 35), -1)  # BGR biru
    cv2.rectangle(canvas, (x, y), (x + w, y + h), (70, 95, 110), 3)
    for v in range(0, int(height_cm) + 1, 5):
        py = y + int(h * (1 - v / height_cm))
        cv2.line(canvas, (x - 16, py), (x - 3, py), (50, 60, 70), 2)
        cv2.putText(canvas, f"{v} cm", (x - 90, py + 6),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.5, (50, 60, 70), 1)
    return canvas, (x, y, w, h)


def record(value: float, confidence: float, mode: str):
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    first = not CSV_PATH.exists()
    with CSV_PATH.open("a", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        if first:
            writer.writerow(["timestamp_local", "mode", "height_cm", "confidence"])
        writer.writerow([datetime.now().isoformat(timespec="seconds"), mode, value, confidence])


def parse_args():
    p = argparse.ArgumentParser(description="AI River Watch - prototipe deteksi air berwarna")
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--demo", action="store_true", help="uji wadah virtual tanpa alat")
    mode.add_argument("--camera", action="store_true", help="uji webcam setelah alat siap")
    p.add_argument("--height-cm", type=float, default=30.0,
                   help="jarak riil 0 cm ke titik skala atas, default 30 cm")
    p.add_argument("--camera-index", type=int, default=0)
    p.add_argument("--save-interval", type=float, default=2.0, help="interval CSV (detik)")
    args = p.parse_args()
    if args.height_cm <= 0 or args.save_interval <= 0:
        p.error("--height-cm dan --save-interval harus > 0")
    return args


def main():
    args = parse_args()
    capture = None
    roi_box = None
    if args.camera:
        capture = cv2.VideoCapture(args.camera_index, cv2.CAP_DSHOW)
        if not capture.isOpened():
            capture = cv2.VideoCapture(args.camera_index)
        if not capture.isOpened():
            raise SystemExit("Kamera tidak dapat dibuka. Periksa izin kamera dan aplikasi lain.")
        print("Pilih area (ROI) antara garis 0 cm dan titik skala atas lalu ENTER/SPACE.")
        ok, first_frame = capture.read()
        if not ok:
            capture.release()
            raise SystemExit("Kamera terbuka tetapi tidak mengirim frame.")
        # Frame asli tidak dicerminkan sehingga titik skala fisik tidak tertukar.
        roi_box = tuple(map(int, cv2.selectROI(WINDOW, first_frame, False, False)))
        if roi_box[2] <= 0 or roi_box[3] <= 0:
            capture.release()
            cv2.destroyAllWindows()
            raise SystemExit("Area ROI belum dipilih.")
    last_saved = 0.0
    started = time.monotonic()
    print("Tekan Q untuk keluar." + (" Tekan R untuk memilih ulang ROI." if args.camera else ""))
    try:
        while True:
            if args.demo:
                frame, roi_box = demo_frame(time.monotonic() - started, args.height_cm)
            else:
                ok, frame = capture.read()
                if not ok:
                    print("Frame kamera gagal dibaca; menghentikan pengukuran.")
                    break
            x, y, w, h = roi_box
            view = frame[y:y + h, x:x + w]
            value, surface_y, confidence = measure_blue_water(view, args.height_cm)
            cv2.rectangle(frame, (x, y), (x+w, y+h), (10, 115, 190), 2)
            if value is not None:
                sy = y + surface_y
                cv2.line(frame, (x, sy), (x+w, sy), (10, 20, 220), 2)
                label = f"TINGGI AIR: {value:.1f} cm | keyakinan: {confidence:.0%}"
                if time.monotonic() - last_saved >= args.save_interval:
                    record(value, confidence, "demo" if args.demo else "camera")
                    last_saved = time.monotonic()
            else:
                label = "PEMBACAAN TIDAK VALID - periksa warna, ROI, dan cahaya"
            cv2.rectangle(frame, (0, frame.shape[0] - 62),
                          (frame.shape[1], frame.shape[0]), (30, 40, 45), -1)
            font_scale = 0.62 if frame.shape[1] > 800 else 0.45
            cv2.putText(frame, label, (15, frame.shape[0] - 25),
                        cv2.FONT_HERSHEY_SIMPLEX, font_scale, (255, 255, 255), 2)
            cv2.imshow(WINDOW, frame)
            key = cv2.waitKey(30) & 0xFF
            if key in (ord("q"), 27):
                break
            if key == ord("r") and args.camera:
                roi_box = tuple(map(int, cv2.selectROI(WINDOW, frame, False, False)))
                if roi_box[2] <= 0 or roi_box[3] <= 0:
                    print("ROI tidak dipilih; silakan coba lagi.")
                    break
    finally:
        if capture is not None:
            capture.release()
        cv2.destroyAllWindows()
    print("Riwayat pembacaan valid:", CSV_PATH)


if __name__ == "__main__":
    main()
