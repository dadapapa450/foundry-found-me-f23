// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;
import {DeployFundMe} from "../../script/DeployFundMe.s.sol";
import {FundFundMe, WithdrawFundMe} from "../../script/Interactions.s.sol";
import {FundMe} from "../../src/FundMe.sol";
import {HelperConfig} from "../../script/HelperConfig.s.sol";
import {Test, console} from "../../lib/forge-std/src/Test.sol";

contract FundMeTestIntegration is Test {
    FundMe public fundMe;
    DeployFundMe public deployFundMe;
    HelperConfig public helperConfig;

    uint256 public constant SEND_VALUE = 0.1 ether;
    uint256 public constant STARTING_BALANCE = 10 ether;

    address alice = makeAddr("alice");

    function setUp() external {
        deployFundMe = new DeployFundMe();
        (fundMe, helperConfig) = deployFundMe.run();
        vm.deal(alice, STARTING_BALANCE);
    }

    function testUserCanFundAndWithdraw() public {
        uint256 preUserBalance = alice.balance;
        uint256 preOwnerBalance = address(fundMe.getOwner()).balance;
        //using vm.prank to simulate funding from the user address
        vm.prank(alice);
        fundMe.fund{value: SEND_VALUE}();

        WithdrawFundMe withdrawFundMe = new WithdrawFundMe();
        withdrawFundMe.withdrawFundMe(address(fundMe));

        uint256 afterUserBalance = alice.balance;
        uint256 afterOwnerBalance = address(fundMe.getOwner()).balance;

        assertEq(preUserBalance - afterUserBalance, SEND_VALUE);
        assertEq(afterOwnerBalance - preOwnerBalance, SEND_VALUE);

        assert(address(fundMe).balance == 0);
    }
}
