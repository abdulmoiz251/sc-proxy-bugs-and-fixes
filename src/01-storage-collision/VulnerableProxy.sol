// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// VULNERABLE: implementation/admin occupy slots 0/1, the same slots the
// implementation contract's own state variables use during delegatecall.
contract VulnerableProxy {
    address public implementation;
    address public admin;

    constructor(address _implementation) {
        implementation = _implementation;
        admin = msg.sender;
    }

    fallback() external payable {
        address impl = implementation;

        assembly {
            calldatacopy(0, 0, calldatasize())

            let success := delegatecall(gas(), impl, 0, calldatasize(), 0, 0)

            returndatacopy(0, 0, returndatasize())

            switch success
            case 0 {
                revert(0, returndatasize())
            }
            default {
                return(0, returndatasize())
            }
        }
    }
}
