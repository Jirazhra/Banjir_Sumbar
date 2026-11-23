
import cv2

print("Memulai AI River Watch...")
print("Menghubungkan webcam bawaan laptop...")

# 0 biasanya merupakan kamera bawaan laptop
camera = cv2.VideoCapture(0, cv2.CAP_DSHOW)

if not camera.isOpened():
    print("ERROR: Webcam tidak berhasil dibuka.")
    print("Pastikan kamera tidak digunakan aplikasi lain.")
    raise SystemExit(1)

camera.set(cv2.CAP_PROP_FRAME_WIDTH, 1280)
camera.set(cv2.CAP_PROP_FRAME_HEIGHT, 720)

print("Webcam berhasil terhubung!")
print("Tekan Q pada jendela kamera untuk keluar.")

while True:
    success, frame = camera.read()

    if not success:
        print("ERROR: Gagal membaca gambar webcam.")
        break

    # Membalik gambar agar menyerupai cermin
    frame = cv2.flip(frame, 1)

    # Menampilkan identitas fitur
    cv2.putText(
        frame,
        "AI RIVER WATCH - BANJIR SUMBAR",
        (25, 40),
        cv2.FONT_HERSHEY_SIMPLEX,
        0.8,
        (255, 255, 255),
        2
    )

    cv2.putText(
        frame,
        "Webcam aktif | Tekan Q untuk keluar",
        (25, 75),
        cv2.FONT_HERSHEY_SIMPLEX,
        0.6,
        (0, 255, 0),
        2
    )

    cv2.imshow("AI River Watch - Test Webcam", frame)

    if cv2.waitKey(1) & 0xFF == ord("q"):
        break

camera.release()
cv2.destroyAllWindows()

print("Webcam berhasil ditutup.")
