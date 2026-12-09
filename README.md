# EIP-8141 default code

The default code of [EIP-8141](https://eips.ethereum.org/EIPS/eip-8141), written as contract code, in Yul and in Solidity. It includes the set-delegate operation proposed in [ethereum/EIPs#12853](https://github.com/ethereum/EIPs/pull/12853), which uses `SETSELFDELEGATE` of [EIP-7851](https://eips.ethereum.org/EIPS/eip-7851).

This is an illustration, not a deployment. The protocol defines the default code natively; nothing is deployed at any address. The files show that the logic is ordinary contract logic, and where it is not.

| File | What it is |
| --- | --- |
| `DefaultCode.yul` | Compiles to bytecode. The new instructions are emitted as raw bytes. |
| `DefaultCode.sol` | The same logic for reading. Solidity cannot emit the new instructions, so they are declared without a body and the contract is abstract. |

## What it does

| Frame mode | Behaviour |
| --- | --- |
| `VERIFY` | Approves with the scope the frame allows, if the frame data is empty and the transaction proves the account's secp256k1 signature over the signature hash. |
| `PROOF` | Reverts. |
| `SENDER`, to the sender, with the selector of `setDelegate(address)` | Runs the set-delegate operation. |
| `SENDER`, `DEFAULT` otherwise | Succeeds, like a call to empty code. |

The set-delegate operation checks that:

1. the data is the selector and one address;
2. the transaction proves the account's secp256k1 signature.

It then runs `SETSELFDELEGATE(delegate)`, which ends the frame. The delegate is not checked, except that it must not be zero, as with an EIP-7702 authorization. Afterwards the account's code is `0xef0101 || delegate` and its ECDSA key can no longer send transactions.

The operation does not require a setup call. The sender should put the frame in an atomic batch with a following call to the account, so that a failed wallet setup undoes the delegation.

## What EVM code cannot express

- **Gas.** The default code draws no execution gas of its own. This code would pay for every instruction.
- **State gas for a new account.** If the sender does not exist yet, the operation charges state gas for the account. No instruction does that directly. The state gas for the indicator is charged by `SETSELFDELEGATE` itself.
- **The opcode on empty code.** `SETSELFDELEGATE` halts unless the account already holds a delegation. The pull request adds one exception for this case.
- **Only frames.** This is what a frame runs when its target has no code. A `CALL` to such an account still runs nothing.

## Assumptions

- `SETSELFDELEGATE` is used as the pull request specifies it: it writes the indicator at once, ends the frame and pushes nothing. EIP-7851 as merged today differs.
- The verifier address `0x81a1` is provisional in EIP-8141.
- The specifications are drafts and may change.

## Compile

```sh
solc --strict-assembly --bin DefaultCode.yul
solc DefaultCode.sol
```

The Yul file emits the new instructions with `verbatim`, so any recent `solc` compiles it. No client runs the result yet. The Solidity file only type-checks.

## License

[CC0](https://creativecommons.org/publicdomain/zero/1.0/).
