# EIP-8141 default code

The default code of [EIP-8141](https://eips.ethereum.org/EIPS/eip-8141), written as EVM code in Yul. It includes the set-delegate operation proposed in [ethereum/EIPs#12853](https://github.com/ethereum/EIPs/pull/12853), which uses `SETSELFDELEGATE` of [EIP-7851](https://eips.ethereum.org/EIPS/eip-7851).

This is an illustration, not a deployment. The protocol defines the default code natively; nothing is deployed at any address. The file shows that the logic is ordinary contract logic, and where it is not.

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
3. the transaction proves the account's secp256k1 signature;
4. the delegate holds regular code: not empty, not a delegation, not a precompile or protocol verifier.

It then runs `SETSELFDELEGATE(delegate)`. When the frame ends, the account's code is `0xef0101 || delegate` and its ECDSA key can no longer send transactions.

## What EVM code cannot express

- **Gas.** The default code draws no execution gas of its own. This code would pay for every instruction.
- **State gas.** The operation charges state gas for the new indicator, and for a new account if the sender does not exist yet, and does not charge `SETSELFDELEGATE_GAS`. No instruction charges state gas directly.
- **Created in the current transaction.** The operation rejects a delegate created in the same transaction. EVM code cannot see this.
- **The opcode on empty code.** `SETSELFDELEGATE` halts unless the account already holds a delegation. The pull request adds one exception for this case.
- **Only frames.** This is what a frame runs when its target has no code. A `CALL` to such an account still runs nothing.

## Assumptions

- `SETSELFDELEGATE` has no opcode number yet. The code uses `0xa7`, which is proposed.
- The verifier addresses `0x81a1` to `0x81a3` are provisional in EIP-8141.
- The precompile set is `0x01` to `0x11` and `0x100`. It depends on the fork.
- The specifications are drafts and may change.

## Compile

```sh
solc --strict-assembly --bin DefaultCode.yul
```

The new instructions are emitted with `verbatim`, so any recent `solc` compiles it. No client runs the result yet.

## License

[CC0](https://creativecommons.org/publicdomain/zero/1.0/).
