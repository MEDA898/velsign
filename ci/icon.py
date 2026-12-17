"""Build the single-size iOS 16 app icon asset without external tools."""
import json, struct, zlib
from pathlib import Path

catalog = Path("ios/VelSign/Assets.xcassets")
folder = catalog / "AppIcon.appiconset"
folder.mkdir(parents=True, exist_ok=True)
info = {"author": "xcode", "version": 1}
(catalog / "Contents.json").write_text(json.dumps({"info": info}))
(folder / "Contents.json").write_text(json.dumps({"info": info, "images": [
    {"filename":"VelSign.png","idiom":"universal","platform":"ios","size":"1024x1024"}
]}))
def chunk(name, data):
    return struct.pack(">I",len(data))+name+data+struct.pack(">I",zlib.crc32(name+data))

pixels = bytearray()
for row in range(1024):
    pixels.append(0)
    y = (row-512)/512
    for col in range(1024):
        x = (col-512)/512
        d = abs(x)
        t = min(1,max(0,0.5+0.29*y+0.21*x))
        rgb = (int(34-30*t),int(223-95*t),int(135-28*t))
        if abs(y+0.35)+0.56*d < 0.317:
            rgb = (255,255,255)
        elif 0.032 < d < 0.60 and 0.021-0.56*d < y < 0.70-0.56*d:
            rgb = (186,255,223) if x < 0 else (240,255,250)
        pixels.extend(rgb)
header = struct.pack(">IIBBBBB",1024,1024,8,2,0,0,0)
(folder/"VelSign.png").write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",header)+chunk(b"IDAT",zlib.compress(pixels,9))+chunk(b"IEND",b""))
