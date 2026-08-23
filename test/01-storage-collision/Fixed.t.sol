// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {FixedProxy} from "../../src/01-storage-collision/FixedProxy.sol";
import {Implementation} from "../../src/01-storage-collision/Implementation.sol";

contract StorageCollisionFixedTest is Test {
    Implementation implementation;
    FixedProxy proxy;

    function setUp() public {
        implementation = new Implementation();
        proxy = new FixedProxy(address(implementation));
    }

    function test_SetValueThroughProxy() public {
        Implementation(address(proxy)).setValue(100);

        assertEq(Implementation(address(proxy)).value(), 100);
    }

    /// The same attack that bricked VulnerableProxy must no longer corrupt
    /// the implementation pointer, because it now lives in an EIP-1967 slot
    /// far outside the range any reasonable implementation contract will use.
    function test_ImplementationSlotSurvivesArbitraryWrites(uint256 arbitraryValue) public {
        address implBefore = proxy.implementation();

        Implementation(address(proxy)).setValue(arbitraryValue);

        assertEq(proxy.implementation(), implBefore, "implementation slot must be untouched");
        assertEq(Implementation(address(proxy)).value(), arbitraryValue);
    }

    function test_AdminSlotSurvivesArbitraryWrites(uint256 arbitraryValue) public {
        address adminBefore = proxy.admin();

        Implementation(address(proxy)).setValue(arbitraryValue);

        assertEq(proxy.admin(), adminBefore, "admin slot must be untouched");
    }
}
