"""AI River Watch: experimental clear-water line detector (not a safety sensor).

Uses an empty-container reference image and compares it against each frame.
The container/camera must remain fixed between reference and measurement.
Calibration: selected ROI top = --height-cm; ROI bottom = 0 cm.

Modes:
  python detect_clear_water.py --synthetic
  python detect_clear_water.py --camera --height-cm 20

Camera: R = reselect ROI, B = capture EMPTY baseline, Q = quit.
IMPORTANT: a measurement is valid only if physical calibration and visual
verification agree. Without a clear optical boundary, no result is guaranteed.
"""
from __future__ import annotations

import argparse
import csv
from datetime import datetime
from pathlib import Path
import time

import cv2
import numpy as np

TITLE = 'AI River Watch | Air Bening (eksperimen)'


def smooth_rows(values: np.ndarray, kernel: int = 9) -> np.ndarray:
    return cv2.GaussianBlur(values.astype(np.float32).reshape(-1, 1), (1, kernel), 0).ravel()


def detect_clear_water(frame_roi: np.ndarray, empty_roi: np.ndarray, height_cm: float):
    """Return (height_cm | None, row | None, diagnostic_score).

    Difference-from-empty is used to find a horizontal transition. The score
    is heuristic, NOT a calibrated probability/confidence percentage.
    """
    if frame_roi.shape != empty_roi.shape or frame_roi.ndim != 3:
        return None, None, 0.0
    h, w = frame_roi.shape[:2]
    if h < 90 or w < 70:
        return None, None, 0.0

    # Crop side walls and ruler. Apply mild blur to suppress sensor noise.
    x0, x1 = int(w * 0.18), int(w * 0.82)
    current = cv2.GaussianBlur(frame_roi[:, x0:x1], (5, 5), 0)
    baseline = cv2.GaussianBlur(empty_roi[:, x0:x1], (5, 5), 0)
    current_lab = cv2.cvtColor(current, cv2.COLOR_BGR2LAB).astype(np.float32)
    base_lab = cv2.cvtColor(baseline, cv2.COLOR_BGR2LAB).astype(np.float32)
    # Visual change caused by refraction / lighting. Use brightness + weak color.
    delta = np.abs(current_lab - base_lab)
    row_change = np.mean(delta[:, :, 0] + 0.20 * delta[:, :, 1] + 0.20 * delta[:, :, 2], axis=1)
    row_change = smooth_rows(row_change, 9)

    margin = max(12, int(h * 0.08))
    window = max(9, int(h * 0.07))
    candidates = np.arange(margin + window, h - margin - window)
    if len(candidates) == 0:
        return None, None, 0.0

    # A flooded section should differ MORE from the empty reference below the line.
    # This specifically rejects most random horizontal edges visible in both frames.
    integral = np.r_[0., np.cumsum(row_change, dtype=np.float64)]
    above = (integral[candidates] - integral[candidates - window]) / window
    below = (integral[candidates + window] - integral[candidates]) / window
    step = below - above

    # Compare larger regions either side to reject very narrow reflections.
    wide = max(window * 2, int(h * 0.13))
    usable = (candidates >= wide + 6) & (candidates < h - wide - 6)
    if not np.any(usable):
        return None, None, 0.0
    cand = candidates[usable]
    # Difference across the image's lower/upper sections.
    upper = (integral[cand] - integral[cand - wide]) / wide
    lower = (integral[cand + wide] - integral[cand]) / wide
    broad = lower - upper
    # Favor a persistent change, not a single bright stripe.
    scores = 0.55 * step[usable] + 0.45 * broad
    best = int(np.argmax(scores))
    row = int(cand[best])
    score = float(scores[best])
    after = float(np.mean(row_change[row + 5:min(h - 5, row + wide)]))
    before = float(np.mean(row_change[max(5, row - wide):row - 5]))

    # Conservative threshold. These are heuristic pixel-difference units.
    if score < 3.0 or after < 5.0 or after < before * 1.7:
        return None, None, score

    cm = float(np.clip((h - 1 - row) / (h - 1) * height_cm, 0.0, height_cm))
    return round(cm, 1), row, score


