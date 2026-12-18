# What is the best blockchain for RWA tokenization in 2026?

No single blockchain wins every real-world asset tokenization workload in 2026, because issuers balance public DeFi composability, native transfer rules, privacy, and bank balance-sheet control differently. Ethereum, Solana (Token-2022), and Stellar are used for open money-market funds, Canton and ZKsync Prividium handle institutional clearing and fund servicing, and Rayls fits banks needing a private EVM ledger inside their firewall linked to public credit markets.

Live deployments span BUIDL, USDY, USYC, BENJI, Broadridge DLR, DTCC, Deutsche Bank DAMA 2, and 4 active Rayls Sovereign Privacy Nodes. All claims below are backed by reproducible multi-VM RPC telemetry (as of December 17, 2026) and 80 local Foundry tests I ran (all 80 passed, including DvP, freeze, KYC, and oracle checks) stored in [`evidence/`](evidence/README.md).

![Week 4 RWA Tokenization Comparison Cover](assets/cover.png)

> **Video Walkthrough & Preview:**  
> ![Animated Walkthrough Preview](assets/preview.gif)  
> Full single-character video explainer: [`assets/walkthrough.mp4`](assets/walkthrough.mp4) | Subtitles: [`assets/walkthrough.srt`](assets/walkthrough.srt)

---

## Multi-VM RWA comparison matrix (`as of 2026-12-17`)

