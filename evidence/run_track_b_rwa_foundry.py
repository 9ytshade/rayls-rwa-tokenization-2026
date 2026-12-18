#!/usr/bin/env python3
"""
Phase 1.2 Track B Reproducible Foundry Runner & JSON Exporter (WSL Ubuntu).

Executes two cleanly separated verification environments (Rule 2.5.5):
1. Upstream `raylsnetwork/rayls-sovereign-contracts` pinned at commit
   `ed8863885c8ed5d5d317d47a34c063907192687a`:
   - `InstitutionalRwaLifecycleAudit.t.sol` (ERC-1155 DvP custody lock, Enygma swap
     boundaries, Guard OFF vs ON selective bank/asset quarantine, DvpTeleport AuthV3)
   - Upstream unit suites (`RaylsErc1155DvpHandler_AccessControl`,
     `EnygmaDvpIntegration_WithdrawBinding`, `TokenFreezeManagerV1_FreezeFlow`,
     `TokenHandlers_StatusGuards`)
2. Isolated Blockscout-verified Rayls Mainnet (`72957`) TokenOne contract suite:
   - Fetches exact verified Solidity source trees for `NF01` (`CompliantERC20`) and
     `TKONE01` (`RwaVaultV3`) from `explorer.rayls.com/api/v2/smart-contracts/{addr}`
   - Compiles & runs `TokenOneVerifiedContractAudit.t.sol` in an isolated Foundry workspace.

Writes `evidence/foundry_rwa_lifecycle_audit.json` and updates `evidence/CHECKSUMS.sha256`.
"""

from __future__ import annotations

import hashlib
import json
import os
import shutil
import subprocess
from datetime import datetime, timezone
from pathlib import Path

EVIDENCE_DIR = Path(__file__).resolve().parent
UPSTREAM_TEST_SRC = EVIDENCE_DIR / "InstitutionalRwaLifecycleAudit.t.sol"
TOKENONE_TEST_SRC = EVIDENCE_DIR / "TokenOneVerifiedContractAudit.t.sol"
OUT_JSON = EVIDENCE_DIR / "foundry_rwa_lifecycle_audit.json"
CHECKSUMS_FILE = EVIDENCE_DIR / "CHECKSUMS.sha256"

WORK_ROOT = Path.home() / "w4_audit"
UPSTREAM_DIR = WORK_ROOT / "rayls-sovereign-contracts"
TOKENONE_DIR = WORK_ROOT / "tokenone_rwa_audit"

TARGET_COMMIT = "ed8863885c8ed5d5d317d47a34c063907192687a"
UPSTREAM_URL = "https://github.com/raylsnetwork/rayls-sovereign-contracts.git"

TOKENONE_CONTRACTS = {
    "NF01": "0x36f480c489F4cF6AAcF91C7605504a840060e376",
    "TKONE01": "0x8ffF24202C1360324571DF9cA8AFf5137A963492",
}

UPSTREAM_ERROR_SIGS = [
    "RaylsAccessManaged__Unauthorized(address)",
    "RaylsAccessManaged__ContractPaused()",
    "ParticipantStorageReplicaV1__ParticipantNotActive(uint256)",
    "TokenFreezeManagerV1__TokenFrozenForParticipant(bytes32,uint256)",
    "RaylsApp__PrivacyNodeNotActive(address,uint8)",
    "RaylsErc1155DvpHandler__SwapValidityOutOfRange(uint64,uint64,uint64)",
]

TOKENONE_ERROR_SIGS = [
    "CannotReceive(address)",
    "CannotTransfer(address,address,uint256,uint256)",
    "InsufficientUnfrozenBalance(address,uint256,uint256,uint256)",
    "ReportStale(uint64,uint64)",
    "ReportDeviationTooHigh(uint256,uint256,uint16)",
    "InsufficientIdleBalance(uint256,uint256)",
    "ERC4626ExceededMaxWithdraw(address,uint256,uint256)",
]


def run_cmd(cmd: list[str], cwd: Path | None = None) -> tuple[int, str, str]:
    env = os.environ.copy()
    env["PATH"] = f"{Path.home()}/.foundry/bin:{Path.home()}/.local/bin:" + env.get("PATH", "")
    res = subprocess.run(cmd, cwd=cwd, env=env, capture_output=True, text=True)
    return res.returncode, res.stdout, res.stderr


def cast_sig(sig: str) -> str:
    rc, out, err = run_cmd(["cast", "sig", sig])
    if rc == 0 and out.strip().startswith("0x"):
        return out.strip()
    raise RuntimeError(f"cast sig failed for {sig}: {err}")


def parse_forge_json(raw_stdout: str) -> dict:
    start = raw_stdout.find("{")
    if start == -1:
        raise ValueError(f"No JSON found in forge output: {raw_stdout[:400]}")
    return json.loads(raw_stdout[start:])


