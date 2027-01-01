"""Install signed native Linux game releases, sharing data with Windows."""
import base64
import collections
import contextlib
import hashlib
import http.client
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time
from urllib.request import Request, urlopen
import zipfile
import zlib

MIB = 1024**2
RECEIPT = "WorldRace-Linux.update"
LEGACY_FILES = ("WorldRace.x86_64", "WorldRace.pck", "Licenses.txt")
FILES = ("WorldRace.x86_64", *(f"WorldRace-Data-{n:02d}.pck" for n in range(1, 5)), "Licenses.txt")


def resource(name):
    if __loader__ and hasattr(__loader__, "archive"):
        with zipfile.ZipFile(__loader__.archive) as source:
            return source.read(name)
    return Path(__file__).with_name(name).read_bytes()


PROJECT = resource("Repository.txt").decode("ascii").strip()
BASE = "https://github.com/" + PROJECT + "/releases/"


def number(value):
    if not re.fullmatch(r"[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}", value):
        raise ValueError("Invalid version")
    return tuple(map(int, value.split(".")))


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def spans(file):
    position = 0
    for block in file["blocks"]:
        layout = block.get("writes", [[0, position, block["length"]]])
        yield block, layout
        position += block["length"]


def validate(data):
    names = LEGACY_FILES if data["format"] == 2 else FILES
    if (data["format"] not in (2, 3) or data["platform"] != "linux-x86_64" or
            tuple(file["name"] for file in data["files"]) != names):
        raise ValueError("Not a World Race Linux x86-64 release")
    current = number(data["version"])
    packages = data["packages"]
    if not 0 < len(packages) <= 1024:
        raise ValueError("Invalid package count")
    for p in packages:
        if p.get("raw", False) is True:
            allowed = data["format"] == 3 and p["name"] in FILES
        else:
            allowed = "raw" not in p and re.fullmatch(r"WorldRace-(?:Linux-)?[0-9]{3}\.bin", p["name"])
        if (not allowed or
                number(p["version"]) > current or not 0 < p["size"] < 2**31 or
                not re.fullmatch("[a-f0-9]{64}", p["sha"])):
            raise ValueError("Invalid package")
    for file in data["files"]:
        if not 0 < file["size"] <= 64*1024**3 or not re.fullmatch("[a-f0-9]{64}", file["sha"]):
            raise ValueError("Invalid file")
        regions = []
        for b, writes in spans(file):
            if (not 0 <= b["pack"] < len(packages) or not 0 < b["length"] <= 16*MIB or
                    not 0 < b["size"] <= 17*MIB or not re.fullmatch("[a-f0-9]{64}", b["sha"]) or
                    not 0 <= b["offset"] <= packages[b["pack"]]["size"] - b["size"] or not writes):
                raise ValueError("Invalid block")
            if (data["format"] == 3 and "writes" in b or
                    packages[b["pack"]].get("raw") and b["length"] != b["size"]):
                raise ValueError("Invalid block layout")
            for src, dst, size in writes:
                if not 0 < size <= b["length"] or not 0 <= src <= b["length"] - size:
                    raise ValueError("Invalid source range")
                regions.append((dst, size))
        end = 0
        for offset, length in sorted(regions):
            if offset != end:
                raise ValueError("Overlapping or missing file ranges")
            end += length
        if end != file["size"]:
            raise ValueError("Invalid file length")
    return data


def authenticate(envelope, limit):
    if len(envelope) > limit:
        raise ValueError("Oversized update")
    sig, payload = [base64.b64decode(line, validate=True) for line in envelope.splitlines()]
    with tempfile.TemporaryDirectory() as temp:
        key, signature = Path(temp)/"public.pem", Path(temp)/"signature"
        key.write_bytes(resource("UpdateKey.pem"))
        signature.write_bytes(sig)
        result = subprocess.run(["openssl", "dgst", "-sha256", "-verify", str(key),
                                 "-signature", str(signature)], input=payload, capture_output=True)
        if result.returncode:
            raise ValueError("Invalid World Race signature")
    return json.loads(payload)


def verify(envelope):
    return validate(authenticate(envelope, 4*MIB))


