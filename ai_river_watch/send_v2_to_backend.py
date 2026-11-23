"""Read only NEW valid CSV rows written by unchanged detect_clear_water_v2.py --log-csv.
Run while V2 is collecting camera readings. No additional pip package required.
"""
import argparse
import csv
import io
import json
import os
from pathlib import Path
import time
from datetime import datetime, timezone
from urllib.request import Request, urlopen
from urllib.error import URLError, HTTPError


def parse_record(line):
    values = next(csv.reader([line]), None)
    if not values or len(values) != 5 or values[0] == 'waktu_lokal':
        return None
    local_time, cm, score, mode, status = values
    if mode != 'camera_clear_v2' or status != 'TERBACA':
        return None
    dt = datetime.fromisoformat(local_time).astimezone()  # laptop's local time zone
    if abs((datetime.now(timezone.utc)-dt.astimezone(timezone.utc)).total_seconds()) > 20:
        return None  # avoid posting old records
    return dict(device_id='prototype-01', height_cm=float(cm), diagnostic_score=float(score),
                measured_at=dt.isoformat(timespec='seconds'), status=status, source_mode=mode)


def post_record(url, key, record):
    req = Request(url, data=json.dumps(record).encode(), method='POST',
                  headers={'Content-Type':'application/json', 'Authorization':'Bearer '+key})
    with urlopen(req, timeout=3) as res:
        return res.status, json.load(res)


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--url', default='http://127.0.0.1:8001/api/ai-river-watch.php')
    p.add_argument('--csv', default=str(Path(__file__).resolve().parent/'data'/'air_bening_v2.csv'))
    args = p.parse_args()
    key = os.environ.get('RIVER_WATCH_API_KEY', '')
    if len(key) < 32:
        raise SystemExit('RIVER_WATCH_API_KEY belum disetel di PowerShell ini.')
    csv_path = Path(args.csv)
    print('Bridge siap. Menunggu data BARU dari V2 --log-csv. Ctrl+C untuk keluar.')
    position = csv_path.stat().st_size if csv_path.exists() else 0
    while True:
        try:
            if csv_path.exists():
                size = csv_path.stat().st_size
                if size < position: position = 0
                with csv_path.open('r', encoding='utf-8', newline='') as f:
                    f.seek(position)
                    while True:
                        begin = f.tell()
                        line = f.readline()
                        if not line:
                            position = begin
                            break
                        if not line.endswith('\n'):
                            position = begin  # unfinished write, retry later
                            break
                        position = f.tell()
                        try:
                            record = parse_record(line)
                            if record:
                                code, payload = post_record(args.url, key, record)
                                print('TERKIRIM:', record['height_cm'], 'cm, HTTP', code)
                        except (ValueError, HTTPError, URLError, TimeoutError) as exc:
                            print('GAGAL KIRIM:', exc, '| Cek API/DB/kunci dan data baru berikutnya')
            time.sleep(0.5)
        except KeyboardInterrupt:
            print('\nBridge ditutup.'); return

if __name__ == '__main__':
    main()
