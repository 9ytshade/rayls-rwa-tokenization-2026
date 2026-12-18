// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

import {RaylsAccessManagerV1} from "../../../privateHub/AccessControl/RaylsAccessManagerV1.sol";
import {RaylsAccessManaged} from "../../../privateHub/AccessControl/RaylsAccessManaged.sol";
import {ParticipantStructs} from "../../../privateHub/ParticipantStorage/libraries/ParticipantStructs.sol";

import {EndpointV1} from "../../../rayls-protocol/Endpoint/EndpointV1.sol";
import {MessageSender} from "../../../rayls-protocol/modules/MessageSender.sol";
import {MessageReceiver} from "../../../rayls-protocol/modules/MessageReceiver.sol";
import {ResourceManager} from "../../../rayls-protocol/modules/ResourceManager.sol";
import {BatchMessageSender} from "../../../rayls-protocol/modules/BatchMessageSender.sol";
import {RaylsMessageExecutorV1} from "../../../rayls-protocol/RaylsMessageExecutor/RaylsMessageExecutorV1.sol";
import {ParticipantStorageReplicaV1} from "../../../rayls-protocol/ParticipantStorageReplica/ParticipantStorageReplicaV1.sol";
import {PNTokenRegistryV1} from "../../../rayls-protocol/TokenRegistry/PNTokenRegistryV1.sol";
import {PNTokenCoreV1} from "../../../rayls-protocol/TokenRegistry/modules/TokenCore/PNTokenCoreV1.sol";
import {PNTokenFreezeManagerV1} from "../../../rayls-protocol/TokenRegistry/modules/TokenFreezeManager/PNTokenFreezeManagerV1.sol";
import {ITokenFreezeManager} from "../../../rayls-protocol/TokenRegistry/interfaces/ITokenFreezeManager.sol";
import {TokenStructs} from "../../../rayls-protocol/TokenRegistry/libraries/TokenStructs.sol";

import {EnygmaPNEvents} from "../../../rayls-protocol/Enygma/Enygma-Payments/EnygmaPNEvents.sol";
import {PNCommunicatorV1} from "../../../rayls-protocol/PNCommunicator/PNCommunicatorV1.sol";
import {DvpTeleport} from "../../../rayls-protocol/Enygma/Enygma-DVP/DvpTeleport.sol";
import {Erc1155DvpExample} from "../../../rayls-protocol/test-contracts/Erc1155DvpExample.sol";
import {RaylsErc1155DvpHandler} from "../../../rayls-protocol-sdk/tokens/RaylsErc1155DvpHandler.sol";
import {RaylsApp} from "../../../rayls-protocol-sdk/RaylsApp.sol";
import {Constants} from "../../../rayls-protocol-sdk/Constants.sol";
import {SharedObjects} from "../../../rayls-protocol-sdk/libraries/SharedObjects.sol";
import {Utils} from "../../../rayls-protocol-sdk/libraries/Utils.sol";

/**
 * @title InstitutionalRwaLifecycleAudit
 * @notice Local EVM verification harness exercising unmodified upstream contracts from
 *         raylsnetwork/rayls-sovereign-contracts across four RWA lifecycle control surfaces:
 *         1. Asset-standard verification (`GetERCStandard() == DvpERC1155`) and DvP escrow custody locks.
 *         2. Enygma DvP swap boundary (`swapWithDvpForEnygma` validity & lock enforcement) + `unlockFromDvp`.
 *         3. Counterfactual Guard OFF vs Guard ON selective bank quarantine & per-resource RWA freeze.
 *         4. `DvpTeleport` AuthV3 role separation + `RaylsAccessManagerV1` circuit-breaker pause.
 *
 * @dev DISCLAIMER: All measurements reflect local Foundry EVM execution against pinned commit
 *      ed8863885c8ed5d5d317d47a34c063907192687a, not live institutional validator runtime telemetry.
 */
