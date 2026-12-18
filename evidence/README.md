# Week 4 Evidence Package: Multi-VM RWA Telemetry & Institutional Controls

**Snapshot Timestamp (UTC):** `2026-12-17T07:24:50.846790+00:00`

## Track A Summary (Live Public Network Telemetry)

- **Rayls Public Mainnet (`72957`):** Anchored at block `16,631,554`, minimum base fee `48 gwei` (`0.001008 USDr` per 21,000 gas transfer).
- **Canonical `$RLS` Supply Burn & Staking Reconciliation:** Ethereum `$RLS` (`0xB5F7...0fbd`) `totalSupply = 9,919,119,410.1147195 $RLS` vs `10,000,000,000` TGE cap reconciles `80,880,589.8852805 $RLS` permanently removed from supply (`~80,880,589.89`); Mainnet `72957` staking contract `0x07E1...17E2` holds `309,632,783.81 $RLS`.
- **TokenOne Debentures (`NF01`, `NF02`, `NF03`):** Sum `35,000,000 tokens` (all three deploy identical `7,395`-byte bytecode footprint with distinct digests due to metadata/immutables; `NF01` verified `CompliantERC20`; combined mint logs reconcile `10M + 20M + 5M = 35M` via Blockscout tx logs).
- **`TKONE01` `RwaVaultV3` Accounting (`BRLT` underlying):** `idleAssets = 0`, `deployedCapital = 171662.874454`, `totalAssets = 171662.874454`, `totalSupply = 166312.028806` (`idle + deployed == totalAssets`: `True`).
- **Lagoon Async Vault (`RLSTKONE02`):** `RLSTKONE02` (`0x1811630B90e6966573e809270a5e9316A25DE6fe`) routes via `EIP-1967` proxy to `LagoonVaultImpl` (`0xd04DeaBa7fD06634764CbFfe140011C69063aC77`) and holds `258,013.557335451804696391` bridged `BRL1.p` across `255,126.954039521877394468` vault shares.
- **Multi-VM BUIDL Parity (`4 sampled chains`):** Ethereum `160,536,472.027549` + Avalanche `319,435,166.76` + Arbitrum `12,674,472.18` + Solana `365,780,181.70` = `858,426,292.667549` (`dual-RPC parity verified on all 3 EVM chains`).
- **Stellar `BENJI` Native Flags:** Authorized `1159694079.5407917` (`1412` accounts), unauthorized `25.1845626` (`1187` accounts), flags `auth_required=True`, `auth_revocable=True`, `auth_clawback_enabled=True`.

## Reproducing Track A & Track B

```bash
python3 evidence/verify_multivm_rwa_telemetry.py
python3 evidence/verify_multivm_rwa_telemetry.py --recheck
python3 evidence/run_track_b_rwa_foundry.py
cd evidence && sha256sum -c CHECKSUMS.sha256
```
