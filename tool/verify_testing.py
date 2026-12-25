"""Verifikasi AAB pengujian lokal dengan bundletool dan JDK, tanpa membuat APK."""
from pathlib import Path
from zipfile import ZipFile
from struct import unpack_from
from subprocess import check_output
import hashlib
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
bundle = root / "build/app/outputs/bundle/release/app-release.aab"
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
check(manifest.attrib[ns+"versionCode"] == "1" and manifest.attrib[ns+"versionName"] == "8.0.1", "Versi")
sdk = manifest.find("uses-sdk")
check(sdk.get(ns+"targetSdkVersion") == "36" and sdk.get(ns+"minSdkVersion") == "24","SDK")
check("ca-app-pub-3940256099942544~3347511713" in raw, "App ID uji")
check("RECORD_AUDIO" not in raw and "AD_ID" not in raw, "Izin QA")
check(manifest.find("application").get(ns+"debuggable") != "true", "Debug aktif")
check("jar verified." in invoke("jarsigner","-J-Duser.language=en","-verify",str(bundle)), "Tanda tangan")
cert = invoke("keytool","-J-Duser.language=en","-printcert","-jarfile",str(bundle))
check("CN=Ular Tangga" in cert and "O=Azurium Digital Studio" in cert, "Pemilik sertifikat")
fingerprint = next(line.strip() for line in cert.splitlines() if "SHA256:" in line)
with ZipFile(bundle) as z:
    dex = b"".join(z.read(p) for p in z.namelist() if p.endswith(".dex"))
    for unit in [b"9214589741",b"1033173712"]:
        check(b"ca-app-pub-3940256099942544/"+unit in dex, "Unit uji di DEX")
    check(b"ca-app-pub-8957974802215246" not in dex, "ID produksi di DEX")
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
AAB pengujian offline untuk jalur internal dan tertutup
com.games.ulartangga 8.0.1 (1)
Minimum SDK 24, target SDK 36
ABI {", ".join(archs)}
{bundle.stat().st_size} byte
SHA-256 AAB {hashlib.sha256(bundle.read_bytes()).hexdigest()}
Sertifikat upload {fingerprint}
Validasi bundletool dan tanda tangan JAR lulus.
ID aplikasi, banner dan interstisial uji Google terverifikasi.
Manifest tanpa izin RECORD_AUDIO dan AD_ID.
Segmen LOAD dari {len(libs)} pustaka ELF 64-bit memiliki alignment minimal 16 KB.
"""
(root/"docs/verifikasi-aab.txt").write_text(report,encoding="utf8")
print(report)
