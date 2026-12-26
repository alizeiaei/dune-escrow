// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @notice One irrevocable set of terms per contract. The deployer is the buyer.
/// @dev For conventional exact-transfer ERC-20s only. All periods use block time.
contract DuneEscrow is ReentrancyGuard {
    using SafeERC20 for IERC20;

    enum State {
        Unfunded,
        Funded,
        Submitted,
        Disputed,
        Settled
    }
    enum Reason {
        Approval,
        VoluntaryRefund,
        Arbitration,
        MissedDelivery,
        ReviewExpired,
        ArbitrationExpired
    }

    IERC20 public immutable token;
    address public immutable buyer;
    address public immutable seller;
    address public immutable arbiter;
    uint256 public immutable amount;
    uint256 public constant DELIVERY = 7 days;
    uint256 public constant REVIEW = 3 days;
    uint256 public constant ARBITRATION = 5 days;

    State public state;
    uint256 public deadline;
    bytes32 public deliveryHash;
    uint256 public paidToSeller;
    uint256 public returnedToBuyer;

    error InvalidTerms();
    error Unauthorized();
    error WrongState();
    error Expired();
    error NotExpired();
    error EmptyDelivery();
    error InvalidAward();
    error IncorrectTransfer();

    event Funded(uint256 amount, uint256 deliveryDeadline);
    event Submitted(bytes32 indexed deliveryHash, uint256 reviewDeadline);
    event Disputed(uint256 arbitrationDeadline);
    event Settled(Reason indexed reason, uint256 toSeller, uint256 toBuyer);

    constructor(IERC20 asset, address freelancer, address judge, uint256 price) {
        if (
            address(asset).code.length == 0 || price == 0 || freelancer == address(0) || judge == address(0)
                || msg.sender == freelancer || msg.sender == judge || freelancer == judge || freelancer == address(this)
                || judge == address(this)
        ) revert InvalidTerms();
        token = asset;
        buyer = msg.sender;
        seller = freelancer;
        arbiter = judge;
        amount = price;
    }

    /// @notice The delivery clock starts only after the buyer provides the entire price.
    function fund() external nonReentrant {
        if (msg.sender != buyer) revert Unauthorized();
        if (state != State.Unfunded) revert WrongState();
        uint256 previous = token.balanceOf(address(this));
        token.safeTransferFrom(buyer, address(this), amount);
        if (token.balanceOf(address(this)) != previous + amount) revert IncorrectTransfer();
        state = State.Funded;
        deadline = block.timestamp + DELIVERY;
        emit Funded(amount, deadline);
    }

    /// @notice The hash identifies an off-chain delivery. It is not proof of quality.
    function submit(bytes32 digest) external nonReentrant {
        _check(seller, State.Funded);
        if (digest == bytes32(0)) revert EmptyDelivery();
        deliveryHash = digest;
        state = State.Submitted;
        deadline = block.timestamp + REVIEW;
        emit Submitted(digest, deadline);
    }

    function approve() external nonReentrant {
        _check(buyer, State.Submitted);
        _settle(amount, Reason.Approval);
    }

    /// @notice The seller can voluntarily refund before submitting work.
    function refund() external nonReentrant {
        _check(seller, State.Funded);
        _settle(0, Reason.VoluntaryRefund);
    }

    function dispute() external nonReentrant {
        _check(buyer, State.Submitted);
        state = State.Disputed;
        deadline = block.timestamp + ARBITRATION;
        emit Disputed(deadline);
    }

    /// @param sellerShare Amount in token base units. The remainder goes to the buyer.
    function resolve(uint256 sellerShare) external nonReentrant {
        _check(arbiter, State.Disputed);
        if (sellerShare > amount) revert InvalidAward();
        _settle(sellerShare, Reason.Arbitration);
    }

    /// @notice At the exact deadline normal actions close. Anyone may settle, including a third party.
    function settleExpired() external nonReentrant {
        State current = state;
        if (current == State.Unfunded || current == State.Settled) revert WrongState();
        if (block.timestamp < deadline) revert NotExpired();
        if (current == State.Funded) _settle(0, Reason.MissedDelivery);
        else if (current == State.Submitted) _settle(amount, Reason.ReviewExpired);
        else _settle(amount / 2, Reason.ArbitrationExpired);
    }

    function _check(address actor, State expected) private view {
        if (msg.sender != actor) revert Unauthorized();
        if (state != expected) revert WrongState();
        if (block.timestamp >= deadline) revert Expired();
    }

    function _settle(uint256 sellerShare, Reason reason) private {
        state = State.Settled;
        deadline = 0;
        paidToSeller = sellerShare;
        returnedToBuyer = amount - sellerShare;
        _pay(seller, sellerShare);
        _pay(buyer, returnedToBuyer);
        emit Settled(reason, sellerShare, returnedToBuyer);
    }

    function _pay(address recipient, uint256 value) private {
        if (value == 0) return;
        uint256 previous = token.balanceOf(recipient);
        token.safeTransfer(recipient, value);
        if (token.balanceOf(recipient) != previous + value) revert IncorrectTransfer();
    }
}