def summarize_forge_json(parsed: dict) -> dict:
    suite_summary = {}
    for contract_key, contract_data in parsed.items():
        test_results = {}
        passed = failed = skipped = 0
        for tname, tinfo in contract_data.get("test_results", {}).items():
            status = tinfo.get("status")
            if status == "Success":
                passed += 1
            elif status == "Skipped":
                skipped += 1
            else:
                failed += 1
            gas = None
            kind = tinfo.get("kind", {})
            if isinstance(kind, dict) and "Unit" in kind:
                gas = kind["Unit"].get("gas")
            test_results[tname] = {
                "status": status,
                "gas": gas,
                "reason": tinfo.get("reason"),
            }
        suite_summary[contract_key] = {
            "passed": passed,
            "failed": failed,
            "skipped": skipped,
            "tests": test_results,
        }
    return suite_summary


def ensure_upstream_repo() -> str:
    if not UPSTREAM_DIR.exists():
        UPSTREAM_DIR.mkdir(parents=True)
        run_cmd(["git", "init"], cwd=UPSTREAM_DIR)
        run_cmd(["git", "remote", "add", "origin", UPSTREAM_URL], cwd=UPSTREAM_DIR)
    rc, remote_url, err = run_cmd(["git", "remote", "get-url", "origin"], cwd=UPSTREAM_DIR)
    if rc != 0 or remote_url.strip().removesuffix(".git") != UPSTREAM_URL.removesuffix(".git"):
        raise RuntimeError(f"Unexpected origin: {remote_url.strip() or err.strip()}")

    rc, head_out, _ = run_cmd(["git", "rev-parse", "HEAD"], cwd=UPSTREAM_DIR)
    if rc != 0 or head_out.strip() != TARGET_COMMIT:
        rc, _, err = run_cmd(["git", "fetch", "--depth", "1", "origin", TARGET_COMMIT], cwd=UPSTREAM_DIR)
        if rc != 0:
            raise RuntimeError(f"Failed to fetch pinned commit {TARGET_COMMIT}: {err}")
        rc, _, err = run_cmd(["git", "checkout", "--detach", "FETCH_HEAD"], cwd=UPSTREAM_DIR)
        if rc != 0:
            raise RuntimeError(f"Failed to checkout pinned commit {TARGET_COMMIT}: {err}")
        rc, head_out, _ = run_cmd(["git", "rev-parse", "HEAD"], cwd=UPSTREAM_DIR)

    head_sha = head_out.strip()
    if head_sha != TARGET_COMMIT:
        raise RuntimeError(f"Expected {TARGET_COMMIT}, got {head_sha}")
    return head_sha


def setup_tokenone_isolated_project() -> dict:
    if TOKENONE_DIR.exists():
        shutil.rmtree(TOKENONE_DIR)
    (TOKENONE_DIR / "src").mkdir(parents=True)
    (TOKENONE_DIR / "test").mkdir(parents=True)
    (TOKENONE_DIR / "lib").mkdir(parents=True)

    # Reuse forge-std from upstream checkout without duplicating git clone
    os.symlink(UPSTREAM_DIR / "lib" / "forge-std", TOKENONE_DIR / "lib" / "forge-std")

    meta = {}
    for label, addr in TOKENONE_CONTRACTS.items():
        url = f"https://explorer.rayls.com/api/v2/smart-contracts/{addr}"
        out = None
        for _ in range(2):
            try:
                out = subprocess.check_output(["curl", "-4", "-sS", "--max-time", "60", url], text=True)
                break
            except subprocess.CalledProcessError:
                continue
        if out is None:
            raise RuntimeError(f"Failed to fetch Blockscout verified source for {label} ({addr})")
        sc = json.loads(out)
        if not sc.get("is_verified"):
            raise RuntimeError(f"{label} ({addr}) is not verified on Blockscout")
        main_name = "CompliantERC20.sol" if label == "NF01" else "RwaVaultV3.sol"
        main_path = TOKENONE_DIR / "src" / main_name
        main_path.write_text(sc["source_code"], encoding="utf-8")
        for extra in sc.get("additional_sources", []):
            rel = extra["file_path"]
            dest = TOKENONE_DIR / "src" / rel
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_text(extra["source_code"], encoding="utf-8")
        meta[label] = {
            "address": addr,
            "contract_name": sc.get("name"),
            "compiler_version": sc.get("compiler_version"),
            "evm_version": sc.get("evm_version"),
            "optimization_runs": sc.get("optimization_runs"),
            "main_source_sha256": hashlib.sha256(main_path.read_bytes()).hexdigest(),
        }

    (TOKENONE_DIR / "foundry.toml").write_text(
        '[profile.default]\n'
        'src = "src"\n'
        'test = "test"\n'
        'out = "out"\n'
        'libs = ["lib"]\n'
        'solc_version = "0.8.24"\n'
        'evm_version = "cancun"\n'
        'remappings = [\n'
        '  "@openzeppelin/contracts/=src/node_modules/@openzeppelin/contracts/",\n'
        '  "forge-std/=lib/forge-std/src/"\n'
        ']\n',
        encoding="utf-8",
    )
    shutil.copy2(TOKENONE_TEST_SRC, TOKENONE_DIR / "test" / "TokenOneVerifiedContractAudit.t.sol")
    return meta


