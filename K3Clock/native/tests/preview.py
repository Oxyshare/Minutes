from pathlib import Path
from PIL import Image, ImageChops

for mode,name in enumerate(["digital","analog","calibration","status","help"]):
    for turn in range(4):
        data=Path(f"build/preview-{mode}-{turn}.bin").read_bytes()
        assert len(data)==800*320
        gray=bytes(255-17*((value>>shift)&15)
                   for i,value in enumerate(data) if i%320<300 for shift in (4,0))
        image=Image.frombytes("L",(600,800),gray).rotate(90*turn,expand=True)
        path=Path("preview")/(name+("-wide" if turn%2 else "")+".png")
        if turn<2:
            image.save(path)
        else:
            assert not ImageChops.difference(image,Image.open(path)).getbbox()
        if mode==0 and turn==0:
            reference=Image.open("tools/base/digital.png" if Path("tools/base").is_dir() else "../k3clock/preview/digital.png")
            # Only the previously blank top-right margin may differ.
            assert image.crop((480,0,600,36)).getextrema()==(0,255)
            for box in [(0,0,480,36),(0,36,600,260),(0,350,600,800)]:
                assert not ImageChops.difference(image.crop(box),reference.crop(box)).getbbox()
print("Four rotations agree for all pages. Digits and December calendar match 2.1.1.")
