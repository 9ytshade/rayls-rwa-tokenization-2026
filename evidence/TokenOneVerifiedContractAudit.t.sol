// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC4626} from "@openzeppelin/contracts/token/ERC20/extensions/ERC4626.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {CompliantERC20} from "../src/CompliantERC20.sol";
import {CompliantToken} from "../src/base/CompliantToken.sol";
import {ICompliance} from "../src/interfaces/ICompliance.sol";
import {IWithdrawPolicy} from "../src/interfaces/IWithdrawPolicy.sol";
import {RwaVaultV3} from "../src/RwaVaultV3.sol";

contract MockBrlStable is ERC20 {
    constructor() ERC20("BRLT Test Mock", "BRLT") {}

    function decimals() public pure override returns (uint8) {
        return 6;
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

contract MockAllowlistCompliance is ICompliance {
    mapping(address => bool) public allowed;

    function setAllowed(address account, bool ok) external {
        allowed[account] = ok;
    }

    function canSend(address account) external view override returns (bool) {
        return allowed[account];
    }

    function canReceive(address account) external view override returns (bool) {
        return allowed[account];
    }

    function canTransfer(address from, address to, uint256, uint256) external view override returns (bool) {
        if (from == address(0)) return allowed[to];
        if (to == address(0)) return allowed[from];
        return allowed[from] && allowed[to];
    }
}

/**
 * @title TokenOneVerifiedContractAudit
 * @notice Isolated local Foundry verification compiling exact Blockscout-verified Solidity
 *         source trees from Rayls Mainnet (`72957`) contracts:
 *         - `NF01` `CompliantERC20` (`0x36f480c489F4cF6AAcF91C7605504a840060e376`)
 *         - `TKONE01` `RwaVaultV3` (`0x8ffF24202C1360324571DF9cA8AFf5137A963492`)
 *
 * @dev DISCLAIMER (Rule 2.5.5): Separated completely from upstream `raylsnetwork/rayls-sovereign-contracts`
 *      tests. Exercises local test harness actors and MockAllowlistCompliance/MockBrlStable; does not
 *      access live Mainnet investor state or production multisig signers.
 */
contract TokenOneVerifiedContractAuditTest is Test {
    CompliantERC20 internal nfToken;
    RwaVaultV3 internal vault;
    MockBrlStable internal brlt;
    MockAllowlistCompliance internal compliance;

    address internal admin = makeAddr("admin");
    address internal issuer = makeAddr("issuer");
    address internal enforcer = makeAddr("enforcer");
    address internal manager = makeAddr("manager");
    address internal oracle = makeAddr("oracle");
    address internal treasuryCustodian = makeAddr("treasuryCustodian");
    address internal aliceKyc = makeAddr("aliceKyc");
    address internal bobKyc = makeAddr("bobKyc");
    address internal unverifiedWallet = makeAddr("unverifiedWallet");

    function setUp() public {
        vm.warp(1_765_000_000);

        compliance = new MockAllowlistCompliance();
        compliance.setAllowed(aliceKyc, true);
        compliance.setAllowed(bobKyc, true);

        nfToken = new CompliantERC20(
            "NF01 Audited Local",
            "NF01",
            6,
            admin,
            issuer,
            enforcer,
            address(compliance)
        );

        brlt = new MockBrlStable();

        RwaVaultV3.VaultConfig memory cfg = RwaVaultV3.VaultConfig({
            asset: IERC20(address(brlt)),
            name: "TokenOne TIDC Audited Local",
            symbol: "TKONE01",
            admin: admin,
            manager: manager,
            oracle: oracle,
            enforcer: enforcer,
            complianceModule: address(0),
            maxReportAge: 7 days,
            maxReportDeviationBps: 1_000, // 10% cap
            minFirstDeposit: 1_000_000,
            contractURI: "https://example.invalid/tkone01.json"
        });
        vault = new RwaVaultV3(cfg);
    }

    function test_01_CompliantERC20_KycGatePartialFreezeAndForcedTransferRecovery() public {
        vm.prank(issuer);
        nfToken.mint(aliceKyc, 1_000_000_000);

        // 1. Non-KYC recipient reverts deterministically with CannotTransfer
        vm.prank(aliceKyc);
        vm.expectRevert(
            abi.encodeWithSelector(
                CompliantToken.CannotTransfer.selector,
                aliceKyc,
                unverifiedWallet,
                uint256(0),
                uint256(100_000_000)
            )
        );
        nfToken.transfer(unverifiedWallet, 100_000_000);

        // 2. Partial freeze leaves availableBalance = 400_000_000
        vm.prank(enforcer);
        nfToken.setFrozenTokens(aliceKyc, 0, 600_000_000);
        assertEq(nfToken.availableBalance(aliceKyc), 400_000_000);

        // Exceeding unfrozen portion reverts InsufficientUnfrozenBalance
        vm.prank(aliceKyc);
        vm.expectRevert(
            abi.encodeWithSelector(
                CompliantToken.InsufficientUnfrozenBalance.selector,
                aliceKyc,
                uint256(0),
                uint256(400_000_001),
                uint256(400_000_000)
            )
        );
        nfToken.transfer(bobKyc, 400_000_001);

        // Unfrozen transfer succeeds
        vm.prank(aliceKyc);
        nfToken.transfer(bobKyc, 200_000_000);
        assertEq(nfToken.balanceOf(aliceKyc), 800_000_000);

        // 3. Court-order forcedTransfer validates destination canReceive and reconciles frozen amount
        vm.prank(enforcer);
        vm.expectRevert(abi.encodeWithSelector(CompliantToken.CannotReceive.selector, unverifiedWallet));
        nfToken.forcedTransfer(aliceKyc, unverifiedWallet, 500_000_000);

        vm.prank(enforcer);
        nfToken.forcedTransfer(aliceKyc, bobKyc, 500_000_000);
        assertEq(nfToken.balanceOf(aliceKyc), 300_000_000);
        assertEq(nfToken.getFrozenTokens(aliceKyc, 0), 300_000_000);
        assertEq(nfToken.availableBalance(aliceKyc), 0);
    }

    function test_02_RwaVaultV3_CapitalAccountingOracleBoundsAndIdleLiquidityGuard() public {
        uint256 depositAmt = 100_000_000_000; // 100,000 BRLT (6 dec)
        brlt.mint(aliceKyc, depositAmt);

        vm.startPrank(aliceKyc);
        brlt.approve(address(vault), depositAmt);
        uint256 shares = vault.deposit(depositAmt, aliceKyc);
        vm.stopPrank();
        assertEq(shares, depositAmt);
        assertEq(vault.idleAssets(), depositAmt);
        assertEq(vault.totalAssets(), depositAmt);

        // Manager withdraws 80,000 BRLT off-chain -> deployedCapital=80k, idle=20k, sum=100k
        vm.prank(manager);
        vault.withdrawCapital(treasuryCustodian, 80_000_000_000);
        assertEq(vault.idleAssets(), 20_000_000_000);
        assertEq(vault.deployedCapital(), 80_000_000_000);
        assertEq(vault.totalAssets(), 100_000_000_000);

        // Oracle deviation >10% (1,000 bps) deterministically reverts
        vm.prank(oracle);
        vm.expectRevert(
            abi.encodeWithSelector(
                RwaVaultV3.ReportDeviationTooHigh.selector,
                uint256(80_000_000_000),
                uint256(95_000_000_000),
                uint16(1_000)
            )
        );
        vault.reportDeployedCapital(95_000_000_000);

        // Valid +5% yield report (84,000 BRLT) increases totalAssets -> 104,000 BRLT
        vm.prank(oracle);
        vault.reportDeployedCapital(84_000_000_000);
        assertEq(vault.totalAssets(), 104_000_000_000);

        // Investor maxWithdraw is bounded by idleAssets (20k BRLT); exceeding reverts ERC4626ExceededMaxWithdraw
        assertEq(vault.maxWithdraw(aliceKyc), 20_000_000_000);
        vm.prank(aliceKyc);
        vm.expectRevert(
            abi.encodeWithSelector(
                ERC4626.ERC4626ExceededMaxWithdraw.selector,
                aliceKyc,
                uint256(30_000_000_000),
                uint256(20_000_000_000)
            )
        );
        vault.withdraw(30_000_000_000, aliceKyc, aliceKyc);

        // Manager withdrawCapital exceeding idleAssets (20k) reverts InsufficientIdleBalance
        vm.prank(manager);
        vm.expectRevert(
            abi.encodeWithSelector(
                RwaVaultV3.InsufficientIdleBalance.selector,
                uint256(20_000_000_001),
                uint256(20_000_000_000)
            )
        );
        vault.withdrawCapital(treasuryCustodian, 20_000_000_001);

        // Oracle staleness > 7 days reverts deposit deterministically with ReportStale(reportedAt, maxReportAge)
        uint64 lastReported = vault.reportedAt();
        vm.warp(block.timestamp + 8 days);
        brlt.mint(bobKyc, 10_000_000_000);
        vm.startPrank(bobKyc);
        brlt.approve(address(vault), 10_000_000_000);
        vm.expectRevert(
            abi.encodeWithSelector(
                RwaVaultV3.ReportStale.selector,
                lastReported,
                uint64(7 days)
            )
        );
        vault.deposit(10_000_000_000, bobKyc);
        vm.stopPrank();
    }
}
