// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {PackedUserOperation} from "account-abstraction/core/UserOperationLib.sol";
import {IAccount} from "account-abstraction/interfaces/IAccount.sol";
import {IEntryPoint} from "account-abstraction/interfaces/IEntryPoint.sol";

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

contract OZSimpleAccount is IAccount {
    using ECDSA for bytes32;

    address public immutable OWNER;
    IEntryPoint public immutable ENTRY_POINT;

    event Executed(address indexed target, uint256 value, bytes data);

    error NotEntryPoint();
    error NotOwner();
    error CallFailed();

    constructor(address _owner, IEntryPoint _entryPoint) {
        OWNER = _owner;
        ENTRY_POINT = _entryPoint;
    }

    modifier onlyEntryPoint() {
        if (msg.sender != address(ENTRY_POINT)) {
            revert NotEntryPoint();
        }
        _;
    }

    modifier onlyOwner() {
        if (msg.sender != OWNER) {
            revert NotOwner();
        }
        _;
    }

    function validateUserOp(PackedUserOperation calldata userOp, bytes32 userOpHash, uint256 missingAccountFunds)
        external
        override
        onlyEntryPoint
        returns (uint256 validationData)
    {
        bytes32 ethSignedHash = MessageHashUtils.toEthSignedMessageHash(userOpHash);

        address recoveredSigner = ECDSA.recover(ethSignedHash, userOp.signature);

        if (recoveredSigner != OWNER) {
            // In real ERC-4337, bad signature should return SIG_VALIDATION_FAILED.
            // For this learning version, we return 1.
            return 1;
        }

        if (missingAccountFunds > 0) {
            (bool success,) = payable(msg.sender).call{value: missingAccountFunds}("");

            require(success, "missing funds payment failed");
        }

        return 0;
    }

    function execute(address target, uint256 value, bytes calldata data)
        external
        onlyEntryPoint
        returns (bytes memory result)
    {
        (bool success, bytes memory returndata) = target.call{value: value}(data);

        if (!success) {
            revert CallFailed();
        }

        emit Executed(target, value, data);

        return returndata;
    }

    receive() external payable {}
}
