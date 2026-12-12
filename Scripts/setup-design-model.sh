#!/bin/bash
# Installs the model the design grader compares screens with (DISTS) into
# .applebench/design-model: a Python environment and the model's weights.
# Run once per machine, with network access. Grading then needs no network.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
home="$root/.applebench/design-model"
mkdir -p "$home"

if [ ! -x "$home/venv/bin/python" ]; then
    python3 -m venv "$home/venv"
fi
"$home/venv/bin/pip" install --quiet \
    "torch==2.15.0" "torchvision" "pillow" "DISTS_pytorch"

# Fetches the backbone's weights into the model folder and proves the model runs.
TORCH_HOME="$home/torch" "$home/venv/bin/python" - <<'PYTHON'
import warnings
warnings.filterwarnings("ignore")
import torch
from DISTS_pytorch import DISTS
model = DISTS()
image = torch.rand(1, 3, 256, 256)
with torch.no_grad():
    assert abs(float(model(image, image).item())) < 1e-4
print("design model ready")
PYTHON
