"""Periksa AAB lokal QA atau produksi dengan bundletool dan JDK."""
import argparse
import re
from pathlib import Path
from zipfile import ZipFile
from struct import unpack_from
from subprocess import check_output
import hashlib
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--production", action="store_true", help="Wajibkan tiga unit asli tanpa AD_ID")
parser.add_argument("--bundle", type=Path, default=root / "build/app/outputs/bundle/release/app-release.aab")
parser.add_argument("--online", action="store_true", help="Verifikasi profil dengan mikrofon untuk room")
options = parser.parse_args()
production = options.production
bundle = options.bundle.resolve()
version,code = re.search(r"^version: ([0-9.]+)\+([0-9]+)$", (root/"pubspec.yaml").read_text(), re.M).groups()
profile = "produksi" if production else "pengujian"
tool = root / ".work/bundletool.jar"

def invoke(*args):
    return check_output(args, cwd=root, text=True, errors="replace")

def check(condition, description):
    if not condition:
        raise ValueError(description)

args = ["java", "-Xmx384m", "-jar", str(tool)]
invoke(*args, "validate", "--bundle="+str(bundle))
raw = invoke(*args, "dump", "manifest", "--bundle="+str(bundle), "--module=base")
manifest = ET.fromstring(raw)
ns = "{http://schemas.android.com/apk/res/android}"
check(manifest.attrib["package"] == "com.games.ulartangga", "Identitas paket")
check(manifest.attrib[ns+"versionCode"] == code and manifest.attrib[ns+"versionName"] == version, "Versi")
sdk = manifest.find("uses-sdk")
check(sdk.get(ns+"targetSdkVersion") == "36" and sdk.get(ns+"minSdkVersion") == "24","SDK")
check("ca-app-pub-8957974802215246~1451501124" in raw, "App ID UMP")
permissions = {node.get(ns+"name") for node in manifest.findall("uses-permission")}
check(("android.permission.RECORD_AUDIO" in permissions) == options.online, "Izin mikrofon tidak sesuai profil")
check("com.google.android.gms.permission.AD_ID" not in permissions, "Izin AD_ID")
check("android.permission.INTERNET" in permissions, "Izin internet")
check({"android.permission.POST_NOTIFICATIONS", "android.permission.RECEIVE_BOOT_COMPLETED"} <= permissions, "Izin pengingat harian")
check(not {"android.permission.SCHEDULE_EXACT_ALARM", "android.permission.USE_EXACT_ALARM"} & permissions, "Alarm presisi tidak diperlukan")
receiver = next((r for r in manifest.findall("application/receiver")
                 if r.get(ns+"name") == "com.games.ulartangga.DailyReminder"), None)
check(receiver is not None and receiver.get(ns+"exported") == "false", "Receiver pengingat internal")
actions = {a.get(ns+"name") for a in receiver.findall("intent-filter/action")}
check(all("android.intent.action."+name in actions for name in
          ["BOOT_COMPLETED", "TIME_SET", "TIMEZONE_CHANGED", "MY_PACKAGE_REPLACED"]), "Pemulihan jadwal pengingat")
check(manifest.find("application").get(ns+"usesCleartextTraffic") == "false", "HTTP tidak aman")
check(manifest.find("application").get(ns+"debuggable") != "true", "Debug aktif")
check("jar verified." in invoke("jarsigner","-J-Duser.language=en","-verify",str(bundle)), "Tanda tangan")
cert = invoke("keytool","-J-Duser.language=en","-printcert","-jarfile",str(bundle))
check("CN=Ular Tangga" in cert and "O=Azurium Digital Studio" in cert, "Pemilik sertifikat")
fingerprint = next(line.strip() for line in cert.splitlines() if "SHA256:" in line)
check("B6:19:DF:95:6D:2A:3E:9D:D1:65:D0:8C:75:BC:BE:FC:E5:7B:B2:3F:9C:83:CE:E5:79:15:EB:DC:F5:BF:22:94" in fingerprint, "Kunci upload berubah")
with ZipFile(bundle) as z:
    check(any("mipmap-anydpi" in name and "ic_launcher" in name for name in z.namelist()),"Ikon adaptif")
    dex = b"".join(z.read(p) for p in z.namelist() if p.endswith(".dex"))
    if options.online:
        props = root / "android" / ("release.properties" if production else "testing.properties")
        origin = re.search(r"^origin=(https://[A-Za-z0-9.-]+(?::[0-9]+)?)$",props.read_text(encoding="utf8"),re.M)
        check(origin and origin.group(1).encode() in dex, "Origin HTTPS room tidak sesuai konfigurasi")
    actual = set(re.findall(rb"ca-app-pub-[0-9]{16}/[0-9]{10}",dex))
    expected = ({b"ca-app-pub-8957974802215246/7908635241", b"ca-app-pub-8957974802215246/4903660976", b"ca-app-pub-8957974802215246/8965218545"}
                if production else {b"ca-app-pub-3940256099942544/9214589741", b"ca-app-pub-3940256099942544/1033173712", b"ca-app-pub-3940256099942544/5224354917"})
    check(actual == expected, f"ID unit {profile} di DEX. Ditemukan {actual}")
    native = [p for p in z.namelist() if p.startswith("base/lib/") and p.endswith(".so")]
    libs = [p for p in native if "/arm64-v8a/" in p or "/x86_64/" in p]
    check(libs,"Pustaka native")
    for p in libs:
        data=z.read(p)
        check(data[:5] == b"\x7fELF\x02",p)
        start=unpack_from("<Q",data,32)[0]
        size,count=unpack_from("<HH",data,54)
        for i in range(count):
            offset=start+i*size
            if unpack_from("<I",data,offset)[0]==1:
                check(unpack_from("<Q",data,offset+48)[0]>=16384,"ELF 16 KB "+p)
    archs=sorted({p.split("/")[2] for p in native})
report = f"""Ular Tangga • Azurium Digital Studio
AAB {profile} dengan permainan {"online" if options.online else "lokal"}
com.games.ulartangga {version} ({code})
Minimum SDK 24, target SDK 36
ABI {", ".join(archs)}
{bundle.stat().st_size} byte
SHA-256 AAB {hashlib.sha256(bundle.read_bytes()).hexdigest()}
Sertifikat upload {fingerprint}
Validasi bundletool dan tanda tangan JAR lulus.
ID aplikasi studio untuk UMP serta unit banner, reward dan interstisial {profile} terverifikasi.
Izin RECORD_AUDIO {"aktif" if options.online else "tidak ada"}. Izin AD_ID tidak ada.
Pengingat lokal dengan izin notifikasi dan pemulihan jadwal setelah reboot, tanpa izin alarm presisi.
ID unit di DEX {", ".join(sorted(v.decode() for v in actual))}
Segmen LOAD dari {len(libs)} pustaka ELF 64-bit memiliki alignment minimal 16 KB.
"""
if options.online:
    report += f"Server room di DEX {origin.group(1)}\n"
(root/"docs"/f"verifikasi-aab-{profile}.txt").write_text(report,encoding="utf8")
print(report)
