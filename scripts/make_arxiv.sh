#!/usr/bin/env bash
set -euo pipefail
OUT="dist/arxiv_package.tar.gz"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 scripts/status_manifest.py --check
mkdir -p dist
FILES=(
  # Historical inputs, inseparable from their withdrawal notice
  "retraction_notice.tex"
  "CURRENT_STATUS.md"
  "governance/claims.json"
  "governance/evidence/ERRATUM_RH_T1T4_2026-10-13.md"
  "ERRATUM_RH_T1T4_2026-10-13.md"
  "F001_ERRATUM.md"
  "HISTORICAL_DOCUMENTS.md"
  "05-chebyshev-mod30/README.md"
  "main_arxiv.tex"
  "authors_cmd.tex"
  "proofarticle.cls"
  "theorems/T2_weighted_frame_full.tex"
  "theorems/T3_wavepacket_full.tex"
  "appendix/explicit_arch_full.tex"
  "refs.bib"
)
archive_tmp="$(mktemp -d)"
trap 'rm -rf "$archive_tmp"' EXIT
for f in "${FILES[@]}"; do
  mkdir -p "$archive_tmp/$(dirname "$f")"
  cp "$f" "$archive_tmp/$f"
done
# README: use the light arXiv version (no badges/HTML/images)
if [ -f "README_arxiv.md" ]; then
  cp "README_arxiv.md" "$archive_tmp/README.md"
elif [ -f "README.md" ]; then
  # fallback to full README if light one is missing
  cp "README.md" "$archive_tmp/README.md"
fi

# SOURCE_DATE_EPOCH can override the checkout's commit timestamp.
archive_epoch="${SOURCE_DATE_EPOCH:-$(git log -1 --format=%ct)}"
python3 - "$archive_tmp" "$OUT" "$archive_epoch" <<'PYTHON'
import datetime
import gzip
import hashlib
from pathlib import Path
import sys
import tarfile
from tempfile import NamedTemporaryFile

stage, output = map(Path, sys.argv[1:3])
epoch = int(sys.argv[3])
timestamp = datetime.datetime.fromtimestamp(epoch, datetime.timezone.utc)
files = sorted(p.relative_to(stage) for p in stage.rglob("*") if p.is_file())
manifest = Path("MANIFEST_SHA256.txt")
lines = [
    "MANIFEST (sha256) — historical payload, RETRACTED AS PROOF",
    f"generated_at: {timestamp:%Y-%m-%dT%H:%M:%SZ}",
    "",
]
for rel in files:
    digest = hashlib.sha256((stage / rel).read_bytes()).hexdigest()
    lines.append(f"{digest}  ./{rel.as_posix()}")
(stage / manifest).write_bytes(("\n".join(lines) + "\n").encode("utf-8"))

with NamedTemporaryFile(dir=output.parent, delete=False) as raw:
    temporary = Path(raw.name)
    try:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw, mtime=epoch) as compressed:
            with tarfile.open(fileobj=compressed, mode="w") as archive:
                for rel in sorted([*files, manifest]):
                    source = stage / rel
                    info = tarfile.TarInfo(f"./{rel.as_posix()}")
                    info.size = source.stat().st_size
                    info.mode = 0o644
                    info.mtime = epoch
                    with source.open("rb") as stream:
                        archive.addfile(info, stream)
        raw.close()
        temporary.replace(output)
    finally:
        temporary.unlink(missing_ok=True)

digest = hashlib.sha256(output.read_bytes()).hexdigest()
Path(str(output) + ".sha256").write_text(f"{digest}  {output}\n", encoding="utf-8")
PYTHON
echo "arXiv package -> $OUT + ${OUT}.sha256"