def synthetic_pair(height_cm: float, fill_cm: float, width=440, height=490):
    """Generate clear-water-like synthetic reference and frame for code tests.
    This DOES NOT validate accuracy on real clear water.
    """
    rng = np.random.default_rng(108)
    x = np.arange(width, dtype=np.float32)[None, :]
    y = np.arange(height, dtype=np.float32)[:, None]
    # Textured gray backdrop, helpful for seeing refractive differences.
    background = np.clip(
        170 + 24 * np.sin(x / 14) + 8 * np.sin(y / 22) +
        rng.normal(0, 1.0, (height, width)), 0, 255
    ).astype(np.uint8)
    empty = cv2.cvtColor(background, cv2.COLOR_GRAY2BGR)
    current = empty.copy()
    line_y = int(round((1 - fill_cm / height_cm) * (height - 1)))
    if line_y < height:
        # Water doesn't have to be blue: approximate refraction/distortion below surface.
        warped = np.roll(empty, 10, axis=1)
        current[line_y:] = cv2.addWeighted(warped[line_y:], 0.90, empty[line_y:], 0.10, 0)
        current[line_y:] = cv2.convertScaleAbs(current[line_y:], alpha=0.94, beta=5)
        cv2.line(current, (10, line_y), (width - 10, line_y), (175, 175, 175), 2)
    return empty, current


def draw_panel(frame, roi, row, measured, score, height_cm, label):
    panel = frame.copy()
    x, y, w, h = roi
    cv2.rectangle(panel, (x, y), (x + w, y + h), (0, 215, 255), 2)
    if row is not None and measured is not None:
        cv2.line(panel, (x + int(.18*w), y + row), (x + int(.82*w), y + row), (0, 0, 255), 2)
    status = f'{measured:.1f} cm' if measured is not None else 'TIDAK TERBACA'
    cv2.rectangle(panel, (0, 0), (min(panel.shape[1], 900), 105), (22, 22, 22), -1)
    cv2.putText(panel, label, (12, 28), cv2.FONT_HERSHEY_SIMPLEX, .62, (255, 255, 255), 2)
    cv2.putText(panel, f'Tinggi: {status} | Skor optik: {score:.1f}', (12, 61),
                cv2.FONT_HERSHEY_SIMPLEX, .63, (130, 255, 130) if measured is not None else (70, 180, 255), 2)
    cv2.putText(panel, f'Skala: 0-{height_cm:g} cm  |  Q keluar  R ROI  B baseline kosong',
                (12, 91), cv2.FONT_HERSHEY_SIMPLEX, .43, (245, 245, 245), 1)
    return panel


