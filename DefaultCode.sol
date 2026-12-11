// SPDX-License-Identifier: CC0-1.0
pragma solidity >=0.8.24;

// The EIP-8141 default code, with the set-delegate operation, written in Solidity.
//
// Solidity cannot emit the new instructions or make the protocol's write, so they
// are declared without a body
// and the contracts are abstract. This file is for reading. DefaultCode.yul is the
// same logic with the instructions as raw bytes, and it compiles to bytecode.

/// The new instructions of EIP-8141, and the write the protocol makes.
abstract contract FrameInstructions {
    /// TXPARAM (0xb0): a field of the transaction.
    function txparam(uint256 param) internal view virtual returns (uint256);

    /// FRAMEPARAM (0xb3): a field of one frame.
    function frameparam(uint256 frameIndex, uint256 param) internal view virtual returns (uint256);

    /// HASCLAIM (0xb4): whether a proof frame proves (verifier, key, message).
    function hasclaim(address verifier, bytes32 key, bytes32 message) internal view virtual returns (bool);

    /// APPROVE (0xaa): approve with the given scope. Ends the frame.
    function approve(uint256 scope) internal virtual;

    /// Not an instruction: the protocol sets this account's code to
    /// 0xef0101 || delegate and ends the frame. It charges SETSELFDELEGATE_WRITE_GAS
    /// and the state gas of the indicator. The delegate is not checked.
    function writeDelegation(address delegate) internal virtual;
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
    uint256 constant TX_CURRENT_FRAME_INDEX = 0x0a;

    // FRAMEPARAM fields.
    uint256 constant FRAME_MODE = 0x02;
    uint256 constant FRAME_ALLOWED_SCOPE = 0x06;

    address constant SECP256K1_VERIFIER = address(0x81a1);
    bytes4 constant SET_DELEGATE_SELECTOR = 0xca5eb5e1; // setDelegate(address)
    uint256 constant SET_DELEGATE_DATA_LENGTH = 24;

    fallback() external payable {
        uint256 frame = txparam(TX_CURRENT_FRAME_INDEX);
        uint256 mode = frameparam(frame, FRAME_MODE);

        if (mode == VERIFY) {
            verify(frame);
        } else if (mode == PROOF) {
            revert(); // an account without code is not a verifier
        } else if (mode == SENDER && isSetDelegate()) {
            setDelegate();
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

    function setDelegate() private {
        // 1. frame.data is the selector and a 20-byte address, not zero.
        if (msg.data.length != SET_DELEGATE_DATA_LENGTH) revert();
        address delegate = address(bytes20(msg.data[4:24]));
        if (delegate == address(0)) revert();

        // 2. The account's ECDSA key signed the transaction.
        if (!hasSenderClaim()) revert();

        // 3. State gas for a new account and
        // 4. the write gas and state gas of the indicator are charged by the protocol.

        // 5. Set the code to 0xef0101 || delegate. This ends the frame.
        writeDelegation(delegate);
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
