"""APK'ya classes.dex ekler; sıkıştırılmadan duran dosyaları Android'in istediği gibi 4 baytın katına hizalar."""
import sys, zipfile
src, dex, out = sys.argv[1:]
with zipfile.ZipFile(src) as a, open(out, 'wb') as f:
    with zipfile.ZipFile(f, 'w') as z:
        def put(name, data, method):
            i = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0)); i.compress_type = method; i.external_attr = 0o644 << 16
            if method == zipfile.ZIP_STORED: i.extra = b'\0' * (-(f.tell() + 30 + len(name.encode())) % 4)
            z.writestr(i, data)
        put('AndroidManifest.xml', a.read('AndroidManifest.xml'), zipfile.ZIP_DEFLATED)
        put('classes.dex', open(dex, 'rb').read(), zipfile.ZIP_DEFLATED)
        for n in a.namelist():
            if n != 'AndroidManifest.xml': put(n, a.read(n), zipfile.ZIP_STORED if n == 'resources.arsc' or n.endswith('.png') else zipfile.ZIP_DEFLATED)