def latest():
    request = Request(BASE + "latest/download/" + RECEIPT, headers={"Cache-Control": "no-cache"})
    with urlopen(request, timeout=15) as response:
        if not response.url.startswith("https://"):
            raise ValueError("Insecure release URL")
        envelope = response.read(4*MIB+1)
    return verify(envelope), envelope


def unpack(block, encoded):
    decoder = zlib.decompressobj(-15)
    raw = decoder.decompress(encoded, block["length"] + 1)
    if (len(encoded) != block["size"] or not decoder.eof or decoder.unused_data or
            len(raw) != block["length"] or hashlib.sha256(raw).hexdigest() != block["sha"]):
        raise ValueError("Invalid game download")
    return raw


@contextlib.contextmanager
def remote(package, start, end):
    url = BASE + "download/v" + package["version"] + "/" + package["name"]
    headers = {"Accept-Encoding": "identity", "User-Agent": "WorldRace-Linux/1"}
    if start or end != package["size"]:
        headers["Range"] = f"bytes={start}-{end-1}"
    with urlopen(Request(url, headers=headers), timeout=70) as stream:
        if not stream.url.startswith("https://"):
            raise ValueError("Insecure package URL")
        if stream.status == 206:
            if stream.headers.get("Content-Range") != f"bytes {start}-{end-1}/{package['size']}":
                raise OSError("Unexpected HTTP byte range")
        elif stream.status == 200:
            # Some mirrors ignore Range. Skip the prefix without keeping it in RAM.
            while start:
                chunk = stream.read(min(start, MIB))
                if not chunk:
                    raise OSError("Truncated package")
                start -= len(chunk)
        else:
            raise OSError(f"Unexpected download status {stream.status}")
        yield stream


def groups(blocks):
    group = []
    end = -1
    for b in sorted(blocks, key=lambda x: x["offset"]):
        if group and b["offset"] != end:
            yield group
            group = []
        group.append(b)
        end = b["offset"] + b["size"]
    if group:
        yield group


def transfer(package, blocks, receive, fetch):
    # Retry only from the first unverified block, even for a long range.
    for group in groups(blocks):
        end = group[-1]["offset"] + group[-1]["size"]
        index = retries = 0
        while index < len(group):
            try:
                with fetch(package, group[index]["offset"], end) as stream:
                    while index < len(group):
                        b = group[index]
                        data = stream.read(b["size"])
                        if len(data) != b["size"]:
                            raise OSError("Interrupted download")
                        if package.get("raw"):
                            if hashlib.sha256(data).hexdigest() != b["sha"]:
                                raise ValueError("Invalid game download")
                            receive(b, data)
                        else:
                            receive(b, unpack(b, data))
                        index += 1
                        retries = 0
            except (OSError, http.client.HTTPException):
                if retries >= 3:
                    raise
                time.sleep(2**retries)
                retries += 1


def checked(directory, file):
    path = directory/file["name"]
    return (not path.is_symlink() and path.is_file() and path.stat().st_size == file["size"]
            and digest(path) == file["sha"])


def installed(home):
    marker = home/"active"
    if not marker.is_file():
        return None, None
    token = marker.read_text(encoding="ascii").strip()
    if not re.fullmatch("game-[0-9a-f]{64}", token):
        raise ValueError("Invalid local installation")
    folder = home/token
    if folder.is_symlink():
        raise ValueError("Invalid installation folder")
    envelope = (folder/RECEIPT).read_bytes()
    if token != "game-" + hashlib.sha256(envelope).hexdigest():
        raise ValueError("Invalid installation record")
    return folder, verify(envelope)


def atomic(path, data):
    with tempfile.TemporaryDirectory(dir=path.parent) as temp:
        tmp = Path(temp)/"new"
        tmp.write_bytes(data)
        tmp.replace(path)


def remove_files(folder, data):
    names = LEGACY_FILES if data["format"] == 2 else FILES
    for name in (*names, RECEIPT):
        (folder/name).unlink(missing_ok=True)
    with contextlib.suppress(OSError):
        folder.rmdir()  # Leave any user-created files alone.


