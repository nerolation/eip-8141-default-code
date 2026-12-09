// SPDX-License-Identifier: CC0-1.0
pragma solidity >=0.8.24;

// The EIP-8141 default code, with the set-delegate operation, written in Solidity.
//
// Solidity cannot emit the new instructions, so they are declared without a body
// and the contracts are abstract. This file is for reading. DefaultCode.yul is the
// same logic with the instructions as raw bytes, and it compiles to bytecode.

/// The new instructions of EIP-8141 and EIP-7851.
abstract contract FrameInstructions {
    /// TXPARAM (0xb0): a field of the transaction.
    function txparam(uint256 param) internal view virtual returns (uint256);

    /// FRAMEPARAM (0xb3): a field of one frame.
    function frameparam(uint256 frameIndex, uint256 param) internal view virtual returns (uint256);

    /// HASCLAIM (0xb4): whether a proof frame proves (verifier, key, message).
    function hasclaim(address verifier, bytes32 key, bytes32 message) internal view virtual returns (bool);

    /// APPROVE (0xaa): approve with the given scope. Ends the frame.
    function approve(uint256 scope) internal virtual;

    /// SETSELFDELEGATE (0xa7): record 0xef0101 || delegate as this account's pending code.
    /// Charges the delegate's access and halts unless the delegate holds regular code.
    function setselfdelegate(address delegate) internal virtual;
}

/// What the protocol runs as the top-level call of a frame whose resolved target
/// has no code. msg.data is frame.data and address(this) is the resolved target.
abstract contract DefaultCode is FrameInstructions {
    // Frame modes.
    uint256 constant VERIFY = 1;
    uint256 constant SENDER = 2;
    uint256 constant PROOF = 3;

    // TXPARAM fields.
    uint256 constant TX_SENDER = 0x02;
    uint256 constant TX_SIG_HASH = 0x08;
    uint256 constant TX_FRAME_COUNT = 0x09;
    uint256 constant TX_CURRENT_FRAME_INDEX = 0x0a;

    // FRAMEPARAM fields.
    uint256 constant FRAME_RESOLVED_TARGET = 0x00;
    uint256 constant FRAME_MODE = 0x02;
    uint256 constant FRAME_ALLOWED_SCOPE = 0x06;
    uint256 constant FRAME_ATOMIC_BATCH = 0x07;

    address constant SECP256K1_VERIFIER = address(0x81a1);
    bytes4 constant SET_DELEGATE_SELECTOR = 0xca5eb5e1; // setDelegate(address)
    uint256 constant SET_DELEGATE_DATA_LENGTH = 36;

    fallback() external payable {
        uint256 frame = txparam(TX_CURRENT_FRAME_INDEX);
        uint256 mode = frameparam(frame, FRAME_MODE);

        if (mode == VERIFY) {
            verify(frame);
        } else if (mode == PROOF) {
            revert(); // an account without code is not a verifier
        } else if (mode == SENDER && isSetDelegate()) {
            setDelegate(frame);
        }
        // SENDER and DEFAULT: succeed like a call to empty code.
    }

    /// VERIFY: approve if the transaction carries the account's secp256k1 signature.
    function verify(uint256 frame) private {
        uint256 scope = frameparam(frame, FRAME_ALLOWED_SCOPE);
        if (scope == 0) revert();
        if (msg.data.length != 0) revert();
        if (!hasSenderClaim()) revert();
        approve(scope);
    }

    /// The frame is a set-delegate operation if the sender calls itself
    /// with the selector of setDelegate(address).
    function isSetDelegate() private view returns (bool) {
        if (address(this) != sender()) return false;
        if (msg.data.length < 4) return false;
        return bytes4(msg.data[:4]) == SET_DELEGATE_SELECTOR;
    }

    function setDelegate(uint256 frame) private {
        // 1. frame.data is the selector and one address.
        if (msg.data.length != SET_DELEGATE_DATA_LENGTH) revert();
        uint256 word = uint256(bytes32(msg.data[4:36]));
        if (word >> 160 != 0) revert();
        address delegate = address(uint160(word));

        // 2. The frame is in an atomic batch with a following call to the sender.
        if (frameparam(frame, FRAME_ATOMIC_BATCH) == 0) revert();
        uint256 next = frame + 1;
        if (next >= txparam(TX_FRAME_COUNT)) revert();
        if (frameparam(next, FRAME_MODE) != SENDER) revert();
        if (frameparam(next, FRAME_RESOLVED_TARGET) != txparam(TX_SENDER)) revert();

        // 3. The account's ECDSA key signed the transaction.
        if (!hasSenderClaim()) revert();

        // 4. State gas for the new indicator is charged by the protocol.

        // 5. Record 0xef0101 || delegate. The instruction refuses a bad delegate.
        setselfdelegate(delegate);

        // 6. The frame ends, with no return data and no logs.
    }

    /// The claim (SECP256K1_VERIFIER, this account, signature hash).
    function hasSenderClaim() private view returns (bool) {
        bytes32 key = bytes32(uint256(uint160(address(this))));
        return hasclaim(SECP256K1_VERIFIER, key, bytes32(txparam(TX_SIG_HASH)));
    }

    function sender() private view returns (address) {
        return address(uint160(txparam(TX_SENDER)));
    }
}
