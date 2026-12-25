#!/usr/bin/env python3
"""Exact native and remote-consumer qualification of the standalone package.

Run from a clean checkout of a published candidate commit with Swift 6.4.2.
No path-package substitutions, local mirrors, or shared dependency cache.
"""
import argparse
import datetime
import hashlib
import json
import pathlib
import platform
import re
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
URLS = {"swift-kv": "https://github.com/ThorFuchs/Swift-KV.git",
        "swift-json": "https://github.com/ThorFuchs/Swift-JSON.git",
        "swift-kv-json": "https://github.com/ThorFuchs/Swift-KV-JSON.git"}
FLAGS = ["-Xswiftc", "-strict-concurrency=complete", "-Xswiftc", "-strict-memory-safety",
         "-Xswiftc", "-Werror", "-Xswiftc", "StrictMemorySafety"]


def require(condition, reason):
    if not condition:
        raise RuntimeError(reason)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", required=True, type=pathlib.Path)
    args = parser.parse_args()
    out = args.output_dir.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"format": "swift-kv-json-k1-r2-remote-v1", "status": "HOLD",
              "recordedAtUTC": datetime.datetime.now(datetime.timezone.utc).isoformat(),
              "host": platform.platform(), "architecture": platform.machine(), "steps": [],
              "notAdmitted": ["stable release", "unobserved Apple SDK/runtime", "K2"]}
    receipt = out / "qualification.json"

    def run(label, command, cwd=ROOT, timeout=900):
        p = subprocess.run([str(x) for x in command], cwd=cwd, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=timeout)
        (out / (label + ".log")).write_bytes(p.stdout)
        report["steps"].append({"name": label, "exitCode": p.returncode,
                                "logSHA256": hashlib.sha256(p.stdout).hexdigest()})
        require(p.returncode == 0, label + ": nonzero exit; see log")
        print("PASS", label, flush=True)
        return p.stdout.decode("utf-8", errors="replace")

    def pins(package, expected):
        resolved = json.loads((package / "Package.resolved").read_text())["pins"]
        actual = {p["identity"]: p for p in resolved}
        require(set(actual) == set(expected), "unexpected resolution identities")
        for identity, revision in expected.items():
            entry = actual[identity]
            require(entry["kind"] == "remoteSourceControl" and entry["location"] == URLS[identity]
                    and entry["state"]["revision"] == revision, "pin mismatch: " + identity)
        return {key: obj["state"] for key, obj in actual.items()}

    def checkouts(label, scratch, expected):
        for identity, revision in expected.items():
            candidates = [p for p in (scratch/"checkouts").iterdir() if p.name.lower() == identity]
            require(len(candidates) == 1, "actual checkout missing: " + identity)
            result = run(label + "-" + identity, ["git", "-C", candidates[0], "rev-parse", "HEAD"]).strip()
            require(result == revision, "actual checkout mismatch: " + identity)

    def verify_https(log, identities):
        for identity in identities:
            require("Fetched " + URLS[identity] in log, "no actual HTTPS fetch evidence: " + identity)

    def tool(name):
        return ["xcrun", name] if platform.system() == "Darwin" else [name]

    try:
        report["sourceCommit"] = run("commit", ["git", "rev-parse", "HEAD"]).strip()
        report["sourceTree"] = run("tree", ["git", "rev-parse", "HEAD^{tree}"]).strip()
        require(not run("git-status", ["git", "status", "--porcelain", "--untracked-files=no"]), "tracked source dirty")
        report["swift"] = run("compiler", tool("swift") + ["--version"]).strip()
        require(re.search(r"Swift version 6\.4\.2(?:\s|$)", report["swift"]), "exact Swift 6.4.2 required")
        if platform.system() == "Darwin":
            require(platform.machine() == "arm64", "Apple Silicon required")
            report["xcode"] = run("xcode", ["xcodebuild", "-version"]).strip()
            report["sdk"] = run("sdk", ["xcrun", "--sdk", "macosx", "--show-sdk-version"]).strip()
            report["macOS"] = run("macos", ["sw_vers"]).strip()
        # The committed lock file names the versions under test.
        locked = {p["identity"]: p["state"]
                  for p in json.loads((ROOT/"Package.resolved").read_text())["pins"]}
        require(set(locked) == {"swift-kv", "swift-json"} and all("version" in s for s in locked.values()),
                "the lock file must name released versions of Swift-KV and Swift-JSON")
        expected = {name: state["revision"] for name, state in locked.items()}
        pins(ROOT, expected)
        provenance = json.loads((ROOT/"Evidence/K1-R2/provenance.json").read_text())
        for name, digest in provenance["sourceAndTestSHA256"].items():
            require(sha(ROOT/name) == digest, "migrated source/test/doc drift: " + name)
        report["sourceSHA256"] = {name: sha(ROOT/name) for name in
                                  sorted(set(provenance["sourceAndTestSHA256"]) | {
                                  "Package.swift", "Package.resolved", "Specification/KV-K1-JSON.md",
                                  "Tools/qualify.py", "Tools/Consumer.swift", "Tools/DocExample.swift",
                                  "Evidence/K1-R2/prior-public-api.json", "Evidence/K1-R2/provenance.json"})}
        report["status"] = "FAIL"
        scratch = out / "package-build"
        opts = ["--package-path", ROOT, "--scratch-path", scratch, "--disable-dependency-cache"]
        report["tests"] = {}
        for mode in ("debug", "release"):
            log = run("tests-" + mode, tool("swift") + ["test", *opts, "-c", mode, *FLAGS])
            counts = sorted(int(n) for n in re.findall(r"Test run with (\d+) tests[^\n]*passed", log))
            require(counts == [4, 12], "unexpected test counts: " + str(counts))
            report["tests"][mode] = sum(counts)
            if mode == "debug":
                verify_https(log, expected)
        checkouts("root-checkout", scratch, expected)
        report["rootPins"] = pins(ROOT, expected)

        # Independent, actual SCM resolution from the published commit. The
        # executable uses all three products, not a local package path or mirror.
        consumer = out / "consumer"
        for name, source in [("Probe", "Consumer.swift"), ("DocExample", "DocExample.swift")]:
            directory = consumer / "Sources" / name
            directory.mkdir(parents=True)
            shutil.copyfile(ROOT/"Tools"/source, directory/"main.swift")
        code = re.findall(r"^`{3}swift\s*\n(.*?)^`{3}\s*$",
                          (ROOT/"Sources/KVJSON/KVJSON.docc/GettingStarted.md").read_text(), re.M | re.S)
        require(len(code) == 1 and code[0] == (ROOT/"Tools/DocExample.swift").read_text(), "DocC example drift")
        revision = report["sourceCommit"]
        request = dict(expected, **{"swift-kv-json": revision})
        dep = f'''.package(url: "{URLS['swift-kv']}", exact: "{locked['swift-kv']['version']}"),
        .package(url: "{URLS['swift-json']}", exact: "{locked['swift-json']['version']}"),
        .package(url: "{URLS['swift-kv-json']}", revision: "{revision}")'''
        products = '''.product(name: "KV", package: "Swift-KV"),
        .product(name: "JSON", package: "Swift-JSON"),
        .product(name: "KVJSON", package: "Swift-KV-JSON")'''
        manifest = f'''// swift-tools-version: 6.4
import PackageDescription
let package = Package(name: "KVJSONRemoteWitness", platforms: [.macOS(.v15), .iOS(.v18)],
 dependencies: [{dep}], targets: [
 .executableTarget(name: "Probe", dependencies: [{products}]),
 .executableTarget(name: "DocExample", dependencies: [{products}])], swiftLanguageModes: [.v6])
'''
        (consumer/"Package.swift").write_text(manifest)
        cs = out/"consumer-build"
        copts = ["--package-path", consumer, "--scratch-path", cs, "--disable-dependency-cache", "-c", "release"]
        log = run("remote-consumer", tool("swift") + ["run", *copts, *FLAGS, "Probe"])
        verify_https(log, request)
        require("PASS K1R2:" in log, "consumer did not execute")
        checkouts("consumer-checkout", cs, request)
        report["consumerPins"] = pins(consumer, request)
        require(run("consumer-tree", ["git", "-C", cs/"checkouts/Swift-KV-JSON", "rev-parse", "HEAD^{tree}"]).strip()
                == report["sourceTree"], "remote tree differs from qualified checkout")
        report["remoteConsumer"] = "PASS"
        example = run("doc-example", tool("swift") + ["run", *copts, *FLAGS, "DocExample"])
        require("PASS KVJSONConsumerWitness:" in example, "DocC example did not execute")
        report["docExample"] = "PASS"

        # Resolve public declarations from the standalone compiled module.
        module = pathlib.Path(run("build-path", tool("swift") + ["build", *opts, "-c", "release", "--show-bin-path"]).strip())
        target = json.loads(run("target", tool("swiftc") + ["-print-target-info"]))["target"]["triple"]
        graphs = out/"symbols"
        graphs.mkdir()
        # Unlike swiftc, the extractor doesn't infer an SDK on macOS.
        sdk = (["-sdk", run("sdk-path", ["xcrun", "--sdk", "macosx", "--show-sdk-path"]).strip()]
               if platform.system() == "Darwin" else [])
        run("symbols", tool("swift-symbolgraph-extract") + ["-module-name", "KVJSON", "-I", module,
             "-I", module/"Modules", *sdk, "-target", target, "-minimum-access-level", "public",
             "-skip-synthesized-members", "-output-dir", graphs])
        symbols = []
        for g in graphs.glob("*.symbols.json"):
            symbols += json.loads(g.read_text())["symbols"]
        actual = sorted([{"identifier": s["identifier"]["precise"], "path": "/".join(s["pathComponents"]),
                         "declaration": "".join(f["spelling"] for f in s.get("declarationFragments", []))}
                         for s in symbols], key=lambda s: s["identifier"])
        prior = json.loads((ROOT/"Evidence/K1-R2/prior-public-api.json").read_text())["symbols"]
        require(actual == prior and len(actual) == 32, "public API differs from K1-R2 review")
        require(not [s for s in symbols if "location" in s and not s.get("docComment")], "public documentation missing")
        report["publicAPISymbols"] = 32
        run("docc", tool("docc") + ["convert", ROOT/"Sources/KVJSON/KVJSON.docc",
                     "--additional-symbol-graph-dir", graphs, "--output-dir", out/"KVJSON.doccarchive",
                     "--fallback-display-name", "KVJSON", "--fallback-bundle-identifier",
                     "org.swift-kv.KVJSON", "--warnings-as-errors"])
        report["doccRenderedRecords"] = len(list((out/"KVJSON.doccarchive/data").rglob("*.json")))
        require(pins(ROOT, expected) == report["rootPins"], "root pins changed")
        require(not run("git-status-after", ["git", "status", "--porcelain", "--untracked-files=no"]), "tracked source modified")
        for name, digest in report["sourceSHA256"].items():
            require(sha(ROOT/name) == digest, "source changed during run: " + name)
        report["status"] = "PASS"
    except Exception as exc:
        report["reason"] = f"{type(exc).__name__}: {exc}"
        print(report["status"], report["reason"], file=sys.stderr)
    finally:
        receipt.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
