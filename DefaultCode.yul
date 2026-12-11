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
                if isSetDelegate() { setDelegate() }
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

            function setDelegate() {
                // 1. frame.data is the selector and a 20-byte address, not zero.
                if iszero(eq(calldatasize(), 24)) { revert(0, 0) }    // SET_DELEGATE_DATA_LENGTH
                let delegate := shr(96, calldataload(4))
                if iszero(delegate) { revert(0, 0) }

                // 2. The account's ECDSA key signed the transaction.
                if iszero(hasSenderClaim()) { revert(0, 0) }

                // 3. State gas for a new account and
                // 4. the write gas and state gas of the indicator are charged by the protocol.

                // 5. The protocol sets the account's code to 0xef0101 || delegate.
                //    The frame ends successfully. The delegate is not checked otherwise.
                writeDelegation(delegate)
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

            // Not an instruction: the protocol makes this write itself. SETSELFDELEGATE
            // (0xa7) stands in so that the file compiles. The real instruction halts on
            // an account without code and writes only when the frame has ended.
            function writeDelegation(delegate) {
                verbatim_1i_0o(hex"a7", delegate)
            }
        }
    }
}
