"""Check Git history and tracked files for common high-confidence credentials."""
import re
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
patterns = {
    "private key": rb"-----BEGIN (?:[A-Z0-9]+ )*PRIVATE KEY-----",
    "GitHub access token": rb"\b(?:gh[pousr]_[a-zA-Z0-9]{30,}|github_pat_[a-zA-Z0-9_]{40,})\b",
    "OpenAI-style secret": rb"\bsk-(?:proj-|svcacct-)?[A-Za-z0-9_-]{30,}\b",
    "AWS access key ID": rb"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b",
    "Google API key": rb"\bAIza[0-9A-Za-z_-]{35}\b",
    "Slack token": rb"\bxox[baprs]-[0-9A-Za-z-]{15,}\b",
    "URL credentials": rb"https?://[^\s:/@]{1,80}:[^\s/@]{8,}@[^\s/]+",
}
compiled = {name: re.compile(pattern) for name, pattern in patterns.items()}
sensitive_path = re.compile(
    r"(?:^|/)(?:\.env(?:\..+)?|id_(?:rsa|ed25519)|google-services\.json|"
    r"GoogleService-Info\.plist|local\.properties|key\.properties|service-account\.json)$|"
    r"\.(?:jks|keystore|p12|pfx|mobileprovision|p8|key|pem|onnx|safetensors)$",
    re.IGNORECASE,
)


def git(*args):
    return subprocess.check_output(["git", "-C", str(root), *args])


def scan(data, path, findings):
    for name, pattern in compiled.items():
        if pattern.search(data):
            findings.add((name, path))


def main():
    findings = set()
    tracked = [path.decode("utf-8", "replace") for path in git("ls-files", "-z").split(b"\0") if path]
    for path in tracked:
        if sensitive_path.search(path):
            findings.add(("sensitive filename", path))
        file = root / path
        if file.is_file():
            scan(file.read_bytes(), path, findings)

    objects = {}
    for line in git("rev-list", "--objects", "--all").splitlines():
        identifier, _, path = line.partition(b" ")
        objects[identifier] = path.decode("utf-8", "replace")
    with subprocess.Popen(["git", "-C", str(root), "cat-file", "--batch"],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE) as process:
        for identifier, path in objects.items():
            process.stdin.write(identifier + b"\n")
            process.stdin.flush()
            header = process.stdout.readline().split()
            if len(header) != 3:
                raise RuntimeError("Unexpected Git object header")
            data = process.stdout.read(int(header[2]))
            process.stdout.read(1)
            if header[1] == b"blob":
                if sensitive_path.search(path):
                    findings.add(("historical sensitive filename", path))
                scan(data, path, findings)
        process.stdin.close()
        if process.wait() != 0:
            raise RuntimeError("Git history scan failed")
    if findings:
        for category, path in sorted(findings):
            print(f"{category}: {path}", file=sys.stderr)
        return 1
    print(f"No configured credential patterns or sensitive paths in {len(tracked)} tracked files and {len(objects)} historical objects.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