def append_csv(path: Path, cm: float, score: float, source: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    is_new = not path.exists()
    with path.open('a', newline='', encoding='utf-8') as stream:
        writer = csv.writer(stream)
        if is_new:
            writer.writerow(['waktu_lokal', 'tinggi_cm', 'skor_optik', 'mode'])
        writer.writerow([datetime.now().isoformat(timespec='seconds'), f'{cm:.1f}', f'{score:.2f}', source])


def run_synthetic(height_cm: float, log_csv: bool):
    print('MODE SINTETIS: menguji algoritma, bukan air galon sungguhan.')
    path = Path(__file__).resolve().parent / 'data' / 'air_bening.csv'
    last_save = 0.0
    started = time.monotonic()
    while True:
        water_cm = height_cm * (0.5 + 0.37 * np.sin((time.monotonic() - started) / 4.0))
        empty, frame = synthetic_pair(height_cm, water_cm)
        measured, line, score = detect_clear_water(frame, empty, height_cm)
        panel = draw_panel(frame, (0, 0, frame.shape[1] - 1, frame.shape[0] - 1), line,
                           measured, score, height_cm, 'AIR BENING | UJI SINTETIS')
        # True value is shown for comparison only in synthetic mode.
        cv2.putText(panel, f'Tinggi gambar sintetis: {water_cm:.1f} cm',
                    (12, 127), cv2.FONT_HERSHEY_SIMPLEX, .59, (30, 30, 30), 2)
        cv2.imshow(TITLE, panel)
        if log_csv and measured is not None and time.monotonic() - last_save > 2:
            append_csv(path, measured, score, 'synthetic')
            last_save = time.monotonic()
        if (cv2.waitKey(40) & 0xFF) == ord('q'):
            break
    cv2.destroyAllWindows()


def run_camera(height_cm: float, cam_index: int, log_csv: bool):
    camera = cv2.VideoCapture(cam_index, cv2.CAP_DSHOW)
    if not camera.isOpened():
        camera.release()
        camera = cv2.VideoCapture(cam_index)
    if not camera.isOpened():
        raise RuntimeError('Webcam gagal dibuka; periksa izin kamera atau aplikasi lain.')
    camera.set(cv2.CAP_PROP_FRAME_WIDTH, 1280)
    camera.set(cv2.CAP_PROP_FRAME_HEIGHT, 720)
    roi = None
    empty_roi = None
    recent = []
    last_save = 0.0
    csv_path = Path(__file__).resolve().parent / 'data' / 'air_bening.csv'
    print('1) Arahkan webcam ke wadah KOSONG; jangan gerakkan kamera setelah ini.')
    print('2) Tekan R dan pilih area dalam wadah (atas=skala maksimum, bawah=0 cm).')
    print('3) Tekan B untuk menyimpan referensi wadah KOSONG.')
    print('4) Baru isi wadah air; tekan Q untuk keluar.')
    try:
        while True:
            ok, frame = camera.read()
            if not ok:
                print('Gagal mengambil gambar kamera.')
                break
            # Preserve unmirrored frame: calibration and region are consistent.
            measured = line = None
            score = 0.0
            if roi is not None and empty_roi is not None:
                x, y, w, h = roi
                current_roi = frame[y:y+h, x:x+w]
                measured, line, score = detect_clear_water(current_roi, empty_roi, height_cm)
                if measured is not None:
                    recent.append(measured)
                    recent = recent[-7:]
                    # Median filter against a single-frame glitch.
                    if len(recent) >= 5:
                        measured = round(float(np.median(recent)), 1)
                    else:
                        measured = None
                else:
                    recent.clear()
            display_roi = roi if roi is not None else (0, 108, frame.shape[1]-1, frame.shape[0]-110)
            label = 'AIR BENING | BASELINE SIAP' if empty_roi is not None else 'AIR BENING | PERLU ROI + BASELINE KOSONG'
            panel = draw_panel(frame, display_roi, line, measured, score, height_cm, label)
            cv2.imshow(TITLE, panel)
            if log_csv and measured is not None and time.monotonic() - last_save >= 2:
                append_csv(csv_path, measured, score, 'camera_clear')
                last_save = time.monotonic()
            key = cv2.waitKey(1) & 0xFF
            if key == ord('q'):
                break
            if key == ord('r'):
                selected = cv2.selectROI('Pilih bagian DALAM wadah (bukan penggaris)', frame, False, False)
                cv2.destroyWindow('Pilih bagian DALAM wadah (bukan penggaris)')
                if selected[2] >= 70 and selected[3] >= 90:
                    roi = tuple(map(int, selected))
                    empty_roi = None
                    recent.clear()
                    print('ROI dipilih:', roi, '| Isi wadah harus KOSONG saat menekan B.')
                else:
                    print('ROI tidak valid. Pilih area lebih besar.')
            if key == ord('b'):
                if roi is None:
                    print('Pilih ROI dengan tombol R dahulu.')
                else:
                    x, y, w, h = roi
                    empty_roi = frame[y:y+h, x:x+w].copy()
                    recent.clear()
                    print('Baseline kosong disimpan. Sekarang isi wadah tanpa menggesernya.')
    finally:
        camera.release()
        cv2.destroyAllWindows()


def main():
    parser = argparse.ArgumentParser(description='Deteksi eksperimental garis air bening dengan OpenCV.')
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--synthetic', action='store_true', help='Uji algoritma pada gambar sintetis')
    group.add_argument('--camera', action='store_true', help='Deteksi melalui webcam bawaan')
    parser.add_argument('--height-cm', type=float, default=30.0,
                        help='Tinggi skala antara dasar dan atas ROI dalam cm (default 30)')
    parser.add_argument('--camera-index', type=int, default=0)
    parser.add_argument('--log-csv', action='store_true', help='Simpan hasil yang valid setiap ~2 detik')
    args = parser.parse_args()
    if not 0 < args.height_cm <= 500:
        parser.error('--height-cm harus lebih dari 0 dan <= 500')
    if args.synthetic:
        run_synthetic(args.height_cm, args.log_csv)
    else:
        run_camera(args.height_cm, args.camera_index, args.log_csv)


if __name__ == '__main__':
    main()
