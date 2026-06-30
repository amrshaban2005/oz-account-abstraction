// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";

import {PackedUserOperation} from "account-abstraction/interfaces/PackedUserOperation.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

import {OZSimpleAccount} from "../src/OZSimpleAccount.sol";
import {Counter} from "../src/Counter.sol";
import {MockERC4337EntryPoint} from "../src/mocks/MockERC4337EntryPoint.sol";
import {IEntryPoint} from "account-abstraction/interfaces/IEntryPoint.sol";
import {SimpleAccountFactory} from "../src/SimpleAccountFactory.sol";
import {UserOpHashLib} from "../src/UserOpHashLib.sol";

contract OZSimpleAccountTest is Test {
    uint256 ownerPrivateKey = 0xA11CE;
    address owner;

    MockERC4337EntryPoint entryPoint;
    SimpleAccountFactory factory;
    OZSimpleAccount account;
    Counter counter;

    function setUp() public {
        owner = vm.addr(ownerPrivateKey);

        entryPoint = new MockERC4337EntryPoint();
        factory = new SimpleAccountFactory(IEntryPoint(address(entryPoint)));

        account = new OZSimpleAccount(owner, IEntryPoint(address(entryPoint)));

        counter = new Counter();
    }

    function testExecuteThroughAccount() public {
        bytes memory targetData = abi.encodeWithSignature("setNumber(uint256)", 2026);

        bytes memory accountCallData =
            abi.encodeWithSignature("execute(address,uint256,bytes)", address(counter), 0, targetData);

        PackedUserOperation memory op;

        op.sender = address(account);
        op.nonce = 0;
        op.initCode = "";
        op.callData = accountCallData;
        op.accountGasLimits = bytes32(0);
        op.preVerificationGas = 0;
        op.gasFees = bytes32(0);
        op.paymasterAndData = "";

        bytes32 userOpHash = UserOpHashLib.hash(op, address(entryPoint), block.chainid);

        bytes32 ethSignedHash = MessageHashUtils.toEthSignedMessageHash(userOpHash);

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, ethSignedHash);

        op.signature = abi.encodePacked(r, s, v);

        entryPoint.handleOp(op);

        assertEq(counter.number(), 2026);
    }

    function testFactoryDeploysAccountAtPredictedAddress() public {
        uint256 salt = 123;

        address predicted = factory.getAddress(owner, salt);

        assertEq(predicted.code.length, 0);

        address deployed = factory.createAccount(owner, salt);

        assertEq(deployed, predicted);
        assertGt(predicted.code.length, 0);

        OZSimpleAccount deployedAccount = OZSimpleAccount(payable(predicted));

        assertEq(deployedAccount.OWNER(), owner);
        assertEq(address(deployedAccount.ENTRY_POINT()), address(entryPoint));
    }

    function testInitCodeDeploysAccountAndExecutes() public {
        uint256 salt = 123;

        address predictedAccount = factory.getAddress(owner, salt);

        assertEq(predictedAccount.code.length, 0);

        bytes memory targetData = abi.encodeWithSignature("setNumber(uint256)", 7777);

        bytes memory accountCallData =
            abi.encodeWithSignature("execute(address,uint256,bytes)", address(counter), 0, targetData);

        bytes memory factoryCallData = abi.encodeWithSignature("createAccount(address,uint256)", owner, salt);

        PackedUserOperation memory op;

        op.sender = predictedAccount;
        op.nonce = 0;
        op.initCode = abi.encode(address(factory), factoryCallData);
        op.callData = accountCallData;
        op.accountGasLimits = bytes32(0);
        op.preVerificationGas = 0;
        op.gasFees = bytes32(0);
        op.paymasterAndData = "";

        bytes32 userOpHash = UserOpHashLib.hash(op, address(entryPoint), block.chainid);

        bytes32 ethSignedHash = MessageHashUtils.toEthSignedMessageHash(userOpHash);

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, ethSignedHash);

        op.signature = abi.encodePacked(r, s, v);

        entryPoint.handleOp(op);

        assertGt(predictedAccount.code.length, 0);
        assertEq(counter.number(), 7777);

        OZSimpleAccount deployedAccount = OZSimpleAccount(payable(predictedAccount));

        assertEq(deployedAccount.OWNER(), owner);
        assertEq(address(deployedAccount.ENTRY_POINT()), address(entryPoint));
    }
}

