#!/usr/bin/env python3
"""Upload a Berry clockface script to a running Clockwise device via the ESPHome API.

Writes the file to the device's littlefs partition through the
`upload_clockface_script` service, then reactivates the matching clockface
(`set_clockface`) so the new script is loaded immediately.  New script names
that were not present at boot still need a reboot before their face exists.
"""

from __future__ import annotations

import argparse
import asyncio
import os
import sys
from pathlib import Path


def face_name_from_path(path: Path) -> str:
    """Mirror scriptFaceName() in components/clockwise/clockwise_component.cpp."""
    base = path.stem.replace("_", " ").replace("-", " ")
    return base[:1].upper() + base[1:]
    # (only first char is uppercased in firmware, rest preserved)


def parse_args() -> argparse.Namespace:
    default_host = os.environ.get("CLOCKWISE_HOST", "matrix-display.local")
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("script", help="path to the local .be script (e.g. scripts/matrix.be)")
    p.add_argument("--host", default=default_host, help=f"device host/IP (default: {default_host}, or CLOCKWISE_HOST)")
    p.add_argument("--port", type=int, default=6053, help="ESPHome API port (default: 6053)")
    p.add_argument("--name", help="script name on device (default: filename without .be)")
    p.add_argument("--face", help="clockface name to reactivate (default: derived from filename, e.g. Matrix)")
    p.add_argument("--no-reactivate", action="store_true", help="only write the file; do not switch/restart the face")
    p.add_argument("--timeout", type=float, default=10.0, help="connection timeout in seconds (default: 10)")
    return p.parse_args()


async def upload(args: argparse.Namespace, script: Path, content: str) -> None:
    try:
        from aioesphomeapi import APIClient
    except ImportError:
        sys.exit("error: aioesphomeapi is missing; run with `uv run python tools/upload_berry.py ...`")

    name = args.name or script.stem
    face = args.face or face_name_from_path(script)
    cli = APIClient(args.host, args.port, None)
    try:
        await asyncio.wait_for(cli.connect(login=True), timeout=args.timeout)
        _, services = await cli.list_entities_services()
        by_name = {s.name: s for s in services}
        if "upload_clockface_script" not in by_name:
            sys.exit("error: device does not expose upload_clockface_script (is this the Clockwise firmware?)")

        await cli.execute_service(
            by_name["upload_clockface_script"],
            {"name": name, "content": content},
        )
        print(f"uploaded {script} as '{name}.be' ({len(content.encode())} bytes) to {args.host}")

        if not args.no_reactivate and "set_clockface" in by_name:
            await asyncio.sleep(0.3)
            await cli.execute_service(by_name["set_clockface"], {"name": face})
            print(f"requested face activation: {face}")
        await asyncio.sleep(0.2)
    finally:
        await cli.disconnect()


def main() -> None:
    args = parse_args()
    script = Path(args.script)
    if not script.is_file():
        sys.exit(f"error: script not found: {script}")
    content = script.read_text()
    if not content:
        sys.exit(f"error: script is empty: {script}")
    try:
        asyncio.run(upload(args, script, content))
    except Exception as exc:  # noqa: BLE001 - show a concise CLI error
        sys.exit(f"error: {exc}")


if __name__ == "__main__":
    main()
