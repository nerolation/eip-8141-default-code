# EIP-8141 default code

The default code of [EIP-8141](https://eips.ethereum.org/EIPS/eip-8141), written as contract code, in Yul and in Solidity. It includes the set-delegate operation, added in [ethereum/EIPs#12853](https://github.com/ethereum/EIPs/pull/12853), which gives the account the ECDSA-disabled delegation of [EIP-7851](https://eips.ethereum.org/EIPS/eip-7851).

This is an illustration, not a deployment. The protocol defines the default code natively; nothing is deployed at any address. The files show that the logic is ordinary contract logic, and where it is not.

| File | What it is |
| --- | --- |
| `DefaultCode.yul` | Compiles to bytecode. The new instructions are emitted as raw bytes. |
| `DefaultCode.sol` | The same logic for reading. Solidity cannot emit the new instructions or make the protocol's write, so they are declared without a body and the contract is abstract. |

## What it does

| Frame mode | Behaviour |
| --- | --- |
| `VERIFY` | Approves with the scope the frame allows, if the frame data is empty and the transaction proves the account's secp256k1 signature over the signature hash. |
| `PROOF` | Reverts. |
| `SENDER`, to the sender, data starting with the selector of `setDelegate(address)` | Runs the set-delegate operation. |
| `SENDER`, `DEFAULT` otherwise | Succeeds, like a call to empty code. |

The set-delegate operation checks that:

1. the data is the selector and a 20-byte address, 24 bytes, not ABI-encoded, and the address is not zero;
2. the transaction proves the account's secp256k1 signature.

The protocol then sets the account's code to `0xef0101 || delegate` and the frame ends. The delegate is not checked otherwise. The next frame already runs the code of the delegate, and the ECDSA key can no longer send transactions of other types or sign EIP-7702 authorizations.

The operation does not require a setup call. The sender should put the frame in an atomic batch with a following call to the account, so that a failed wallet setup undoes the delegation.

## What EVM code cannot express

- **Gas.** The default code draws no execution gas of its own. This code would pay for every instruction.
- **The write.** No instruction gives an account without code its first delegation. `SETSELFDELEGATE` halts unless the account already holds one, and it writes only when the frame has ended. The protocol makes the write itself. The Yul file emits `0xa7` in its place so that it compiles.
- **The charges.** The operation charges `SETSELFDELEGATE_WRITE_GAS` and the state gas of the indicator, and the state gas of a new account if the sender does not exist yet. No instruction does that.
- **Only frames.** This is what a frame runs when its target has no code. A `CALL` to such an account still runs nothing.

## Assumptions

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
