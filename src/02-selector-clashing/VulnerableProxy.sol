// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// VULNERABLE: admin functions and the delegatecall fallback share the same
// selector-dispatch namespace, with no rule for which one wins when a
// caller's selector matches both. Solidity's built-in dispatcher always
// resolves to the proxy's own declared function first -- so ANY caller,
// admin or not, who invokes `upgradeTo(address)` hits the proxy's
// admin-gated logic and can never reach an identically-named function
// defined on the implementation.
contract VulnerableProxy {
    // Same EIP-1967 slots as the module-1 fix -- storage collision is a
    // separate, already-solved problem; this module isolates selector
    // clashing on its own.
    bytes32 private constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;
    bytes32 private constant ADMIN_SLOT = 0xb53127684a568b3173ae13b9f8a6016e243e63b6e8ee1178d6a717850b5d6103;

    constructor(address _implementation) {
        _setImplementation(_implementation);
        _setAdmin(msg.sender);
    }

    modifier onlyAdmin() {
        require(msg.sender == admin(), "VulnerableProxy: not admin");
        _;
    }

    function implementation() public view returns (address impl) {
        bytes32 slot = IMPLEMENTATION_SLOT;
        assembly {
            impl := sload(slot)
        }
    }

    function admin() public view returns (address adm) {
        bytes32 slot = ADMIN_SLOT;
        assembly {
            adm := sload(slot)
        }
    }

    /// Same name + argument types as Implementation.upgradeTo -- this is
    /// the collision. Solidity's dispatcher always routes calls with this
    /// selector here, never to the implementation, regardless of caller.
    function upgradeTo(address newImplementation) external onlyAdmin {
        _setImplementation(newImplementation);
    }

    function _setImplementation(address _implementation) private {
        bytes32 slot = IMPLEMENTATION_SLOT;
        assembly {
            sstore(slot, _implementation)
        }
    }

    function _setAdmin(address _admin) private {
        bytes32 slot = ADMIN_SLOT;
        assembly {
            sstore(slot, _admin)
        }
    }

    fallback() external payable {
        address impl = implementation();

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
