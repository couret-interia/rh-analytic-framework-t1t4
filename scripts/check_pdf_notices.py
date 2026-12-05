"""Verify that compiled historical PDFs open on the withdrawal notice."""
import argparse
from pathlib import Path
import subprocess
from unicodedata import normalize


HEADINGS = {"RETRACTED AS PROOF", "WITHDRAWN AS PROOF", "RETIRÉ COMME PREUVE"}


def has_notice(path):
    first_page = subprocess.run(
        ["pdftotext", "-f", "1", "-l", "1", str(path.resolve()), "-"],
        check=True, capture_output=True, encoding="utf-8",
    ).stdout
    lines = {" ".join(line.split()) for line in normalize("NFC", first_page).splitlines()}
    return bool(HEADINGS & lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pdfs", type=Path, nargs="+")
    missing = [path for path in parser.parse_args().pdfs if not has_notice(path)]
    if missing:
        raise SystemExit("\n".join(f"{path}: first page lacks the withdrawal notice" for path in missing))
    print("Verified the first page of each historical PDF")


if __name__ == "__main__":
    main()
