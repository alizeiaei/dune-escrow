// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Base} from "./Base.sol";
import {DuneEscrow} from "../src/DuneEscrow.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Errors} from "@openzeppelin/contracts/interfaces/draft-IERC6093.sol";

contract EscrowTest is Base {
    function testInvalidTerms() public {
        vm.expectRevert(DuneEscrow.InvalidTerms.selector);
        new DuneEscrow(token, SELLER, SELLER, PRICE);
        vm.expectRevert(DuneEscrow.InvalidTerms.selector);
        new DuneEscrow(token, address(this), ARBITER, PRICE);
        vm.expectRevert(DuneEscrow.InvalidTerms.selector);
        new DuneEscrow(token, address(0), ARBITER, PRICE);
        vm.expectRevert(DuneEscrow.InvalidTerms.selector);
        new DuneEscrow(token, SELLER, ARBITER, 0);
        vm.expectRevert(DuneEscrow.InvalidTerms.selector);
        new DuneEscrow(IERC20(SELLER), SELLER, ARBITER, PRICE);
    }

    function testFundingIsAtomic() public {
        vm.expectRevert(
            abi.encodeWithSelector(IERC20Errors.ERC20InsufficientAllowance.selector, address(escrow), 0, PRICE)
        );
        vm.prank(BUYER);
        escrow.fund();
        require(escrow.state() == DuneEscrow.State.Unfunded && escrow.deadline() == 0);
        fund();
        require(token.balanceOf(address(escrow)) == PRICE && escrow.deadline() == START + 7 days);
        require(token.allowance(BUYER, address(escrow)) == 0);
    }

    function testOnlyBuyerCanFundOnce() public {
        vm.expectRevert(DuneEscrow.Unauthorized.selector);
        escrow.fund();
        fund();
        vm.expectRevert(DuneEscrow.WrongState.selector);
        vm.prank(BUYER);
        escrow.fund();
    }

    function testApprovalPaysAndEmits() public {
        fund();
        vm.warp(START + 6 days);
        submit();
        require(escrow.deliveryHash() == WORK && escrow.deadline() == START + 9 days);
        vm.expectEmit(true, false, false, true, address(escrow));
        emit DuneEscrow.Settled(DuneEscrow.Reason.Approval, PRICE, 0);
        vm.prank(BUYER);
        escrow.approve();
        checkPaid(PRICE);
    }

    function testRefundBeforeSubmission() public {
        fund();
        vm.prank(SELLER);
        escrow.refund();
        checkPaid(0);
    }

    function testRoleChecks() public {
        fund();
        vm.expectRevert(DuneEscrow.Unauthorized.selector);
        vm.prank(BUYER);
        escrow.refund();
        vm.expectRevert(DuneEscrow.Unauthorized.selector);
        escrow.submit(WORK);
        submit();
        vm.expectRevert(DuneEscrow.Unauthorized.selector);
        vm.prank(SELLER);
        escrow.approve();
        vm.expectRevert(DuneEscrow.Unauthorized.selector);
        escrow.dispute();
        dispute();
        vm.expectRevert(DuneEscrow.Unauthorized.selector);
        vm.prank(BUYER);
        escrow.resolve(0);
        vm.expectRevert(DuneEscrow.Unauthorized.selector);
        vm.prank(SELLER);
        escrow.resolve(PRICE);
    }

    function testRejectEmptyAndRepeatedSubmission() public {
        fund();
        vm.expectRevert(DuneEscrow.EmptyDelivery.selector);
        vm.prank(SELLER);
        escrow.submit(0);
        submit();
        vm.expectRevert(DuneEscrow.WrongState.selector);
        submit();
    }

    function testNoSkippingStages() public {
        vm.expectRevert(DuneEscrow.WrongState.selector);
        escrow.settleExpired();
        vm.expectRevert(DuneEscrow.WrongState.selector);
        submit();
        fund();
        vm.expectRevert(DuneEscrow.WrongState.selector);
        dispute();
        vm.expectRevert(DuneEscrow.WrongState.selector);
        vm.prank(BUYER);
        escrow.approve();
        submit();
        vm.expectRevert(DuneEscrow.WrongState.selector);
        vm.prank(ARBITER);
        escrow.resolve(PRICE);
        dispute();
        vm.expectRevert(DuneEscrow.WrongState.selector);
        vm.prank(BUYER);
        escrow.approve();
    }

    function testNoDoubleSettlement() public {
        fund();
        submit();
        vm.prank(BUYER);
        escrow.approve();
        vm.expectRevert(DuneEscrow.WrongState.selector);
        vm.prank(BUYER);
        escrow.approve();
        vm.expectRevert(DuneEscrow.WrongState.selector);
        escrow.settleExpired();
        checkPaid(PRICE);
    }

    function testDeliveryDeadlineExact() public {
        fund();
        vm.warp(START + 7 days - 1);
        vm.expectRevert(DuneEscrow.NotExpired.selector);
        escrow.settleExpired();
        vm.warp(START + 7 days);
        vm.expectRevert(DuneEscrow.Expired.selector);
        submit();
        escrow.settleExpired();
        checkPaid(0);
    }

    function testReviewExpiredPaysSeller() public {
        fund();
        submit();
        vm.warp(START + 3 days);
        vm.expectRevert(DuneEscrow.Expired.selector);
        dispute();
        escrow.settleExpired();
        checkPaid(PRICE);
    }

    function testArbitrationExpirySplitsOddAmount() public {
        vm.prank(BUYER);
        DuneEscrow tiny = new DuneEscrow(token, SELLER, ARBITER, 11);
        vm.prank(BUYER);
        token.approve(address(tiny), 11);
        vm.prank(BUYER);
        tiny.fund();
        vm.prank(SELLER);
        tiny.submit(WORK);
        vm.prank(BUYER);
        tiny.dispute();
        vm.warp(START + 5 days);
        vm.expectRevert(DuneEscrow.Expired.selector);
        vm.prank(ARBITER);
        tiny.resolve(1);
        tiny.settleExpired();
        require(tiny.paidToSeller() == 5 && tiny.returnedToBuyer() == 6);
        require(token.balanceOf(SELLER) == 5 && token.balanceOf(address(tiny)) == 0);
    }

    function testAwardBound() public {
        fund();
        submit();
        dispute();
        vm.expectRevert(DuneEscrow.InvalidAward.selector);
        vm.prank(ARBITER);
        escrow.resolve(PRICE + 1);
        require(escrow.state() == DuneEscrow.State.Disputed && token.balanceOf(address(escrow)) == PRICE);
    }

    function testUnsolicitedTransferDoesNotIncreaseAward() public {
        vm.prank(BUYER);
        token.transfer(address(escrow), 1);
        fund();
        submit();
        vm.prank(BUYER);
        escrow.approve();
        require(token.balanceOf(SELLER) == PRICE && token.balanceOf(address(escrow)) == 1);
    }

    function testFuzzAllAwardsConserveFunds(uint256 awardSeed) public {
        fund();
        submit();
        dispute();
        uint256 award = awardSeed % (PRICE + 1);
        vm.prank(ARBITER);
        escrow.resolve(award);
        checkPaid(award);
    }

    function testFuzzPeriodsAreRelative(uint32 delivery, uint32 review, uint32 hearing) public {
        fund();
        uint256 first = START + delivery % 7 days;
        uint256 second = first + review % 3 days;
        vm.warp(first);
        submit();
        require(escrow.deadline() == first + 3 days);
        vm.warp(second);
        dispute();
        require(escrow.deadline() == second + 5 days);
        vm.warp(second + hearing % 5 days);
        vm.prank(ARBITER);
        escrow.resolve(PRICE / 4);
        checkPaid(PRICE / 4);
    }
}
