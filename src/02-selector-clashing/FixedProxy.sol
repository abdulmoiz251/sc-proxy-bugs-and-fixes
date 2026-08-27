// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// FIXED: routing is decided by the caller's identity via the `ifAdmin`
// modifier, not by which selector happens to match. When admin calls a
// reserved admin function, it runs normally. When anyone else calls with
// the exact same selector, the modifier forwards straight into the
// delegatecall path instead of running the admin function body -- so a
// same-named function on the implementation stays reachable by everyone
// except admin. This is the actual mechanism OpenZeppelin's
// TransparentUpgradeableProxy uses.
contract FixedProxy {
    bytes32 private constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;
    bytes32 private constant ADMIN_SLOT = 0xb53127684a568b3173ae13b9f8a6016e243e63b6e8ee1178d6a717850b5d6103;

    /// EIP-1967 mandates these events so off-chain indexers can track
    /// upgrades and admin handover.
    event Upgraded(address indexed implementation);
    event AdminChanged(address previousAdmin, address newAdmin);

    constructor(address initialImplementation) {
        _setImplementation(initialImplementation);
        _setAdmin(msg.sender);
    }

    /// Admin gets the reserved admin functions; every other caller is
    /// diverted into the delegatecall path even if their selector matches
    /// one of those functions. `_` never runs for non-admin callers
    /// because `_delegate` terminates execution via return/revert.
    modifier ifAdmin() {
        if (msg.sender == _admin()) {
            _;
        } else {
            _delegate(_implementation());
        }
    }

    /// Not `view`: for non-admin callers this can delegatecall into the
    /// implementation, which may write storage.
    function admin() external ifAdmin returns (address) {
        return _admin();
    }

    function implementation() external ifAdmin returns (address) {
        return _implementation();
    }

    function upgradeTo(address newImplementation) external ifAdmin {
        _setImplementation(newImplementation);
    }

    /// Lets admin set a new admin address
    function changeAdmin(address newAdmin) external ifAdmin {
        require(newAdmin != address(0), "FixedProxy: new admin is the zero address");
        _setAdmin(newAdmin);
    }

    function _admin() private view returns (address adm) {
        bytes32 slot = ADMIN_SLOT;
        assembly {
            adm := sload(slot)
        }
    }

    function _implementation() private view returns (address impl) {
        bytes32 slot = IMPLEMENTATION_SLOT;
        assembly {
            impl := sload(slot)
        }
    }

    /// Rejecting a codeless address is what stops a typo or an admin who
    /// meant to call the implementation's same-named upgradeTo from
    /// silently setting proxy to an address with no code
    function _setImplementation(address newImplementation) private {
        require(newImplementation.code.length > 0, "FixedProxy: implementation is not a contract");
        bytes32 slot = IMPLEMENTATION_SLOT;
        assembly {
            sstore(slot, newImplementation)
        }
        emit Upgraded(newImplementation);
    }

    function _setAdmin(address newAdmin) private {
        address previousAdmin = _admin();
        bytes32 slot = ADMIN_SLOT;
        assembly {
            sstore(slot, newAdmin)
        }
        emit AdminChanged(previousAdmin, newAdmin);
    }

    function _delegate(address impl) private {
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

    fallback() external payable {
        _delegate(_implementation());
    }
}
