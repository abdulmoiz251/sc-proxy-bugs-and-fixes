# sc-proxy-bugs-and-fixes

A Foundry project for research, testing & understanding of common Smart Contract upgradeable-proxy vulnerabilities in Solidity.
Each module ships a **vulnerable** contract, a Foundry **exploit test** that breaks it, a hand-rolled **fixed** contract, 
and tests (including fuzz/invariant where relevant) proving the fix holds. No OpenZeppelin dependency — every fix is implemented without it to
demonstrate main problems and fixes.

Note: this project is for research and knowledge purposes. Verify any code before using in production.

## Layout
```
src/<module>/    -  Vulnerable*.sol and Fixed*.sol contracts per module
test/<module>/   -  Exploit.t.sol (breaks the vulnerable contract) and
                     Fixed.t.sol (proves the fix resists the same attack)
```

## Usage
```shell
forge build
forge test -vv
```

Run a single module's tests:
```shell
forge test --match-path "test/01-storage-collision/*" -vv
```
<br>

![Foundry Tests](./images/foundry-tests.png)