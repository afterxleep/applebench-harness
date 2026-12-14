#!/usr/bin/env python3
"""How alike captures look to a reference picture, by the DISTS model.

DISTS (Ding, Ma, Wang and Simoncelli, 2020, "Image Quality Assessment:
Unifying Structure and Texture Similarity") is an open model trained and
validated against people's ratings of image pairs. It runs on this machine,
on the CPU, with no network once its weights are in place, and gives the same
distance for the same two images every time. 0 is identical.

Usage:
    design-similarity.py REFERENCE CAPTURE [CAPTURE ...] [--ignore x,y,w,h ...]

Each capture is compared at the reference brought to the capture's size.
Regions in --ignore (fractions of the image) are copied from the reference
into the capture first, so they count neither for nor against. Both are then
resized to 400 pixels wide. Prints one JSON object: the distances in the
order given.

Set up once with Scripts/setup-design-model.sh.
"""
import argparse
import json
import sys
import warnings

warnings.filterwarnings("ignore")

WIDTH = 400


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("reference")
    parser.add_argument("captures", nargs="+")
    parser.add_argument("--ignore", nargs="*", default=[])
    arguments = parser.parse_args()

    import torch
    import torchvision.transforms.functional as TF
    from DISTS_pytorch import DISTS
    from PIL import Image

    torch.manual_seed(0)
    model = DISTS()
    model.eval()
    regions = [tuple(float(part) for part in text.split(",")) for text in arguments.ignore]

    def tensor(image):
        height = max(1, round(image.height * WIDTH / image.width))
        return TF.to_tensor(image.resize((WIDTH, height), Image.LANCZOS)).unsqueeze(0)

    source = Image.open(arguments.reference).convert("RGB")
    distances = []
    with torch.no_grad():
        for path in arguments.captures:
            capture = Image.open(path).convert("RGB")
            reference = source if source.size == capture.size else source.resize(capture.size, Image.LANCZOS)
            for x, y, width, height in regions:
                box = (
                    int(x * capture.width), int(y * capture.height),
                    min(capture.width, round((x + width) * capture.width)),
                    min(capture.height, round((y + height) * capture.height)),
                )
                capture.paste(reference.crop(box), box)
            distances.append(max(0.0, float(model(tensor(reference), tensor(capture)).item())))
    json.dump({"model": "DISTS", "width": WIDTH, "distances": distances}, sys.stdout)
    print()
    return 0


if __name__ == "__main__":
    sys.exit(main())
