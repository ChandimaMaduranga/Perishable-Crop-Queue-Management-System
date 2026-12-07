from pathlib import Path
import tempfile
import subprocess
import time
import os

with tempfile.TemporaryDirectory() as temp:
    root = Path(temp)
    backups = root / "backups"
    backups.mkdir()

    script = Path("cd/retention.py").read_text()

    old = 'directory = Path("/opt/cropqueue/backups")'
    assert script.count(old) == 1

    script = script.replace(
        old, f"directory = Path({str(backups)!r})"
    )

    test_script = root / "retention.py"
    test_script.write_text(script)

    files = []
    now = time.time()

    for i in range(8):
        file = backups / (
            f"cropqueue-20261201T000000Z-{i:06d}.sql.gz"
        )

        file.write_text("Temporary test backup")

        age = (20 - i) * 86400 if i < 6 else 3600

        os.utime(file, (now - age, now - age))
        files.append(file)

    unrelated = backups / "important.txt"
    unrelated.write_text("Do not delete")

    subprocess.run(
        ["python3", str(test_script)],
        check=True
    )

    assert all(f.exists() for f in files)

    print("PASS: Dry run preserves all backups")

    subprocess.run(
        ["python3", str(test_script), "--apply"],
        check=True
    )

    assert all(not f.exists() for f in files[:3])
    assert all(f.exists() for f in files[3:])
    assert unrelated.exists()

    print("PASS: Latest 5 backups retained")
    print("PASS: Old eligible backups removed")
    print("PASS: Unrelated files protected")
    print("All retention tests PASSED.")
