// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {PackedUserOperation} from "account-abstraction/interfaces/PackedUserOperation.sol";
import {IAccount} from "account-abstraction/interfaces/IAccount.sol";
import {UserOpHashLib} from "../../src/UserOpHashLib.sol";

contract MockERC4337EntryPoint {
    event AccountDeployed(address indexed account, address indexed factory);
    event UserOpHandled(address indexed sender, bytes callData);

    function getUserOpHash(PackedUserOperation memory userOp) public view returns (bytes32) {
        return UserOpHashLib.hash(userOp, address(this), block.chainid);
    }

    function handleOp(PackedUserOperation calldata userOp) external {
        bytes32 userOpHash = UserOpHashLib.hashCalldata(userOp, address(this), block.chainid);

        if (userOp.sender.code.length == 0) {
            require(userOp.initCode.length > 0, "no account and no initCode");

            (address factory, bytes memory factoryCallData) = abi.decode(userOp.initCode, (address, bytes));

            (bool deployed,) = factory.call(factoryCallData);
            require(deployed, "factory deploy failed");

            require(userOp.sender.code.length > 0, "account still not deployed");

            emit AccountDeployed(userOp.sender, factory);
        }

        uint256 validationData = IAccount(userOp.sender).validateUserOp(userOp, userOpHash, 0);

        require(validationData == 0, "bad signature");

        (bool success,) = userOp.sender.call(userOp.callData);
        require(success, "account execution failed");

        emit UserOpHandled(userOp.sender, userOp.callData);
    }
}
