"""AI River Watch v2 - experimental clear-water optical detector.

NOT a flood-safety sensor; verify against a physical ruler.
Camera: R choose ROI (empty bottle), B record empty baseline, Q quit.
Top ROI = --height-cm and bottom ROI = zero ruler mark.
Install: pip install opencv-python numpy
"""
from __future__ import annotations

import argparse
import csv
from collections import deque
from datetime import datetime
from pathlib import Path
import time

import cv2
import numpy as np

TITLE = 'AI River Watch v2 | Air Bening'


def _blur1d(a, k=9):
    k = min(k, len(a) if len(a) % 2 else len(a)-1)
    return cv2.GaussianBlur(np.asarray(a, np.float32).reshape(-1, 1), (1, max(3, k)), 0).ravel()


def detect_surface(current, empty, max_cm, previous_cm=None):
    """Returns (centimeters or None, y coordinate or None, diagnostic score).

    Score is not a probability or an accuracy percentage.
    """
    if current.shape != empty.shape or current.ndim != 3:
        return None, None, 0.0
    h, w = current.shape[:2]
    if h < 110 or w < 70:
        return None, None, 0.0

    # Keep away from curved bottle walls / attached ruler.
    a, b = int(w * 0.19), int(w * 0.81)
    cur = cv2.GaussianBlur(current[:, a:b], (5, 5), 0)
    ref = cv2.GaussianBlur(empty[:, a:b], (5, 5), 0)
    cur_g = cv2.cvtColor(cur, cv2.COLOR_BGR2GRAY).astype(np.float32)
    ref_g = cv2.cvtColor(ref, cv2.COLOR_BGR2GRAY).astype(np.float32)

    # Correct for camera auto-exposure/global lighting shift using the normally
    # unfilled upper section. Only a partial correction: illumination gradients
    # and moving shadows can still cause wrong measurements.
    top = max(15, int(h * 0.18))
    light_offset = float(np.median(cur_g[:top] - ref_g[:top]))
    residual = np.abs((cur_g - ref_g) - light_offset)
    row_diff = _blur1d(np.mean(residual, axis=1), 9)

    # Independent line evidence: horizontal gradient in current image that
    # is not equally strong in the empty reference image.
    gc = cv2.Sobel(cur_g, cv2.CV_32F, 0, 1, ksize=3)
    gr = cv2.Sobel(ref_g, cv2.CV_32F, 0, 1, ksize=3)
    new_edge = _blur1d(np.mean(np.maximum(0, np.abs(gc) - 0.65*np.abs(gr)), axis=1), 5)

    window = max(8, int(h*0.055))
    wide = max(18, int(h*0.11))
    margin = max(10, int(h*0.045))
    cand = np.arange(margin + wide, h - margin - wide, dtype=np.int32)
    if not len(cand):
        return None, None, 0.0
    cumulative = np.r_[0.0, np.cumsum(row_diff, dtype=np.float64)]
    local_up = (cumulative[cand] - cumulative[cand-window])/window
    local_down = (cumulative[cand+window]-cumulative[cand])/window
    broad_up = (cumulative[cand]-cumulative[cand-wide])/wide
    broad_down = (cumulative[cand+wide]-cumulative[cand])/wide
    step = local_down-local_up
    broad = broad_down-broad_up
    raw = 0.5*step + 0.5*broad

    # Use both optical refraction difference and horizontal line evidence.
    # Never let the old reading alone create a candidate.
    edge = new_edge[cand]
    plausible = (raw >= 1.8) & (broad_down >= 3.0) & (broad_down >= broad_up*1.2)
    plausible &= (edge >= 4.0) | (raw >= 4.0)
    if not np.any(plausible):
        return None, None, float(np.max(raw))

    strength = raw + 0.18*np.clip(edge, 0, 30)
    # Bias gently toward previous value only among VALID candidates.
    if previous_cm is not None:
        expected = (1 - float(previous_cm)/max_cm) * (h-1)
        strength += 1.5*np.exp(-0.5*((cand-expected)/max(7, h*0.045))**2)
    strength[~plausible] = -1e9
    idx = int(np.argmax(strength))
    y = int(cand[idx])
    cm = float(np.clip((h-1-y)/(h-1)*max_cm, 0, max_cm))
    return round(cm, 1), y, round(float(raw[idx]), 2)


