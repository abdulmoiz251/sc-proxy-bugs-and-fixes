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

    // --- Codeless Proxy Contract Tests ----------------------------------------

    /// admin meaning to call the implementation's same-named upgradeTo 
    /// (to set a subscription tier) instead hits the proxy's admin 
    /// function. Previously that silently repointed the proxy
    /// at a codeless address and broke it for every user, now it reverts.
    function test_AdminCannotBrickProxyWithCodelessAddress() public {
        vm.prank(admin);
        vm.expectRevert(bytes("FixedProxy: implementation is not a contract"));
        FixedProxy(payable(address(proxy))).upgradeTo(address(0xBEEF));

        // Proxy still works for users afterwards.
        vm.prank(user);
        Implementation(address(proxy)).upgradeTo(address(0xCAFE));
        assertEq(Implementation(address(proxy)).tierOf(user), address(0xCAFE));
    }

    function test_ConstructorRejectsCodelessImplementation() public {
        vm.expectRevert(bytes("FixedProxy: implementation is not a contract"));
        new FixedProxy(address(0));

        vm.expectRevert(bytes("FixedProxy: implementation is not a contract"));
        new FixedProxy(address(0xDEAD));
    }

    function test_Fuzz_UpgradeToRejectsAnyCodelessAddress(address notAContract) public {
        vm.assume(notAContract.code.length == 0);

        vm.prank(admin);
        vm.expectRevert(bytes("FixedProxy: implementation is not a contract"));
        FixedProxy(payable(address(proxy))).upgradeTo(notAContract);
    }

    // --- EIP-1967 events ----------------------------------------

    event Upgraded(address indexed implementation);
    event AdminChanged(address previousAdmin, address newAdmin);

    function test_UpgradeEmitsUpgradedEvent() public {
        Implementation newImpl = new Implementation();

        vm.expectEmit(true, false, false, true, address(proxy));
        emit Upgraded(address(newImpl));

        vm.prank(admin);
        FixedProxy(payable(address(proxy))).upgradeTo(address(newImpl));
    }

    function test_ConstructorEmitsInitialEvents() public {
        Implementation newImpl = new Implementation();

        vm.expectEmit(false, false, false, true);
        emit Upgraded(address(newImpl));
        vm.expectEmit(false, false, false, true);
        emit AdminChanged(address(0), admin);

        vm.prank(admin);
        new FixedProxy(address(newImpl));
    }

    // --- admin handover ------------------------------------------

    function test_ChangeAdminTransfersControl() public {
        address newAdmin = address(0xD00D);

        vm.expectEmit(false, false, false, true, address(proxy));
        emit AdminChanged(admin, newAdmin);

        vm.prank(admin);
        FixedProxy(payable(address(proxy))).changeAdmin(newAdmin);

        // New admin holds the reserved admin functions...
        vm.prank(newAdmin);
        assertEq(proxy.admin(), newAdmin);

        // and the old admin is now just a regular user, so their
        // upgradeTo call reaches the implementation's business logic.
        vm.prank(admin);
        Implementation(address(proxy)).upgradeTo(address(0xCAFE));
        assertEq(Implementation(address(proxy)).tierOf(admin), address(0xCAFE));
    }

    function test_ChangeAdminRejectsZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert(bytes("FixedProxy: new admin is the zero address"));
        FixedProxy(payable(address(proxy))).changeAdmin(address(0));
    }

    /// changeAdmin is itself a reserved admin selector, so a non-admin
    /// caller must be delegated rather than allowed to seize control.
    function test_NonAdminCannotChangeAdmin() public {
        vm.prank(user);
        // Implementation has no changeAdmin(address), so the delegated call
        // finds no matching function and reverts -- control is not taken.
        (bool ok,) = address(proxy).call(abi.encodeWithSignature("changeAdmin(address)", user));
        assertFalse(ok, "non-admin changeAdmin must not succeed");

        vm.prank(admin);
        assertEq(proxy.admin(), admin, "admin unchanged");
    }
}
