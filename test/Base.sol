// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {DuneEscrow} from "../src/DuneEscrow.sol";
import {DuneToken} from "./fixtures/DuneToken.sol";

interface Vm {
    function prank(address sender) external;
    function warp(uint256 time) external;
    function expectRevert(bytes4 reason) external;
    function expectRevert(bytes calldata reason) external;
    function expectEmit(bool a, bool b, bool c, bool data, address emitter) external;
    function snapshotState() external returns (uint256);
    function revertToState(uint256 id) external returns (bool);
    function toString(uint256 value) external pure returns (string memory);
    function toString(address value) external pure returns (string memory);
    function toString(bytes32 value) external pure returns (string memory);
}

abstract contract Base {
    Vm internal constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address internal constant BUYER = address(0xB0B);
    address internal constant SELLER = address(0xA11CE);
    address internal constant ARBITER = address(0xDEC1DE);
    uint256 internal constant PRICE = 2400e18;
    uint256 internal constant START = 2_000_000_000;
    bytes32 internal constant WORK = keccak256("Dune / Identity design / delivery v1");
    DuneToken internal token;
    DuneEscrow internal escrow;

    function setUp() public virtual {
        vm.warp(START);
        token = new DuneToken(BUYER);
        vm.prank(BUYER);
        escrow = new DuneEscrow(token, SELLER, ARBITER, PRICE);
    }

    function fund() internal {
        vm.prank(BUYER);
        token.approve(address(escrow), PRICE);
        vm.prank(BUYER);
        escrow.fund();
    }

    function submit() internal {
        vm.prank(SELLER);
        escrow.submit(WORK);
    }

    function dispute() internal {
        vm.prank(BUYER);
        escrow.dispute();
    }

    function checkPaid(uint256 sellerAmount) internal view {
        require(escrow.state() == DuneEscrow.State.Settled && escrow.deadline() == 0, "not settled");
        require(escrow.paidToSeller() == sellerAmount && escrow.returnedToBuyer() == PRICE - sellerAmount, "accounting");
        require(
            token.balanceOf(SELLER) == sellerAmount && token.balanceOf(BUYER) == token.totalSupply() - sellerAmount,
            "balances"
        );
        require(token.balanceOf(address(escrow)) == 0 && token.balanceOf(ARBITER) == 0, "residual funds");
    }
}
