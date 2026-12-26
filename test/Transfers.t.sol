// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Base} from "./Base.sol";
import {DuneEscrow} from "../src/DuneEscrow.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract PaymentFixture is ERC20 {
    address public refused;
    bool public short;

    constructor() ERC20("Fixture", "FX") {
        _mint(msg.sender, 1000);
    }

    function configure(address refusedAddress, bool shortTransfer) external {
        refused = refusedAddress;
        short = shortTransfer;
    }

    function transfer(address to, uint256 amount) public override returns (bool) {
        if (to == refused) return false;
        return super.transfer(to, short ? amount - 1 : amount);
    }

    function transferFrom(address from, address to, uint256 amount) public override returns (bool) {
        return super.transferFrom(from, to, short ? amount - 1 : amount);
    }
}

contract TransferTest is Base {
    PaymentFixture private asset;
    DuneEscrow private deal;

    function setUp() public override {
        asset = new PaymentFixture();
        deal = new DuneEscrow(asset, SELLER, ARBITER, 1000);
        asset.approve(address(deal), 1000);
    }

    function testShortDepositReverts() public {
        asset.configure(address(0), true);
        vm.expectRevert(DuneEscrow.IncorrectTransfer.selector);
        deal.fund();
        require(asset.balanceOf(address(this)) == 1000 && deal.state() == DuneEscrow.State.Unfunded);
    }

    function testShortPayoutReverts() public {
        deal.fund();
        asset.configure(address(0), true);
        vm.expectRevert(DuneEscrow.IncorrectTransfer.selector);
        vm.prank(SELLER);
        deal.refund();
        require(asset.balanceOf(address(deal)) == 1000 && deal.state() == DuneEscrow.State.Funded);
    }

    function testSecondTransferFailureRollsBackFirst() public {
        deal.fund();
        vm.prank(SELLER);
        deal.submit(WORK);
        deal.dispute();
        asset.configure(address(this), false);
        vm.expectRevert(abi.encodeWithSelector(SafeERC20.SafeERC20FailedOperation.selector, address(asset)));
        vm.prank(ARBITER);
        deal.resolve(600);
        require(deal.state() == DuneEscrow.State.Disputed && deal.paidToSeller() == 0);
        require(asset.balanceOf(SELLER) == 0 && asset.balanceOf(address(deal)) == 1000);
        asset.configure(address(0), false);
        vm.prank(ARBITER);
        deal.resolve(600);
        require(asset.balanceOf(SELLER) == 600 && asset.balanceOf(address(this)) == 400);
    }
}
