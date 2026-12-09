// The EIP-8141 default code, with the set-delegate operation, written as EVM code.
//
// The protocol runs this logic as the top-level call of a frame whose resolved
// target has no code. calldata is frame.data and address() is the resolved target.
// See README.md for what this code cannot express.

object "DefaultCode" {
    code {
        datacopy(0, dataoffset("runtime"), datasize("runtime"))
        return(0, datasize("runtime"))
    }
    object "runtime" {
        code {
            let index := txparam(0x0a)                 // TXPARAM_CURRENT_FRAME_INDEX
            let mode := frameparam(index, 0x02)        // FRAMEPARAM_MODE

            switch mode
            case 1 {                                   // VERIFY
                verify(index)
            }
            case 3 {                                   // PROOF
                revert(0, 0)                           // an account without code is not a verifier
            }
            case 2 {                                   // SENDER
                if isSetDelegate() { setDelegate(index) }
            }
            // SENDER and DEFAULT: succeed like a call to empty code.
            stop()

            // VERIFY: approve if the transaction carries the account's secp256k1 signature.
            function verify(frame) {
                let scope := frameparam(frame, 0x06)   // frame.flags & APPROVE_SCOPE_MASK
                if iszero(scope) { revert(0, 0) }
                if calldatasize() { revert(0, 0) }
                if iszero(hasSenderClaim()) { revert(0, 0) }
                approve(0, 0, scope)                   // ends the frame
            }

            // The frame is a set-delegate operation if the sender calls itself
            // with the selector of setDelegate(address).
            function isSetDelegate() -> yes {
                if iszero(eq(address(), txparam(0x02))) { leave }     // TXPARAM_SENDER
                if lt(calldatasize(), 4) { leave }
                yes := eq(shr(224, calldataload(0)), 0xca5eb5e1)      // SET_DELEGATE_SELECTOR
            }

            function setDelegate(frame) {
                // 1. frame.data is the selector and one address.
                if iszero(eq(calldatasize(), 36)) { revert(0, 0) }    // SET_DELEGATE_DATA_LENGTH
                let delegate := calldataload(4)
                if shr(160, delegate) { revert(0, 0) }

                // 2. The frame is in an atomic batch with a following call to the sender.
                if iszero(frameparam(frame, 0x07)) { revert(0, 0) }   // FRAMEPARAM_ATOMIC_BATCH
                let next := add(frame, 1)
                if iszero(lt(next, txparam(0x09))) { revert(0, 0) }   // TXPARAM_FRAME_COUNT
                if iszero(eq(frameparam(next, 0x02), 2)) { revert(0, 0) }              // SENDER
                if iszero(eq(frameparam(next, 0x00), txparam(0x02))) { revert(0, 0) }  // resolved target

                // 3. The account's ECDSA key signed the transaction.
                if iszero(hasSenderClaim()) { revert(0, 0) }

                // 4. State gas for the new indicator is charged by the protocol.

                // 5. SETSELFDELEGATE charges the delegate's access, halts unless the
                //    delegate holds regular code, and records 0xef0101 || delegate
                //    as the account's pending code.
                setselfdelegate(delegate)

                // 6. End the frame, with no return data and no logs.
                stop()
            }

            // The claim (SECP256K1_VERIFIER, this account, signature hash).
            function hasSenderClaim() -> yes {
                yes := hasclaim(0x81a1, address(), txparam(0x08))     // TXPARAM_SIG_HASH
            }

            // New instructions. The first argument is the top of the stack.
            function txparam(param) -> value {
                value := verbatim_1i_1o(hex"b0", param)                 // TXPARAM
            }
            function frameparam(frameIndex, param) -> value {
                value := verbatim_2i_1o(hex"b3", frameIndex, param)     // FRAMEPARAM
            }
            function hasclaim(verifier, key, msg) -> proven {
                proven := verbatim_3i_1o(hex"b4", verifier, key, msg)   // HASCLAIM
            }
            function approve(offset, length, scope) {
                verbatim_3i_0o(hex"aa", offset, length, scope)          // APPROVE
            }
            function setselfdelegate(delegate) {
                verbatim_1i_0o(hex"a7", delegate)                       // SETSELFDELEGATE
            }
        }
    }
}
