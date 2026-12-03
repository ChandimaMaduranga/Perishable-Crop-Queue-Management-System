from pathlib import Path
import subprocess
import tempfile

source = Path("cd").resolve()

with tempfile.TemporaryDirectory() as temp:
    root = Path(temp)

    private = root / "private.pem"
    public = root / "public.pem"

    subprocess.run([
        "openssl", "genpkey",
        "-algorithm", "RSA",
        "-pkeyopt", "rsa_keygen_bits:2048",
        "-out", str(private)
    ], check=True, capture_output=True)

    subprocess.run([
        "openssl", "pkey",
        "-in", str(private),
        "-pubout", "-out", str(public)
    ], check=True, capture_output=True)

    def test(name, build, expected, tamper=False,
             fail_deploy=False, pending=False):

        base = root / name
        scripts = base / "cd"
        scripts.mkdir(parents=True)

        (base / ".current-build").write_text("15\n")

        if pending:
            (base / ".pending-build").write_text("16\n")

        controller = (source / "auto-deploy.sh").read_text()

        old = 'DEPLOY_DIR="/opt/cropqueue"'
        assert controller.count(old) == 1

        controller = controller.replace(
            old, f'DEPLOY_DIR="{base}"'
        )

        (scripts / "auto-deploy.sh").write_text(controller)

        for filename in ["release.sh", "check-build.sh"]:
            (scripts / filename).write_text(
                (source / filename).read_text()
            )

        package = base / "package"

        subprocess.run([
            "bash", str(source / "release.sh"),
            "create", str(package), str(private),
            str(build), "a" * 40,
            "chandima0925/cropqueue-backend@sha256:" + "1" * 64,
            "chandima0925/cropqueue-frontend@sha256:" + "2" * 64
        ], check=True, capture_output=True)

        if tamper:
            with (package / "release.txt").open("a") as f:
                f.write("modified=true\n")

        (scripts / "fetch-release.sh").write_text(
            'set -e\n'
            f'bash cd/release.sh verify package "{public}" >&2\n'
            'cat package/release.txt\n'
        )

        for script in ["healthcheck", "backup-db", "deploy"]:
            rc = 1 if script == "deploy" and fail_deploy else 0

            (scripts / f"{script}.sh").write_text(
                f'echo {script} >> calls.log\nexit {rc}\n'
            )

        (scripts / "retention.py").write_text(
            'with open("calls.log", "a") as f:\n'
            '    f.write("retention\\n")\n'
        )

        result = subprocess.run(
            ["bash", str(scripts / "auto-deploy.sh")],
            capture_output=True, text=True
        )

        current = (base / ".current-build").read_text().strip()

        assert result.returncode == expected, (
            result.stdout + result.stderr
        )

        success = build > 15 and expected == 0

        assert current == (str(build) if success else "15")

        assert (base / ".pending-build").exists() == (
            fail_deploy or pending
        )

        log = base / "calls.log"

        if success:
            assert log.read_text().splitlines() == [
                "healthcheck", "backup-db", "deploy", "healthcheck", "retention"
            ]
        elif fail_deploy:
            assert log.read_text().splitlines() == [
                "healthcheck", "backup-db", "deploy"
            ]
        else:
            assert not log.exists()

        print(f"PASS: {name}")

    test("new-release", 16, 0)
    test("duplicate-release", 15, 0)
    test("old-release", 14, 0)
    test("tampered-release", 16, 1, tamper=True)
    test("deployment-failure", 16, 1, fail_deploy=True)
    test("unfinished-deployment", 17, 1, pending=True)

    print("\nAll 6 controller integration tests passed!")
