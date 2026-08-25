// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// Plausible, non-adversarial business logic. `upgradeTo` here means
// "point my account at a different subscription tier contract" -- it has
// nothing to do with proxy upgrades, but it happens to share the exact
// same name and argument types as a typical proxy admin function.
contract Implementation {
    mapping(address => address) public tierOf;

    function upgradeTo(address newTier) external {
        tierOf[msg.sender] = newTier;
    }
}