class ReadingTracker:
    """Three consistent readings to confirm; stale readings are never logged."""
    def __init__(self):
        self.buffer = deque(maxlen=5)
        self.last_value = None
        self.last_good = 0.0

    def clear(self):
        self.buffer.clear()
        self.last_value = None
        self.last_good = 0.0

    def update(self, measured, now):
        if measured is not None:
            # A sudden distant candidate needs repeated evidence.
            self.buffer.append((now, measured))
        while self.buffer and now-self.buffer[0][0] > 1.5:
            self.buffer.popleft()
        vals = [v for t, v in self.buffer]
        if len(vals) >= 3:
            med = float(np.median(vals))
            close = [v for v in vals if abs(v-med) <= 0.65]
            if len(close) >= 3 and (self.last_value is None or abs(med-self.last_value) <= 1.5 or len(close)>=4):
                self.last_value = round(float(np.median(close)), 1)
                self.last_good = now
        if self.last_value is None:
            return None, 'MENCARI GARIS', False
        age = now-self.last_good
        if age <= 0.65:
            return self.last_value, 'TERBACA', True
        if age <= 2.0:
            return self.last_value, 'HASIL TERAKHIR (BELUM VALID)', False
        return None, 'TIDAK TERBACA', False


def overlay(frame, roi, y, value, status, score, height_cm):
    canvas = frame.copy()
    if roi is not None:
        x, top, w, h = roi
        cv2.rectangle(canvas, (x, top), (x+w, top+h), (0, 215, 255), 2)
        if y is not None:
            cv2.line(canvas, (x+int(w*.2), top+y), (x+int(w*.8), top+y), (0, 0, 255), 2)
    cv2.rectangle(canvas, (0, 0), (min(canvas.shape[1], 1050), 118), (20, 20, 20), -1)
    cv2.putText(canvas, 'AI RIVER WATCH v2 | AIR BENING', (12, 28), cv2.FONT_HERSHEY_SIMPLEX, .68, (255,255,255), 2)
    label = f'{value:.1f} cm' if value is not None else '-'
    color = (110,245,110) if status=='TERBACA' else (50,190,255)
    cv2.putText(canvas, f'Tinggi: {label} | {status}', (12,62), cv2.FONT_HERSHEY_SIMPLEX, .64, color, 2)
    cv2.putText(canvas, f'Skor diagnostik: {score:.1f} | Rentang: 0-{height_cm:g} cm', (12,89), cv2.FONT_HERSHEY_SIMPLEX, .5, (240,240,240), 1)
    cv2.putText(canvas, 'R: ROI  B: baseline BOTOL KOSONG  Q: keluar', (12,110), cv2.FONT_HERSHEY_SIMPLEX, .42, (240,240,240), 1)
    return canvas


def synthetic_pair(height_cm, fill_cm, width=440, height=490):
    rng = np.random.default_rng(108)
    x = np.arange(width, dtype=np.float32)[None, :]
    y = np.arange(height, dtype=np.float32)[:, None]
    background = np.clip(170+24*np.sin(x/14)+8*np.sin(y/22)+rng.normal(0,1,(height,width)),0,255).astype(np.uint8)
    empty = cv2.cvtColor(background, cv2.COLOR_GRAY2BGR)
    current = empty.copy()
    line_y = int(round((1-fill_cm/height_cm)*(height-1)))
    warped = np.roll(empty, 10, axis=1)
    current[line_y:] = cv2.addWeighted(warped[line_y:], .90, empty[line_y:], .10, 0)
    current[line_y:] = cv2.convertScaleAbs(current[line_y:], alpha=.94, beta=5)
    cv2.line(current, (10,line_y), (width-10,line_y), (175,175,175),2)
    return empty, current


def csv_save(path, value, score):
    path.parent.mkdir(parents=True, exist_ok=True)
    new = not path.exists()
    with path.open('a', encoding='utf-8', newline='') as f:
        writer=csv.writer(f)
        if new:
            writer.writerow(['waktu_lokal','tinggi_cm','skor_diagnostik','mode','status'])
        writer.writerow([datetime.now().isoformat(timespec='seconds'),f'{value:.1f}',f'{score:.2f}','camera_clear_v2','TERBACA'])


