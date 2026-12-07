from pathlib import Path
import time
import re
import sys

directory = Path("/opt/cropqueue/backups")

if sys.argv[1:] not in ([], ["--apply"]):
    raise SystemExit("Usage: retention.py [--apply]")

apply = sys.argv[1:] == ["--apply"]

keep_latest = 5
keep_days = 7

cutoff = time.time() - keep_days * 86400

if not directory.is_dir():
    raise SystemExit("Backup directory missing.")

pattern = re.compile(
    r"cropqueue-\d{8}T\d{6}Z-[A-Za-z0-9]{6}\.sql\.gz"
)

backups = [
    p for p in directory.iterdir()
    if not p.is_symlink()
    and p.is_file()
    and pattern.fullmatch(p.name)
]

backups.sort(key=lambda p: p.stat().st_mtime, reverse=True)

removed = 0
retained = 0

print("Mode:", "APPLY" if apply else "DRY RUN")

for index, backup in enumerate(backups):
    if index < keep_latest or backup.stat().st_mtime >= cutoff:
        print("KEEP:", backup.name)
        retained += 1
    else:
        print("DELETE:" if apply else "WOULD DELETE:", backup.name)

        if apply:
            backup.unlink()

        removed += 1

print("Total backups:", len(backups))
print("Retained:", retained)
print("Deleted:" if apply else "Deletion candidates:", removed)

print("Backup retention check completed.")
