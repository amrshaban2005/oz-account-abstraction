// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IEntryPoint} from "account-abstraction/interfaces/IEntryPoint.sol";
import {OZSimpleAccount} from "./OZSimpleAccount.sol";

contract SimpleAccountFactory {
    IEntryPoint public immutable ENTRY_POINT;

    event AccountCreated(address indexed account, address indexed owner, uint256 indexed salt);

    constructor(IEntryPoint _entryPoint) {
        ENTRY_POINT = _entryPoint;
    }

    function createAccount(address owner, uint256 salt) external returns (address account) {
        account = getAddress(owner, salt);

        if (account.code.length > 0) {
            return account;
        }

        bytes memory bytecode = abi.encodePacked(type(OZSimpleAccount).creationCode, abi.encode(owner, ENTRY_POINT));

        bytes32 finalSalt = bytes32(salt);

        assembly {
            account := create2(0, add(bytecode, 0x20), mload(bytecode), finalSalt)

            if iszero(account) {
                revert(0, 0)
            }
        }

        emit AccountCreated(account, owner, salt);
    }

    function getAddress(address owner, uint256 salt) public view returns (address predicted) {
        bytes memory bytecode = abi.encodePacked(type(OZSimpleAccount).creationCode, abi.encode(owner, ENTRY_POINT));

        bytes32 hash = keccak256(abi.encodePacked(bytes1(0xff), address(this), bytes32(salt), keccak256(bytecode)));

        predicted = address(uint160(uint256(hash)));
    }
}