def run_camera(args):
    cam = cv2.VideoCapture(args.camera_index, cv2.CAP_DSHOW)
    if not cam.isOpened():
        cam.release()
        cam=cv2.VideoCapture(args.camera_index)
    if not cam.isOpened():
        raise RuntimeError('Webcam tidak berhasil dibuka. Tutup program kamera yang lain.')
    cam.set(cv2.CAP_PROP_FRAME_WIDTH,1280)
    cam.set(cv2.CAP_PROP_FRAME_HEIGHT,720)
    roi = empty = None
    tracker = ReadingTracker()
    last_save=0.0
    path=Path(__file__).resolve().parent/'data'/'air_bening_v2.csv'
    print('Mulai dengan botol KOSONG. R = area air, Enter = simpan ROI, B = baseline botol kosong.')
    try:
        while True:
            ok, frame=cam.read()
            if not ok:
                print('Frame kamera tidak tersedia.')
                break
            now=time.monotonic()
            raw=y=None
            score=0.0
            if roi is not None and empty is not None:
                x,top,w,h=roi
                raw,y,score=detect_surface(frame[top:top+h,x:x+w],empty,args.height_cm,tracker.last_value)
                value,status,valid=tracker.update(raw,now)
            else:
                value,status,valid=None,('PILIH ROI DENGAN R' if roi is None else 'TEKAN B SAAT BOTOL KOSONG'),False
            show=overlay(frame,roi,y,value,status,score,args.height_cm)
            cv2.imshow(TITLE,show)
            if args.log_csv and valid and now-last_save>=2:
                csv_save(path,value,score)
                last_save=now
            key=cv2.waitKey(1)&0xff
            if key==ord('q'):
                break
            elif key==ord('r'):
                print('Pilihan ROI: gambar kotak lalu ENTER/SPACE. Tekan C untuk batal.')
                sel=cv2.selectROI('Pilih ROI (ENTER konfirmasi, C batal)',frame,False,False)
                cv2.destroyWindow('Pilih ROI (ENTER konfirmasi, C batal)')
                if sel[2]>=70 and sel[3]>=110:
                    roi=tuple(map(int,sel));empty=None;tracker.clear()
                    print('ROI OK:',roi,'| SEKARANG botol harus KOSONG sebelum B')
                else:
                    print('ROI dibatalkan atau terlalu kecil; setidaknya lebar 70, tinggi 110 piksel.')
            elif key==ord('b'):
                if roi is None:
                    print('Tekan R dan pilih ROI dulu.')
                else:
                    x,top,w,h=roi
                    empty=frame[top:top+h,x:x+w].copy()
                    tracker.clear()
                    print('Baseline tersimpan. Isi botol air dan tunggu air tenang.')
    finally:
        cam.release();cv2.destroyAllWindows()


def run_synthetic(args):
    print('UJI GAMBAR SINTETIS SAJA. Belum membuktikan pembacaan wadah asli.')
    tracker=ReadingTracker();t0=time.monotonic()
    while True:
        now=time.monotonic()
        truth=args.height_cm*(.5+.30*np.sin((now-t0)/4))
        baseline,current=synthetic_pair(args.height_cm,truth)
        raw,y,score=detect_surface(current,baseline,args.height_cm,tracker.last_value)
        value,status,_=tracker.update(raw,now)
        panel=overlay(current,(0,0,current.shape[1]-1,current.shape[0]-1),y,value,status,score,args.height_cm)
        cv2.putText(panel,f'Tinggi sintetis: {truth:.1f} cm',(12,145),cv2.FONT_HERSHEY_SIMPLEX,.65,(30,30,30),2)
        cv2.imshow(TITLE,panel)
        if cv2.waitKey(40)&0xff==ord('q'):
            break
    cv2.destroyAllWindows()


def main():
    ap=argparse.ArgumentParser(description='AI River Watch v2 eksperimen air bening')
    mode=ap.add_mutually_exclusive_group(required=True)
    mode.add_argument('--camera',action='store_true')
    mode.add_argument('--synthetic',action='store_true')
    ap.add_argument('--height-cm',type=float,default=17.2)
    ap.add_argument('--camera-index',type=int,default=0)
    ap.add_argument('--log-csv',action='store_true')
    args=ap.parse_args()
    if not 0<args.height_cm<=500:
        ap.error('--height-cm harus di atas nol dan <=500')
    if args.camera:
        run_camera(args)
    else:
        run_synthetic(args)

if __name__=='__main__':
    main()
