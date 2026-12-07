from pathlib import Path
import re

p = Path("android/app/src/main/AndroidManifest.xml")
if not p.exists():
    raise SystemExit("AndroidManifest.xml tidak ditemukan. Jalankan flutter create terlebih dahulu.")
s = p.read_text()
s = re.sub(r'\s+android:label="[^"]*"', '', s, count=1)
s = re.sub(r'\s+android:usesCleartextTraffic="[^"]*"', '', s, count=1)
s = re.sub(
    r'<application\b',
    '<application android:label="GrokClone" android:usesCleartextTraffic="true"',
    s,
    count=1,
)
p.write_text(s)
print("Manifest GrokClone siap.")