contract InstitutionalRwaLifecycleAuditTest is Test {
    uint256 internal constant CHAIN_BANK_A = 1001;
    uint256 internal constant CHAIN_BANK_B = 2002;
    uint256 internal constant CHAIN_BANK_C = 3003;
    uint256 internal constant PRIVATE_HUB_ID = 9999;

    bytes32 internal constant RWA_BOND_RESOURCE_ID = keccak256("RWA-TREASURY-TRANCHE-1155");
    bytes32 internal constant USD_CASH_RESOURCE_ID = keccak256("ENYGMA-CASH-RESOURCE");

    uint256 internal constant TRANCHE_SENIOR_ID = 101;
    uint64 internal constant ADMIN_ROLE = 0;

    uint64 internal relayerRoleId;
    uint64 internal executorRoleId;
    uint64 internal endpointSenderRoleId;
    uint64 internal dvpContractRoleId;

    RaylsAccessManagerV1 internal manager;
    EndpointV1 internal endpoint;
    ResourceManager internal resourceManager;
    RaylsMessageExecutorV1 internal executor;
    MessageSender internal messageSender;
    MessageReceiver internal messageReceiver;
    BatchMessageSender internal batchMessageSender;
    ParticipantStorageReplicaV1 internal participantReplica;
    PNTokenRegistryV1 internal pnTokenRegistry;
    PNTokenCoreV1 internal tokenCore;
    PNTokenFreezeManagerV1 internal tokenFreezeManager;
    EnygmaPNEvents internal enygmaEvents;
    PNCommunicatorV1 internal pnCommunicator;
    DvpTeleport internal dvpTeleport;
    Erc1155DvpExample internal dvpBond;

    address internal admin;
    address internal relayer;
    address internal seller;
    address internal buyerC;
    address internal attacker;

    function _singleRole(uint64 roleId) internal pure returns (uint64[] memory roles) {
        roles = new uint64[](1);
        roles[0] = roleId;
    }

    function setUp() public {
        admin = address(this);
        relayer = makeAddr("relayer");
        seller = makeAddr("seller");
        buyerC = makeAddr("buyerC");
        attacker = makeAddr("attacker");

        // 1. Access Manager
        RaylsAccessManagerV1 mgrImpl = new RaylsAccessManagerV1();
        manager = RaylsAccessManagerV1(
            address(new ERC1967Proxy(address(mgrImpl), abi.encodeCall(RaylsAccessManagerV1.initialize, (admin))))
        );
        relayerRoleId = manager.registerRole("RELAYER");
        executorRoleId = manager.registerRole("MESSAGE_EXECUTOR");
        endpointSenderRoleId = manager.registerRole("ENDPOINT_SENDER");
        dvpContractRoleId = manager.registerRole("DVP_CONTRACT");

        // 2. Endpoint + Executor + ParticipantStorageReplica
        EndpointV1 epImpl = new EndpointV1();
        endpoint = EndpointV1(
            address(
                new ERC1967Proxy(
                    address(epImpl),
                    abi.encodeCall(EndpointV1.initialize, (CHAIN_BANK_A, PRIVATE_HUB_ID, 20, address(manager)))
                )
            )
        );

        RaylsMessageExecutorV1 execImpl = new RaylsMessageExecutorV1();
        executor = RaylsMessageExecutorV1(
            address(new ERC1967Proxy(address(execImpl), abi.encodeCall(RaylsMessageExecutorV1.initialize, (address(manager)))))
        );

        ParticipantStorageReplicaV1 partImpl = new ParticipantStorageReplicaV1();
        participantReplica = ParticipantStorageReplicaV1(
            address(
                new ERC1967Proxy(
                    address(partImpl),
                    abi.encodeCall(ParticipantStorageReplicaV1.initialize, (address(endpoint), address(manager)))
                )
            )
        );

        // 3. TokenRegistry + TokenCore + TokenFreezeManager
        PNTokenCoreV1 coreImpl = new PNTokenCoreV1();
        tokenCore = PNTokenCoreV1(
            address(new ERC1967Proxy(address(coreImpl), abi.encodeCall(PNTokenCoreV1.initialize, (address(manager)))))
        );

        PNTokenFreezeManagerV1 freezeImpl = new PNTokenFreezeManagerV1();
        tokenFreezeManager = PNTokenFreezeManagerV1(
            address(new ERC1967Proxy(address(freezeImpl), abi.encodeCall(PNTokenFreezeManagerV1.initialize, (address(manager)))))
        );

        PNTokenRegistryV1 regImpl = new PNTokenRegistryV1();
        pnTokenRegistry = PNTokenRegistryV1(
            address(
                new ERC1967Proxy(
                    address(regImpl),
                    abi.encodeCall(PNTokenRegistryV1.initialize, (address(endpoint), address(manager)))
                )
            )
        );

        tokenCore.setTokenRegistry(address(pnTokenRegistry));
        tokenCore.setTokenFreezeManager(address(tokenFreezeManager));
        tokenCore.setEndpoint(address(endpoint));

        tokenFreezeManager.setTokenRegistry(address(pnTokenRegistry));
        tokenFreezeManager.setTokenCore(address(tokenCore));
        tokenFreezeManager.setEndpoint(address(endpoint));

        pnTokenRegistry.setTokenCore(address(tokenCore));
        pnTokenRegistry.setTokenFreezeManager(address(tokenFreezeManager));

        manager.grantRole(ADMIN_ROLE, address(endpoint), 0);
        manager.grantRole(ADMIN_ROLE, address(tokenCore), 0);
        manager.grantRole(ADMIN_ROLE, address(pnTokenRegistry), 0);

        bytes4[] memory endpointSelectors = new bytes4[](2);
        endpointSelectors[0] = bytes4(keccak256("send(uint256,address,bytes)"));
        endpointSelectors[1] = bytes4(keccak256("sendToResourceId(uint256,bytes32,bytes)"));
        manager.addFunctionAllowedRoles(address(endpoint), endpointSelectors, _singleRole(endpointSenderRoleId));

        resourceManager = new ResourceManager(address(0xFACA), admin, address(manager));
        resourceManager.setEndpoint(address(endpoint));

        messageSender = new MessageSender(
            CHAIN_BANK_A,
            PRIVATE_HUB_ID,
            address(participantReplica),
            address(pnTokenRegistry),
            address(endpoint),
            admin,
            address(manager)
        );
        messageReceiver = new MessageReceiver(
            address(resourceManager),
            address(executor),
            address(endpoint),
            admin,
            address(manager)
        );
        batchMessageSender = new BatchMessageSender(
            PRIVATE_HUB_ID,
            address(participantReplica),
            address(pnTokenRegistry),
            address(endpoint),
            admin,
            address(manager)
        );

        endpoint.configureContracts(address(0xFACA), address(participantReplica), address(pnTokenRegistry));
        endpoint.configureModules(
            address(resourceManager),
            address(messageSender),
            address(messageReceiver),
            address(batchMessageSender)
        );

        endpoint.registerResourceId(Constants.RESOURCE_ID_PARTICIPANT_STORAGE, address(participantReplica));
        endpoint.registerResourceId(Constants.RESOURCE_ID_TOKEN_REGISTRY, address(pnTokenRegistry));
        endpoint.registerPrivateHubAddress("TokenRegistry", address(0x70E1));

        // 4. Deploy EnygmaPNEvents, PNCommunicatorV1, DvpTeleport, and Erc1155DvpExample
        enygmaEvents = new EnygmaPNEvents(
            address(endpoint),
            address(participantReplica),
            address(pnTokenRegistry),
            address(manager)
        );
        enygmaEvents.initialize();

        PNCommunicatorV1 commImpl = new PNCommunicatorV1();
        pnCommunicator = PNCommunicatorV1(
            address(
                new ERC1967Proxy(
                    address(commImpl),
                    abi.encodeCall(PNCommunicatorV1.initialize, (address(endpoint), address(manager)))
                )
            )
        );

        endpoint.registerResourceId(Constants.RESOURCE_ID_ENYGMA_PN_EVENTS, address(enygmaEvents));
        endpoint.registerResourceId(Constants.RESOURCE_ID_PN_COMMUNICATOR, address(pnCommunicator));

        dvpTeleport = new DvpTeleport(address(manager));
        bytes4[] memory dvpTeleportSelectors = new bytes4[](2);
        dvpTeleportSelectors[0] = bytes4(keccak256("emitSwapInitiated(bytes32,bytes,bytes,uint256,uint256)"));
        dvpTeleportSelectors[1] = bytes4(keccak256("emitSwapCompleted(bytes32,bytes)"));
        manager.addFunctionAllowedRoles(address(dvpTeleport), dvpTeleportSelectors, _singleRole(dvpContractRoleId));

        // Register ACTIVE participants
        ParticipantStructs.Participant[] memory initialParticipants = new ParticipantStructs.Participant[](4);
        initialParticipants[0] = _mkParticipant(PRIVATE_HUB_ID, ParticipantStructs.Role.PARTICIPANT, ParticipantStructs.Status.ACTIVE, "Rayls-Hub");
        initialParticipants[1] = _mkParticipant(CHAIN_BANK_A, ParticipantStructs.Role.PARTICIPANT, ParticipantStructs.Status.ACTIVE, "Bank-A-Issuer");
        initialParticipants[2] = _mkParticipant(CHAIN_BANK_B, ParticipantStructs.Role.PARTICIPANT, ParticipantStructs.Status.ACTIVE, "Bank-B-Counterparty");
        initialParticipants[3] = _mkParticipant(CHAIN_BANK_C, ParticipantStructs.Role.PARTICIPANT, ParticipantStructs.Status.ACTIVE, "Bank-C-Custodian");
        _syncParticipantsFromHub(initialParticipants);

        // Deploy & activate ERC-1155 DvP RWA bond
        dvpBond = new Erc1155DvpExample("https://rwa.example.invalid/meta/{id}.json", "Tokenized Sovereign Bond", address(endpoint));
        pnTokenRegistry.registerToken(address(dvpBond));
        pnTokenRegistry.updatePrivacyNodeStatus(address(dvpBond), TokenStructs.PrivacyNodeStatus.AUTHORIZED);
        pnTokenRegistry.submitToHub(address(dvpBond));
        pnTokenRegistry.activateToken(
            RWA_BOND_RESOURCE_ID,
            address(dvpBond),
            uint8(SharedObjects.ErcStandard.DvpERC1155)
        );

        // Configure DvP handler permissions (relayer, dvpBond -> EnygmaPNEvents / PNCommunicator / Endpoint)
        manager.grantRole(ADMIN_ROLE, address(dvpBond), 0);
        manager.grantRole(endpointSenderRoleId, address(dvpBond), 0);
        manager.grantRole(relayerRoleId, relayer, 0);

        bytes4[] memory unlockSel = new bytes4[](1);
        unlockSel[0] = dvpBond.unlockFromDvp.selector;
        manager.addFunctionAllowedRoles(address(dvpBond), unlockSel, _singleRole(relayerRoleId));
    }

    function _mkParticipant(
        uint256 chainId_,
        ParticipantStructs.Role role_,
        ParticipantStructs.Status status_,
        string memory name_
    ) internal view returns (ParticipantStructs.Participant memory) {
        return ParticipantStructs.Participant({
            chainId: chainId_,
            role: role_,
            status: status_,
            ownerId: name_,
            name: name_,
            createdAt: block.timestamp,
            updatedAt: block.timestamp,
            allowedToBroadcast: true
        });
    }

    function _syncParticipantsFromHub(ParticipantStructs.Participant[] memory participants_) internal {
        bytes memory tailPayload = abi.encodePacked(
            abi.encodeCall(ParticipantStorageReplicaV1.addOrUpdateParticipants, (participants_)),
            uint256(PRIVATE_HUB_ID),
            address(participantReplica)
        );
        (bool ok, bytes memory ret) = address(participantReplica).call(tailPayload);
        if (!ok) {
            assembly {
                revert(add(ret, 32), mload(ret))
            }
        }
    }

    /// @notice Verifies DvpERC1155 asset standard, DvP escrow lock conservation, and non-custodial double-spend blocking.
    function test_01_RwaDvpEscrowCustodyLockAndUnlockConservation() public {
        // Asset-standard check per Rule 2.5.1
        assertEq(uint8(dvpBond.GetERCStandard()), uint8(SharedObjects.ErcStandard.DvpERC1155));

        SharedObjects.Dvp1155ExtraData[] memory emptyExtra = new SharedObjects.Dvp1155ExtraData[](0);
        dvpBond.mint(seller, TRANCHE_SENIOR_ID, 1_000_000, "", emptyExtra);
        assertEq(dvpBond.balanceOf(seller, TRANCHE_SENIOR_ID), 1_000_000);

        // Lock 400,000 units into DvP escrow -> unlocked remains 600,000
        vm.prank(seller);
        dvpBond.depositIntoDvp(TRANCHE_SENIOR_ID, 400_000, "");
        assertEq(dvpBond.lockedForDvp(seller, TRANCHE_SENIOR_ID), 400_000);

        // Negative: seller cannot transfer or burn locked units above unlocked 600,000 balance
        vm.prank(seller);
        vm.expectRevert(bytes("Not enough unlocked tokens for operation"));
        dvpBond.safeTransferFrom(seller, buyerC, TRANCHE_SENIOR_ID, 600_001, "");

        vm.expectRevert(bytes("Not enough unlocked tokens for burn operation"));
        dvpBond.burn(seller, TRANCHE_SENIOR_ID, 600_001);

        // Negative: seller cannot lock more than remaining 600,000 unlocked balance
        vm.prank(seller);
        vm.expectRevert(bytes("Not enough unlocked tokens to deposit into Dvp"));
        dvpBond.depositIntoDvp(TRANCHE_SENIOR_ID, 600_001, "");

        // Positive: withdrawFromDvp -> RELAYER finalizes unlockFromDvp, attacker blocked
        vm.prank(seller);
        dvpBond.withdrawFromDvp(TRANCHE_SENIOR_ID, 400_000, "");

        vm.prank(attacker);
        vm.expectRevert(abi.encodeWithSelector(RaylsAccessManaged.RaylsAccessManaged__Unauthorized.selector, attacker));
        dvpBond.unlockFromDvp(TRANCHE_SENIOR_ID, 400_000, seller);

        vm.prank(relayer);
        dvpBond.unlockFromDvp(TRANCHE_SENIOR_ID, 400_000, seller);
        assertEq(dvpBond.lockedForDvp(seller, TRANCHE_SENIOR_ID), 0);
        assertEq(dvpBond.balanceOf(seller, TRANCHE_SENIOR_ID), 1_000_000);
    }

    /// @notice Verifies Enygma DvP swap initiation boundaries (validity range, lock amount) and shared status tracking.
    function test_02_DvpSwapForEnygmaBoundariesAndStatus() public {
        SharedObjects.Dvp1155ExtraData[] memory emptyExtra = new SharedObjects.Dvp1155ExtraData[](0);
        dvpBond.mint(seller, TRANCHE_SENIOR_ID, 500_000, "", emptyExtra);

        vm.prank(seller);
        dvpBond.depositIntoDvp(TRANCHE_SENIOR_ID, 250_000, "");

        bytes32 swapId = keccak256("SWAP-TBILL-VS-ENYGMA-001");

        // Negative: swap exceeding locked balance reverts
        vm.prank(seller);
        vm.expectRevert(bytes("Not enough tokens locked to Dvp"));
        dvpBond.swapWithDvpForEnygma(
            TRANCHE_SENIOR_ID,
            250_001,
            "",
            250_000,
            USD_CASH_RESOURCE_ID,
            CHAIN_BANK_C,
            swapId,
            0
        );

        // Negative: out-of-range validity time reverts cleanly
        vm.prank(seller);
        vm.expectRevert(
            abi.encodeWithSelector(
                RaylsErc1155DvpHandler.RaylsErc1155DvpHandler__SwapValidityOutOfRange.selector,
                uint64(1),
                Utils.ENYGMA_DVP_SWAP_MIN_VALIDITY_TIME,
                Utils.ENYGMA_DVP_SWAP_MAX_VALIDITY_TIME
            )
        );
        dvpBond.swapWithDvpForEnygma(
            TRANCHE_SENIOR_ID,
            250_000,
            "",
            250_000,
            USD_CASH_RESOURCE_ID,
            CHAIN_BANK_C,
            swapId,
            1
        );

        // Positive: valid swap records shared state on PNCommunicatorV1 and dispatches endpoint message to Bank C
        vm.prank(seller);
        dvpBond.swapWithDvpForEnygma(
            TRANCHE_SENIOR_ID,
            250_000,
            "",
            250_000,
            USD_CASH_RESOURCE_ID,
            CHAIN_BANK_C,
            swapId,
            0
        );
        assertEq(endpoint.getOutboundNonce(CHAIN_BANK_C), 1);

        (uint256 ctx, SharedObjects.CommunicatiorDataHistory[] memory hist) = pnCommunicator.getAllSharedInfo(swapId);
        assertEq(ctx, uint256(SharedObjects.CommunicatiorContexts.Dvp));
        assertEq(hist.length, 1);
        assertEq(hist[0].status, uint256(SharedObjects.DvpCommunicatiorStatus.Swap1155ForEnygmaSent));
    }

    /// @notice Counterfactual Guard OFF vs Guard ON selective bank quarantine and per-asset RWA freeze.
    function test_03_GuardOffVsOn_SelectiveBankQuarantineAndRwaFreeze() public {
        bytes memory dvpPayload = abi.encode("DVP-RWA-SETTLE");

        // GUARD OFF: Bank A dispatches across Bank B and Bank C cleanly
        endpoint.sendToResourceId(CHAIN_BANK_B, RWA_BOND_RESOURCE_ID, dvpPayload);
        endpoint.sendToResourceId(CHAIN_BANK_C, RWA_BOND_RESOURCE_ID, dvpPayload);
        assertEq(endpoint.getOutboundNonce(CHAIN_BANK_B), 1);
        assertEq(endpoint.getOutboundNonce(CHAIN_BANK_C), 1);

        // GUARD ON (1/2 - Bank Quarantine): Freeze Bank B ONLY
        ParticipantStructs.Participant[] memory freezeB = new ParticipantStructs.Participant[](1);
        freezeB[0] = _mkParticipant(
            CHAIN_BANK_B,
            ParticipantStructs.Role.PARTICIPANT,
            ParticipantStructs.Status.FROZEN,
            "Bank-B-Quarantined"
        );
        _syncParticipantsFromHub(freezeB);

        vm.expectRevert(
            abi.encodeWithSelector(
                ParticipantStorageReplicaV1.ParticipantStorageReplicaV1__ParticipantNotActive.selector,
                CHAIN_BANK_B
            )
        );
        endpoint.sendToResourceId(CHAIN_BANK_B, RWA_BOND_RESOURCE_ID, dvpPayload);

        // Isolation proof: Bank A -> Bank C still clears cleanly
        endpoint.sendToResourceId(CHAIN_BANK_C, RWA_BOND_RESOURCE_ID, dvpPayload);
        assertEq(endpoint.getOutboundNonce(CHAIN_BANK_C), 2);

        // GUARD ON (2/2 - Per-Resource RWA Freeze): Freeze RWA_BOND_RESOURCE_ID ONLY on Bank C
        uint256[] memory frozenChains = new uint256[](1);
        frozenChains[0] = CHAIN_BANK_C;
        pnTokenRegistry.updateFrozenToken(
            TokenStructs.FrozenToken({resourceId: RWA_BOND_RESOURCE_ID, frozenParticipants: frozenChains})
        );

        vm.expectRevert(
            abi.encodeWithSelector(
                ITokenFreezeManager.TokenFreezeManagerV1__TokenFrozenForParticipant.selector,
                RWA_BOND_RESOURCE_ID,
                CHAIN_BANK_C
            )
        );
        endpoint.sendToResourceId(CHAIN_BANK_C, RWA_BOND_RESOURCE_ID, dvpPayload);

        // Surgical isolation: USD_CASH_RESOURCE_ID to Bank C continues uninterrupted
        endpoint.sendToResourceId(CHAIN_BANK_C, USD_CASH_RESOURCE_ID, dvpPayload);
        assertEq(endpoint.getOutboundNonce(CHAIN_BANK_C), 3);

        // Privacy Node Freeze halts local DvP deposit on dvpBond
        SharedObjects.Dvp1155ExtraData[] memory emptyExtra = new SharedObjects.Dvp1155ExtraData[](0);
        dvpBond.mint(seller, TRANCHE_SENIOR_ID, 100, "", emptyExtra);
        pnTokenRegistry.freezeOnPrivacyNode(address(dvpBond));
        vm.expectRevert(
            abi.encodeWithSelector(
                RaylsApp.RaylsApp__PrivacyNodeNotActive.selector,
                address(dvpBond),
                uint8(TokenStructs.PrivacyNodeStatus.FROZEN)
            )
        );
        dvpBond.mint(seller, TRANCHE_SENIOR_ID, 1, "", emptyExtra);
    }

    /// @notice DvpTeleport AuthV3 gating and RaylsAccessManagerV1 pause circuit breaker.
    function test_04_DvpTeleportAccessControlAndPauseCircuitBreaker() public {
        address authorizedDvp = makeAddr("authorizedDvp");
        manager.grantRole(dvpContractRoleId, authorizedDvp, 0);
        bytes32 swapId = keccak256("TELEPORT-SWAP-001");

        // Attacker blocked
        vm.prank(attacker);
        vm.expectRevert(abi.encodeWithSelector(RaylsAccessManaged.RaylsAccessManaged__Unauthorized.selector, attacker));
        dvpTeleport.emitSwapInitiated(swapId, bytes("enc"), bytes("ctx"), CHAIN_BANK_C, 100);

        // Authorized DVP contract succeeds when unpaused
        vm.prank(authorizedDvp);
        dvpTeleport.emitSwapInitiated(swapId, bytes("enc"), bytes("ctx"), CHAIN_BANK_C, 100);

        // Circuit-breaker pause blocks even authorized DVP contract
        manager.setContractPaused(address(dvpTeleport), true);
        vm.prank(authorizedDvp);
        vm.expectRevert(RaylsAccessManaged.RaylsAccessManaged__ContractPaused.selector);
        dvpTeleport.emitSwapCompleted(swapId, bytes("enc"));

        // Lifting pause resumes settlement emission
        manager.setContractPaused(address(dvpTeleport), false);
        vm.prank(authorizedDvp);
        dvpTeleport.emitSwapCompleted(swapId, bytes("enc"));
    }
}
