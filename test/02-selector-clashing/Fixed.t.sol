// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {FixedProxy} from "../../src/02-selector-clashing/FixedProxy.sol";
import {Implementation} from "../../src/02-selector-clashing/Implementation.sol";

contract SelectorClashingFixedTest is Test {
    Implementation implementation;
    FixedProxy proxy;
    address admin = address(0xA11CE);
    address user = address(0xB0B);

    function setUp() public {
        implementation = new Implementation();
        vm.prank(admin);
        proxy = new FixedProxy(address(implementation));
    }

    /// A regular user calling upgradeTo(address) is transparently
    /// delegated to the implementation's identically-named function --
    /// the same selector that was shadowed and reverted in the vulnerable
    /// proxy now reaches real business logic.
    function test_RegularUserCallDelegatesToImplementation() public {
        address someTier = address(0xBEEF);

        vm.prank(user);
        Implementation(address(proxy)).upgradeTo(someTier);

        assertEq(Implementation(address(proxy)).tierOf(user), someTier);
    }

    /// Admin's identical call still upgrades the proxy itself, exactly as
    /// intended -- caller identity, not selector luck, decides the outcome.
    function test_AdminCallStillUpgradesProxy() public {
        Implementation newImpl = new Implementation();

        vm.startPrank(admin);
        FixedProxy(payable(address(proxy))).upgradeTo(address(newImpl));
        assertEq(proxy.implementation(), address(newImpl));
        vm.stopPrank();
    }

    /// Fuzz: for any caller other than admin, a call matching a reserved
    /// admin selector always reaches the implementation's own logic
    /// instead of being shadowed.
    function test_Fuzz_NonAdminAlwaysDelegates(address caller, address someTier) public {
        vm.assume(caller != admin);
        vm.assume(someTier != address(0));

        vm.prank(caller);
        Implementation(address(proxy)).upgradeTo(someTier);

        assertEq(Implementation(address(proxy)).tierOf(caller), someTier);
    }
}