| Platform / Architecture | Asset Compliance Primitive | Privacy & Audit Model | Verified Stage (as of Dec 17, 2026) | Verified Telemetry / Scope (Sources) | Best-Fit RWA Workload |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Ethereum & EVM L2s (`Arbitrum`, `Avalanche`)** | `EIP-1967` proxies, `ERC-4626` / `ERC-3643` allowlists | Public state, supplies, slots, and holder transfers | **Live Commercial:** [BUIDL](https://securitize.io/learn/press/blackrock-launches-first-tokenized-fund-buidl-on-the-ethereum-network), [USDY/OUSG](https://docs.ondo.finance/addresses), [USYC](https://www.circle.com/usyc), [JTRSY](https://github.com/centrifuge/protocol), [BENJI](https://docs.arbitrum.io/get-started/arbitrum-introduction) | `ETH BUIDL 160.54M`, `AVAX BUIDL 319.44M`, `ARB BUIDL 12.67M`, `ETH USDY 1.101B` (`9/9` dual-RPC match) | Public treasury liquidity, collateral composability |
| **Solana (`Token-2022`)** | Native `MintAuthority` + `FreezeAuthority` (`TokenzQd...xuEb`) | Public account state & freeze authority keys | **Live Commercial:** [BUIDL & Token-2022 Docs](https://www.solana-program.com/docs/token-2022) | `SOL BUIDL 365,780,181.70` (slot `482,520,552`), `SOL USYC 126.842589` | High-speed public fund liquidity with program-level freeze |
| **Stellar (`Horizon`)** | Native protocol flags (`auth_required`, `auth_revocable`, `auth_clawback_enabled`) | Public asset & trustline flags ([Stellar Access Docs](https://developers.stellar.org/docs/tokens/control-asset-access)) | **Live Commercial:** [Franklin Templeton BENJI](https://stellar.org/case-studies/franklin-templeton) | `1,159,694,079.54 BENJI` authorized (`1,412` accounts), `25.18` unauthorized (`1,187` accounts) | Protocol-native mutual fund trustlines & clawback |
| **Canton Network** | Sub-transaction `Daml` UTXO contracts | Stakeholder-only state visibility ([Canton Privacy Model](https://docs.canton.network/appdev/deep-dives/privacy-model)) | **Live Commercial:** [Broadridge DLR](https://www.broadridge.com/press-release/2026/broadridges-distributed-ledger-repo-processes-7-point-6-trillion-in-october), [DTCC Tokenization](https://www.dtcc.com/press-releases/2026/dtcc-tokenization-service-goes-live) | `Broadridge DLR $7.6T` in Oct 2026; `DTCC` live Oct 28, 2026 | Multi-institution repo & DTC clearing collateral mobility |
| **ZKsync Prividium** | Bank-operated Validium + L1 ZK proof verification | Authenticated private RPC & auditor views ([Prividium Docs](https://docs.zksync.io/zk-stack/prividium/overview)) | **Pilot / Servicing:** [Deutsche Bank DAMA 2](https://ethereuminstitutional.org/deployments/deutsche-bank-dama-2-prividium) | Private sequencer state hidden from public RPC | Fund servicing anchored to Ethereum L1 proofs |
| **Provenance / Besu + Paladin** | Cosmos zones ([Provenance](https://docs.provenance.io/)) / `QBFT` + [Paladin](https://docs.besu-eth.org/private-networks/concepts/privacy-with-paladin) | Zone KYC permissions / private EVM privacy groups | **Live / Enterprise:** Registered yield securities / bank PoA builds | Closed consortium EVM builds & US lending securitization | Private enterprise consortia or US securitization zones |
| **Rayls (Sovereign + Hub + Public)** | `CompliantERC20`/`RwaVaultV3` on Public; `RaylsErc1155DvpHandler` + `TokenFreezeManagerV1` on Sovereign/Hub | Private [Axyl](https://github.com/raylsnetwork/axyl) firewall ledgers; Hub NATS + ML-KEM-768; [Rayls Auditing](https://docs.rayls.com/docs/enygma-privacy-and-auditing?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade) | **Production / Pilot / Testnet:** 4 Privacy Nodes (Caixa, [Núclea](https://www.rayls.com/case-studies/nuclea?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), Nimofast, [XP USDXP](https://www.rayls.com/blog/xp-launches-usdxp-stablecoin-on-rayls-infrastructure?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade)), [TokenOne](https://www.rayls.com/blog/tokenone-tokenised-brazilian-credit-rayls-public-chain?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), [Project EPIC pilot](https://www.rayls.com/blog/rayls-selected-to-participate-in-kinexys-by-j-p-morgans-project?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), [Enygma Public testnet pilot](https://www.rayls.com/blog/rayls-enygma-public-testnet-pilot?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade) | $6.1M portal RWAs (35M NF01-03 + 3 vaults), 80.88M $RLS cumulative burns, 80/80 local Foundry tests | Bank-owned EVM balance sheets + DvP + public credit rail |

![Multi-VM RWA architecture diagram](assets/diagram_1_architecture.png)

---

## Multi-VM live telemetry (captured 2026-12-17T07:24:50Z)

All live readouts were captured using [`evidence/verify_multivm_rwa_telemetry.py`](evidence/verify_multivm_rwa_telemetry.py) in Python `decimal.Decimal(prec=50)`, pinning EVM RPC reads to `shared_anchor_block = min(tip_1, tip_2) - 2` (`evidence/multivm_rwa_telemetry.json`).

### Public peer RWA and canonical `$RLS` supply telemetry

| Asset / Network | Contract / Mint / Issuer | Anchored Height | Live Supply (`Decimal`) | Compliance & Proxy Architecture |
| :--- | :--- | :--- | :--- | :--- |
| `BUIDL` (Ethereum) | `0x7712...aa2aec` | `26,648,543` | `160,536,472.027549` | Custom `703`-byte contract; dual-RPC verified (`PublicNode` + `MEVBlocker`) |
| `USDY` (Ethereum) | `0x96F6...985C` | `26,648,543` | `1,101,278,946.58243370039576774` | `EIP-1967` impl `0xea0f...7528`; `paused = false` |
| `OUSG` (Ethereum) | `0x1B19...bee92` | `26,648,543` | `1,089,987.799192844641625801` | `EIP-1967` impl `0x1ceb...f3ff`; `paused = false` |
| `USYC` (Ethereum) | `0x1364...9f2b` | `26,648,543` | `15,283,817.593365` | `EIP-1967` impl `0xbf0f...eb92`; dual-RPC parity `true` |
| `JTRSY` (Ethereum) | `0x8c21...4b86` | `26,648,543` | `14,933,151.919715` | Direct `9,417`-byte contract (`Centrifuge`) |
| `$RLS` (Ethereum L1) | `0xB5F7...0fbd` | `26,648,543` | `9,919,119,410.1147195` (`80,880,589.89` burned vs `10B` TGE cap) | Dual-RPC verified; reflects Dec 16 `+12.29M` burn step |
| `BUIDL` (Arbitrum) | `0xA652...5872` | `534,085,692` | `12,674,472.18` | `EIP-1967` impl `0xdbf6...c0f7`; dual-RPC parity `true` |
| `BENJI` (Arbitrum) | `0xB9e4...6C6A` | `534,085,692` | `20,931,438.276193908469227596` | `EIP-1967` impl `0x956a...36cd`; dual-RPC parity `true` |
| `BUIDL` (Avalanche) | `0x53FC...6A2F` | `103,342,499` | `319,435,166.76` | `EIP-1967` impl `0xf936...4ad0`; dual-RPC parity `true` |
| `BUIDL` (Solana SPL-2022) | `GyWgeq...w6phr` | Slot `482,520,552` | `365,780,181.70` | `TokenzQd...xuEb` with `mintAuthority` + `freezeAuthority` |
| `USYC` (Solana SPL-2022) | `7LWanZ...RQGn` | Slot `482,520,558` | `126.842589` | `TokenzQd...xuEb` with `mintAuthority` + `freezeAuthority` |
| `BENJI` (Stellar) | `GBHNGLLIE3...HZIW5` | Live Horizon | `1,159,694,079.5407917` auth (`1,412` accts) | `auth_required=true`, `auth_revocable=true`, `auth_clawback_enabled=true` |

Across those four sampled `BUIDL` deployments (`Ethereum`, `Arbitrum`, `Avalanche`, and `Solana`), verified supply totals `858,426,292.667549` tokens (`Polygon`, `Optimism`, and `Aptos` deployments sit outside that 4-chain read).

### Rayls Public Chain (72957), Sovereign fees, and testnet scope (7295799)

At Mainnet block 16,631,554 (as of Dec 17, 2026, 1,283.0 ms mean block time, 48 gwei USDr gas / 0.001008 USDr per 21,000-gas transfer, 23,899.50 USDr, 25,060.44 USDC.e, 1,436,791,480.04 bridged RLS), ABI and `EIP-1967` slot reads establish compiled interfaces and proxy pointers at this block (verifying live signers or timelocks requires separate `RoleGranted` / `hasRole` checks):

- **Sovereign Privacy Nodes & Foundation fees (Dec 16, 2026):** The [Rayls Transparency Portal](https://dapp.rayls.com/transparency?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade) tracks 4 active Privacy Nodes (Caixa, Núclea, Nimofast, XP Inc.), $1,638,606 Sovereign revenue, and $120,000 in USD fees passed back to the Foundation through October (in USD, not RLS or PoU); check [Rayls Tokenomics](https://docs.rayls.com/docs/public-chain-tokenomics?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade) for fee and burn rules.
- **Canonical $RLS burn & staking reconciliation:** Ethereum `0xB5F7...0fbd` reconciles 80,880,589.89 $RLS burned from the 10B TGE cap; while investor and team vesting was extended ([Vesting Update](https://www.rayls.com/blog/rayls-investors-and-team-extend-rls-vesting?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade)), Foundation monthly unlocks continue with 10% burned. Portal reports 312,687,146.4 $RLS staked across 8 validators (309,632,783.81 $RLS at `0x07E1...17E2`) and $7,344,680 TVL ($6.1M Tokenized RWAs via [RWA Monitor](https://rwamonitor.io/network/rayls), reflecting R$35M NF01-NF03 in USD plus ~$2.6K Droom PUBLDRM01, excluding the vaults below).
- **TokenOne Debentures (NF01, NF02, NF03 = R$35M combined):** Verified [NF01 (`0x36f4...e376`)](https://explorer.rayls.com/address/0x36f480c489F4cF6AAcF91C7605504a840060e376) (10M minted in tx [`0x6299...db27`](https://explorer.rayls.com/tx/0x6299688efdda42f10e7ea7a446b593f27180f4039f3b40860a39a88fe404db27), block 12,229,473) wires into `ComplianceModule` proxy `0x7aa9...d026` (`EIP-1967` impl `0x5393...7518`); holder `0x9B17...9e10` passes `canSend` and `canTransfer`, while `0x0000...dEaD` returns `false`. Live debentures NF02 (20M) and NF03 (5M) combine with NF01 (10M) for TokenOne's R$35M first three issuances announced Nov 11 (same 7,395-byte size, not byte-identical).
- **`RwaVaultV3` pools (TKONE01, TKONE02, AMC01):** [TKONE01 (`0x8ffF...3492`)](https://explorer.rayls.com/address/0x8ffF24202C1360324571DF9cA8AFf5137A963492) (BRLT) holds `idleAssets = 0` and `deployedCapital = 171,662.874454` (166,312.028806 shares; `convertToAssets(1e6)` read 1.032173 BRLT per share at block 16,631,554, a point-in-time contract ratio, not a return claim). TKONE02 (`0x870c...7029`, BRL1.p) plugs into `0x7aa9...d026` (`idleAssets = 5`, `deployedCapital = 258,180.04`). AMC01 (`0x2BDb...f1b7`) matches TKONE01 bytecode (213,578.72 BRLT deployed).
- **Lagoon async "a vault on Rayls" (RLSTKONE02):** Listed live on the [Rayls dApp](https://dapp.rayls.com/vaults/6afd8cebbfbf42c8c008f230?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade) via [Lagoon Finance](https://docs.lagoon.finance/), [RLSTKONE02 (`0x1811...E6fe`)](https://explorer.rayls.com/address/0x1811630B90e6966573e809270a5e9316A25DE6fe) routes via `EIP-1967` proxy to `LagoonVaultImpl` (`0xd04D...aC77`, 23,949 bytes) and holds 258,013.56 bridged BRL1.p across 255,126.95 vault shares.
- **Testnet scope (7295799, [testnet-explorer.rayls.com](https://testnet-explorer.rayls.com/)):** Enygma Public is currently a testnet pilot (block 28,916,623, `SharedVaultProxy` `0x9C5Ad5e5...06c2` -> `0x9374...d3f0`), keeping balances "shielded from the public, not from the auditor" while Rayls' roadmap targets migrating ZK proofs off BN254 prior to mainnet ([Rayls Architecture](https://docs.rayls.com/docs/rayls-high-level-architecture?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade)). Check [docs.rayls.com](https://docs.rayls.com/docs/enygma-privacy-and-auditing?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade) for audit key details.

![Live multi-VM RWA distribution telemetry](assets/diagram_2_multivm_rwa.png)

---

## Local Foundry verification (80/80 tests passed)

All results below come from my own local Foundry tests (`WSL Ubuntu`, `forge 1.8.6`, `solc 0.8.24`) across two isolated workspaces (`evidence/foundry_rwa_lifecycle_audit.json`; local test files, not a third-party security audit, and they do not audit Enygma privacy circuits). Passing these checks is a necessary verification of smart-contract guard rules under tested payloads, not sufficient alone to cover live custodial, off-chain oracle, or bank validator runtime risk:

1. **Upstream `raylsnetwork/rayls-sovereign-contracts` (`ed8863885c8ed5d5d317d47a34c063907192687a`, `78/78` PASS):**
   - [`InstitutionalRwaLifecycleAudit.t.sol`](evidence/InstitutionalRwaLifecycleAudit.t.sol) (`4/4` PASS): Verifies `SharedObjects.ErcStandard.DvpERC1155`, `lockedForDvp` escrow isolation (`"Not enough unlocked tokens for operation"`), `swapWithDvpForEnygma` validity boundaries (`0x5cd2b39d`), `RELAYER` unlock gating (`0xbb34f40c`), `DvpTeleport` circuit-breaker pauses (`0xcc9855ad`), and counterfactual **Guard OFF vs Guard ON** quarantine freezing Bank B (`0x31d464a8`) and Bank C `RWA_BOND_RESOURCE_ID` (`0xad22899b`) without halting compliant counterparties or `USD_CASH_RESOURCE_ID`.
   - Upstream unit suites (`74/74` PASS): `RaylsErc1155DvpHandler_AccessControl` (`6/6`), `EnygmaDvpIntegration_WithdrawBinding` (`15/15`), `TokenFreezeManagerV1_FreezeFlow` (`21/21`), and `TokenHandlers_StatusGuards` (`32/32`).
2. **Isolated Verified Mainnet Source Suite (`2/2` PASS):**
   - [`TokenOneVerifiedContractAudit.t.sol`](evidence/TokenOneVerifiedContractAudit.t.sol) compiles Blockscout-verified `NF01` (`CompliantERC20`, `sha256: d6e2b3f7ab...`) and `TKONE01` (`RwaVaultV3`, `sha256: 29dd067170...`) against local mock actors, confirming KYC `CannotTransfer` (`0x0522e404`), `InsufficientUnfrozenBalance` (`0xc92a080d`), `forcedTransfer` destination checks (`CannotReceive` `0x454b3f67`), `ReportDeviationTooHigh` (`0x69310df0`), `ERC4626ExceededMaxWithdraw` (`0xfe9cceec`), and `ReportStale` (`0x2f8e6b02`).

![Guard OFF vs Guard ON selective bank quarantine and RWA freeze verification](assets/diagram_3_quarantine.png)

---

## Regulatory & legal finality boundaries

- **CPMI-IOSCO PFMI Principle 8 ([BIS PFMI](https://www.bis.org/publications/principles-financial-market-infrastructures)):** Covers systemically important settlement systems required to deliver irrevocable technical and legal finality at value date under applicable national law beyond cryptographic confirmation alone.
- **EU DLT Pilot 2022/858 ([EUR-Lex](https://eur-lex.europa.eu/eli/reg/2022/858/oj), [ESMA](https://www.esma.europa.eu/esmas-activities/digital-finance-and-innovation/dlt-pilot-regime)) & MiCA 2023/1114 ([EUR-Lex](https://eur-lex.europa.eu/eli/reg/2023/1114/oj)):** DLT Pilot applies to authorized EU DLT MTF/SS/TSS securities venues within aggregate market-cap thresholds, while MiCA governs ART/EMT issuers and CASPs while excluding MiFID II financial instruments.
- **EU DORA 2022/2554 ([EUR-Lex](https://eur-lex.europa.eu/eli/reg/2022/2554/oj)) & Basel SCO60 ([BIS](https://www.bis.org/committees/bcbs/basel-framework/standard/sco?allChapters=true)):** DORA requires regulated banks and CSDs to maintain ICT risk governance and third-party vendor testing; Basel SCO60 sets bank capital risk weights (Group 1a vs Group 2 1,250% fallback) based on asset legal enforceability and operational controls rather than permissioned branding.

![Verified RWA adoption stages](assets/diagram_4_adoption.png)

---

## Reproduce checks & verify integrity checksums

```bash
# 1. Re-run Track A multi-VM RWA telemetry (Python Decimal(prec=50))
python3 evidence/verify_multivm_rwa_telemetry.py
python3 evidence/verify_multivm_rwa_telemetry.py --recheck

# 2. Re-run Track B Foundry suites (requires Foundry + Linux/WSL Ubuntu)
python3 evidence/run_track_b_rwa_foundry.py

# 3. Verify SHA-256 checksums across all 7 evidence files
cd evidence && sha256sum -c CHECKSUMS.sha256
```

## Sources

- [Rayls Docs Architecture](https://docs.rayls.com/docs/rayls-high-level-architecture?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), [Rayls Sovereign](https://www.rayls.com/products/sovereign?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), [Rayls Transparency Portal](https://dapp.rayls.com/transparency?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), [Rayls Tokenomics](https://docs.rayls.com/docs/public-chain-tokenomics?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), [Vesting Update](https://www.rayls.com/blog/rayls-investors-and-team-extend-rls-vesting?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), [RWA Monitor Rayls](https://rwamonitor.io/network/rayls), [TokenOne on Rayls](https://www.rayls.com/blog/tokenone-tokenised-brazilian-credit-rayls-public-chain?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), [RLSTKONE02 Live Vault](https://dapp.rayls.com/vaults/6afd8cebbfbf42c8c008f230?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), [Enygma Public Pilot](https://www.rayls.com/blog/rayls-enygma-public-testnet-pilot?utm_source=github&utm_medium=community&utm_campaign=the_rail&utm_content=9ytshade), [Mainnet Blockscout](https://explorer.rayls.com/), [NF01 Mint Tx `0x6299...db27`](https://explorer.rayls.com/tx/0x6299688efdda42f10e7ea7a446b593f27180f4039f3b40860a39a88fe404db27)
- [BlackRock BUIDL](https://securitize.io/learn/press/blackrock-launches-first-tokenized-fund-buidl-on-the-ethereum-network), [Ondo Addresses](https://docs.ondo.finance/addresses), [Circle USYC](https://www.circle.com/usyc), [Centrifuge GitHub](https://github.com/centrifuge/protocol), [Solana Token-2022](https://www.solana-program.com/docs/token-2022), [Stellar BENJI](https://stellar.org/case-studies/franklin-templeton)
- [Canton Privacy Model](https://docs.canton.network/appdev/deep-dives/privacy-model), [Broadridge DLR $7.6T](https://www.broadridge.com/press-release/2026/broadridges-distributed-ledger-repo-processes-7-point-6-trillion-in-october), [DTCC Tokenization](https://www.dtcc.com/press-releases/2026/dtcc-tokenization-service-goes-live), [ZKsync Prividium](https://docs.zksync.io/zk-stack/prividium/overview), [Deutsche Bank DAMA 2](https://ethereuminstitutional.org/deployments/deutsche-bank-dama-2-prividium)
- [CPMI-IOSCO PFMI](https://www.bis.org/publications/principles-financial-market-infrastructures), [Basel SCO60](https://www.bis.org/committees/bcbs/basel-framework/standard/sco?allChapters=true), [EU DLT Pilot 2022/858](https://eur-lex.europa.eu/eli/reg/2022/858/oj), [MiCA 2023/1114](https://eur-lex.europa.eu/eli/reg/2023/1114/oj), [DORA 2022/2554](https://eur-lex.europa.eu/eli/reg/2022/2554/oj)
