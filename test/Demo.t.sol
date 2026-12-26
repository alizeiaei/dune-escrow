// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Base} from "./Base.sol";

/// @dev Each row consumed by the offline UI comes from a real Foundry execution.
contract DemoTest is Base {
    event log_string(string row);

    function record(string memory key) internal {
        string memory accounting = string.concat(
            vm.toString(token.balanceOf(address(escrow))),
            "|",
            vm.toString(escrow.paidToSeller()),
            "|",
            vm.toString(escrow.returnedToBuyer())
        );
        emit log_string(string.concat(
                "DEMO|",
                key,
                "|",
                vm.toString(uint256(escrow.state())),
                "|",
                accounting,
                "|",
                vm.toString(escrow.deadline()),
                "|",
                vm.toString(block.timestamp),
                "|",
                vm.toString(escrow.deliveryHash())
            ));
    }

    function expire(string memory key, uint256 expected) internal {
        uint256 id = vm.snapshotState();
        vm.warp(escrow.deadline());
        escrow.settleExpired();
        checkPaid(expected);
        record(key);
        require(vm.revertToState(id));
    }

    function testDemoPaths() public {
        record("ready");
        fund();
        record("funded");
        expire("late", 0);
        uint256 id = vm.snapshotState();
        vm.warp(START + 1 days);
        vm.prank(SELLER);
        escrow.refund();
        checkPaid(0);
        record("refund");
        require(vm.revertToState(id));
        vm.warp(START + 2 days);
        submit();
        record("submitted");
        expire("silent", PRICE);
        vm.warp(START + 3 days);
        id = vm.snapshotState();
        vm.prank(BUYER);
        escrow.approve();
        checkPaid(PRICE);
        record("approved");
        require(vm.revertToState(id));
        dispute();
        record("disputed");
        expire("split", PRICE / 2);
        vm.warp(START + 4 days);
        for (uint256 i = 0; i <= 100; i += 5) {
            id = vm.snapshotState();
            vm.prank(ARBITER);
            escrow.resolve(PRICE * i / 100);
            checkPaid(PRICE * i / 100);
            record(string.concat("award", vm.toString(i)));
            require(vm.revertToState(id));
        }
    }
}