def install(home, envelope, report=print, fetch=remote):
    """Call under the launcher lock. The old installation stays active until verification."""
    data = verify(envelope)
    home.mkdir(parents=True, exist_ok=True)
    old, previous = installed(home)
    if previous and number(data["version"]) < number(previous["version"]):
        raise ValueError("Refusing to downgrade the installed game")
    dest = home/("game-" + hashlib.sha256(envelope).hexdigest())
    if previous and previous["version"] == data["version"] and dest != old:
        raise ValueError("Conflicting release with the same version")
    stage = home/("pending-" + dest.name[5:])
    if dest.is_symlink() or stage.is_symlink():
        raise ValueError("Invalid installation path")
    stage.mkdir(exist_ok=True)
    journal = stage/"resume"
    names = LEGACY_FILES if data["format"] == 2 else FILES
    for filename in (*names, RECEIPT, "resume"):
        if (stage/filename).is_symlink():
            raise ValueError("Unexpected link in working directory")
    # Verified previous files can supply matching ranges even when offsets moved.
    reusable = {}
    if previous:
        report("Checking installed data")
        for file in previous["files"]:
            if checked(old, file):
                for block, writes in spans(file):
                    for src, dst, size in writes:
                        reusable[(block["sha"], src, size)] = (file["name"], dst)
    records = {}
    if journal.exists():
        for line in journal.read_text("ascii", errors="ignore").splitlines():
            if re.fullmatch("[0-9a-f]{64} [0-9a-f]{64}", line):
                records[line[:64]] = line[65:]
    with contextlib.ExitStack() as stack:
        outputs, inputs = {}, {}
        missing = 0
        for file in data["files"]:
            name = file["name"]
            path = stage/name
            missing += max(0, file["size"] - (path.stat().st_size if path.exists() else 0))
            outputs[name] = stack.enter_context(path.open("r+b" if path.exists() else "w+b"))
        if shutil.disk_usage(home).free < missing + 32*MIB:
            raise OSError("Insufficient disk space")
        for file in data["files"]:
            outputs[file["name"]].truncate(file["size"])
        if old:
            for name in {name for name, pos in reusable.values()}:
                inputs[name] = stack.enter_context((old/name).open("rb"))
        log = stack.enter_context(journal.open("a", encoding="ascii", buffering=1))
        locations = collections.defaultdict(list)
        unique = {}
        for file in data["files"]:
            for block, writes in spans(file):
                key = block["sha"]
                unique[key] = block
                locations[key].extend((file["name"], *w) for w in writes)
        requests = collections.defaultdict(list)
        for key, block in unique.items():
            writes = locations[key]
            if key in records:
                h = hashlib.sha256()
                for name, src, dst, size in writes:
                    outputs[name].seek(dst)
                    h.update(outputs[name].read(size))
                if h.hexdigest() == records[key]:
                    continue
            if all((key, src, size) in reusable for _, src, _, size in writes):
                for name, src, dst, size in writes:
                    oldname, position = reusable[key, src, size]
                    inputs[oldname].seek(position)
                    outputs[name].seek(dst)
                    outputs[name].write(inputs[oldname].read(size))
            else:
                requests[block["pack"]].append(block)
        total = sum(b["size"] for items in requests.values() for b in items)
        done = 0

        def receive(b, raw):
            nonlocal done
            h = hashlib.sha256()
            for name, src, dst, size in locations[b["sha"]]:
                outputs[name].seek(dst)
                part = memoryview(raw)[src:src+size]
                outputs[name].write(part)
                h.update(part)
            log.write(b["sha"] + " " + h.hexdigest() + "\n")
            done += b["size"]
            report(f"{done/MIB:.1f} / {total/MIB:.1f} MiB")

        for index, blocks in requests.items():
            transfer(data["packages"][index], blocks, receive, fetch)
    report("Verifying game files")
    if not all(checked(stage, file) for file in data["files"]):
        journal.unlink(missing_ok=True)
        raise ValueError("Game files failed verification")
    journal.unlink(missing_ok=True)
    (stage/FILES[0]).chmod(0o755)
    atomic(stage/RECEIPT, envelope)
    if dest == old:
        # A repair can only replace files with the same signed hashes.
        for name in names:
            (stage/name).replace(dest/name)
        remove_files(stage, data)
    elif dest.exists():
        if ((dest/RECEIPT).read_bytes() != envelope or
                not all(checked(dest, f) for f in data["files"])):
            raise ValueError("Destination already in use")
        remove_files(stage, data)
    else:
        stage.rename(dest)
    atomic(home/"active", dest.name.encode("ascii"))
    if old and old != dest:
        remove_files(old, previous)
    return dest
