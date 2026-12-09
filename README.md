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
2. the frame is in an atomic batch and the next frame is a `SENDER` frame to the sender;
3. the transaction proves the account's secp256k1 signature.

It then runs `SETSELFDELEGATE(delegate)`. The instruction itself halts unless the delegate holds regular code: not empty, not a delegation, not a precompile or protocol verifier. When the frame ends, the account's code is `0xef0101 || delegate` and its ECDSA key can no longer send transactions.

## What EVM code cannot express

- **Gas.** The default code draws no execution gas of its own. This code would pay for every instruction.
- **State gas.** The operation charges state gas for the new indicator, and for a new account if the sender does not exist yet, and does not charge `SETSELFDELEGATE_GAS`. No instruction charges state gas directly.
- **The opcode on empty code.** `SETSELFDELEGATE` halts unless the account already holds a delegation. The pull request adds one exception for this case.
- **Only frames.** This is what a frame runs when its target has no code. A `CALL` to such an account still runs nothing.

## Assumptions

- `SETSELFDELEGATE` is used as the pull request specifies it: it checks the delegate, halts on a bad one and pushes nothing. EIP-7851 as merged today differs.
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
