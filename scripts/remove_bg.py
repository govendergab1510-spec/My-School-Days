#!/usr/bin/env python3
"""Background Remover & 1080p Texture Cleaner for After Bell Brawl.

Recursively processes all .png files in assets/sprites/ (including every individual
character folder under assets/sprites/characters/*/, plus props/ and fx/):
  - Strips solid white / near-white backgrounds connected to image borders using
    Pillow + numpy BFS flood-fill (keeps enclosed interior whites such as shirts,
    eyes, teeth, and highlights intact!).
  - Softly feathers 1px near-white edge halos while preserving crisp dark ink outlines.
  - Optional rembg support (--use-rembg) if rembg is installed.
  - Skips assets/sprites/textures/ so seamless floor and wall textures stay opaque.
  - Preserves up to 1080p resolution (MAX_DIM = 1920; NEVER downscales to 512x512).
"""

import argparse
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SPRITES_DIR = ROOT / "assets" / "sprites"
TEXTURES_DIR = SPRITES_DIR / "textures"
MAX_DIM = 1920


def _clamp_1080p(img: Image.Image) -> Image.Image:
    w, h = img.size
    longest = max(w, h)
    if longest > MAX_DIM:
        scale = MAX_DIM / float(longest)
        nw = max(1, int(round(w * scale)))
        nh = max(1, int(round(h * scale)))
        return img.resize((nw, nh), Image.Resampling.LANCZOS)
    return img


def _flood_fill_white_bg(img: Image.Image, white_thresh: int = 238, sat_thresh: int = 26) -> Image.Image:
    """Remove border-connected solid/near-white background while keeping interior whites."""
    rgba = img.convert("RGBA")
    arr = np.array(rgba, dtype=np.uint8)
    h, w, _ = arr.shape

    rgb = arr[:, :, :3].astype(np.int16)
    max_c = rgb.max(axis=2)
    min_c = rgb.min(axis=2)
    sat = max_c - min_c
    is_bg_candidate = (min_c >= white_thresh) & (sat <= sat_thresh)

    # Start BFS flood-fill from every edge pixel that looks white/near-white
    visited = np.zeros((h, w), dtype=bool)
    q = deque()

    for x in range(w):
        for y in (0, h - 1):
            if is_bg_candidate[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(1, h - 1):
        for x in (0, w - 1):
            if is_bg_candidate[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))

    # Fast 4-neighbor flood-fill
    while q:
        cy, cx = q.popleft()
        if cy > 0 and is_bg_candidate[cy - 1, cx] and not visited[cy - 1, cx]:
            visited[cy - 1, cx] = True
            q.append((cy - 1, cx))
        if cy + 1 < h and is_bg_candidate[cy + 1, cx] and not visited[cy + 1, cx]:
            visited[cy + 1, cx] = True
            q.append((cy + 1, cx))
        if cx > 0 and is_bg_candidate[cy, cx - 1] and not visited[cy, cx - 1]:
            visited[cy, cx - 1] = True
            q.append((cy, cx - 1))
        if cx + 1 < w and is_bg_candidate[cy, cx + 1] and not visited[cy, cx + 1]:
            visited[cy, cx + 1] = True
            q.append((cy, cx + 1))

    # Zero alpha for all background pixels
    arr[visited, 3] = 0

    # Gently defringe 1px border halo (pixels touching removed background that are very bright)
    bg_dilated = np.zeros((h, w), dtype=bool)
    bg_dilated[1:, :] |= visited[:-1, :]
    bg_dilated[:-1, :] |= visited[1:, :]
    bg_dilated[:, 1:] |= visited[:, :-1]
    bg_dilated[:, :-1] |= visited[:, 1:]
    fringe = bg_dilated & (~visited) & (min_c >= 210) & (sat <= 40)
    arr[fringe, 3] = (arr[fringe, 3].astype(np.float32) * 0.35).astype(np.uint8)

    return Image.fromarray(arr, mode="RGBA")


def _try_rembg(img: Image.Image) -> Image.Image | None:
    try:
        from rembg import remove  # type: ignore
        return remove(img)
    except Exception:
        return None


def _has_existing_transparency(img: Image.Image) -> bool:
    if img.mode != "RGBA":
        return False
    alpha = np.array(img.getchannel("A"), dtype=np.uint8)
    # Consider already cut-out if >5% of border pixels are transparent
    border = np.concatenate([alpha[0, :], alpha[-1, :], alpha[:, 0], alpha[:, -1]])
    return float((border < 16).mean()) > 0.05


def process_directory(use_rembg: bool = False, threshold: int = 238, force: bool = False) -> None:
    if not SPRITES_DIR.exists():
        print(f"[remove_bg] No sprites folder found at {SPRITES_DIR}")
        return

    pngs = sorted(SPRITES_DIR.rglob("*.png"))
    if not pngs:
        print("[remove_bg] No .png files found yet under assets/sprites/. Exiting cleanly.")
        return

    processed = 0
    kept_opaque = 0
    skipped = 0

    for path in pngs:
        rel = path.relative_to(SPRITES_DIR)
        is_texture = TEXTURES_DIR in path.parents

        with Image.open(path) as raw:
            img = _clamp_1080p(raw)

            if is_texture:
                # Keep seamless floor & wall textures strictly opaque RGB
                out = img.convert("RGB")
                out.save(path, "PNG", optimize=True)
                kept_opaque += 1
                print(f"[remove_bg] OPAQUE TEXTURE {rel} ({out.width}x{out.height})")
                continue

            if path.name == "shadow_blob.png" and _has_existing_transparency(raw):
                out = img.convert("RGBA")
                out.save(path, "PNG", optimize=True)
                skipped += 1
                print(f"[remove_bg] KEEP ALPHA {rel} ({out.width}x{out.height})")
                continue

            if not force and _has_existing_transparency(raw):
                out = img.convert("RGBA")
                out.save(path, "PNG", optimize=True)
                skipped += 1
                print(f"[remove_bg] ALREADY TRANSPARENT {rel} ({out.width}x{out.height})")
                continue

            out = None
            if use_rembg:
                out = _try_rembg(img)
                if out is not None:
                    out = _clamp_1080p(out.convert("RGBA"))
            if out is None:
                out = _flood_fill_white_bg(img, white_thresh=threshold)

            out.save(path, "PNG", optimize=True)
            processed += 1
            print(f"[remove_bg] CLEANED {rel} ({out.width}x{out.height})")

    print(f"[remove_bg] Done: {processed} cleaned, {kept_opaque} textures kept opaque, {skipped} skipped.")


def main() -> None:
    ap = argparse.ArgumentParser(description="Strip solid white backgrounds & preserve 1080p PNG clarity.")
    ap.add_argument("--use-rembg", action="store_true", help="Try rembg first if installed.")
    ap.add_argument("--threshold", type=int, default=238, help="Near-white brightness threshold (default 238).")
    ap.add_argument("--force", action="store_true", help="Re-process PNGs even if borders are already transparent.")
    args = ap.parse_args()
    process_directory(use_rembg=args.use_rembg, threshold=args.threshold, force=args.force)


if __name__ == "__main__":
    main()