def main() -> None:
    WORK_ROOT.mkdir(parents=True, exist_ok=True)
    head_sha = ensure_upstream_repo()

    dest_test = UPSTREAM_DIR / "src" / "test" / "unit" / "security" / "InstitutionalRwaLifecycleAudit.t.sol"
    shutil.copy2(UPSTREAM_TEST_SRC, dest_test)

    _, forge_ver, _ = run_cmd(["forge", "--version"])
    _, solc_ver, _ = run_cmd(["solc", "--version"])

    upstream_suites = {}
    for label, path in [
        ("InstitutionalRwaLifecycleAudit", "src/test/unit/security/InstitutionalRwaLifecycleAudit.t.sol"),
        ("RaylsErc1155DvpHandler_AccessControl_Upstream", "src/test/unit/security/RaylsErc1155DvpHandler_AccessControl.t.sol"),
        ("EnygmaDvpIntegration_WithdrawBinding_Upstream", "src/test/unit/enygma/EnygmaDvpIntegration_WithdrawBinding.t.sol"),
        ("TokenFreezeManagerV1_FreezeFlow_Upstream", "src/test/unit/access-control/TokenFreezeManagerV1_FreezeFlow.t.sol"),
        ("TokenHandlers_StatusGuards_Upstream", "src/test/unit/security/TokenHandlers_StatusGuards.t.sol"),
    ]:
        rc_j, out_j, err_j = run_cmd(["forge", "test", "--match-path", path, "--json"], cwd=UPSTREAM_DIR)
        if rc_j != 0:
            raise RuntimeError(f"Upstream suite {label} failed ({rc_j}):\n{err_j}\n{out_j}")
        upstream_suites[label] = {
            "exit_code": rc_j,
            "path": path,
            "contracts": summarize_forge_json(parse_forge_json(out_j)),
        }

    _, trace_up, _ = run_cmd(
        ["forge", "test", "--match-path", "src/test/unit/security/InstitutionalRwaLifecycleAudit.t.sol", "-vvv"],
        cwd=UPSTREAM_DIR,
    )

    tokenone_meta = setup_tokenone_isolated_project()
    rc_t, out_t, err_t = run_cmd(["forge", "test", "--json"], cwd=TOKENONE_DIR)
    if rc_t != 0:
        raise RuntimeError(f"TokenOne verified source suite failed ({rc_t}):\n{err_t}\n{out_t}")
    _, trace_t1, _ = run_cmd(["forge", "test", "-vvv"], cwd=TOKENONE_DIR)

    payload = {
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "track": "Track B - Separated Local Foundry RWA Lifecycle Verification",
        "scope_disclaimers": {
            "upstream_sovereign_scope": (
                "Executed locally in Foundry EVM against unmodified upstream raylsnetwork/rayls-sovereign-contracts "
                f"at commit {TARGET_COMMIT}. Does not represent private institutional validator runtime telemetry."
            ),
            "verified_mainnet_source_scope": (
                "Compiled locally in an isolated Foundry workspace from exact Blockscout-verified source trees for "
                "Rayls Mainnet NF01 and TKONE01 using MockAllowlistCompliance and MockBrlStable; does not query live "
                "investor balances or multisig signers."
            ),
        },
        "pinned_upstream_commit": head_sha,
        "toolchain": {
            "forge_version": forge_ver.strip().splitlines()[0] if forge_ver else "",
            "solc_version": solc_ver.strip().splitlines()[-1] if solc_ver else "",
        },
        "custom_error_selectors": {
            "upstream": {sig: cast_sig(sig) for sig in UPSTREAM_ERROR_SIGS},
            "tokenone_verified": {sig: cast_sig(sig) for sig in TOKENONE_ERROR_SIGS},
        },
        "upstream_rayls_sovereign_suites": upstream_suites,
        "upstream_custom_audit_trace": trace_up,
        "verified_mainnet_tokenone_suite": {
            "contract_sources_metadata": tokenone_meta,
            "exit_code": rc_t,
            "contracts": summarize_forge_json(parse_forge_json(out_t)),
            "trace": trace_t1,
        },
    }

    OUT_JSON.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")

    # Regenerate CHECKSUMS.sha256 for all committed evidence artifacts
    checksum_targets = [
        "verify_multivm_rwa_telemetry.py",
        "multivm_rwa_telemetry.json",
        "InstitutionalRwaLifecycleAudit.t.sol",
        "TokenOneVerifiedContractAudit.t.sol",
        "run_track_b_rwa_foundry.py",
        "foundry_rwa_lifecycle_audit.json",
        "README.md",
    ]
    lines = []
    for fname in checksum_targets:
        fpath = EVIDENCE_DIR / fname
        if fpath.exists():
            digest = hashlib.sha256(fpath.read_bytes()).hexdigest()
            lines.append(f"{digest}  {fname}")
    CHECKSUMS_FILE.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"WROTE {OUT_JSON} and {CHECKSUMS_FILE} ({len(lines)} checksums)")


if __name__ == "__main__":
    main()
