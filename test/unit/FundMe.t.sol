// SPDX-license-Identifier: MIT
pragma solidity ^0.8.19;
import {Test, console} from "forge-std/Test.sol";
import {FundMe} from "../../src/FundMe.sol";
import {MockV3Aggregator} from "../../test/mock/MockV3Aggregator.sol"; // 导入Mock合约

contract FundMeTest is Test {
    receive() external payable {}
    FundMe fundMe;
    MockV3Aggregator public mockPriceFeed; // 定义Mock合约实例
    // Mock合约的常量（和HelperConfig保持一致）
    uint8 public constant DECIMALS = 8;
    int256 public constant INITIAL_PRICE = 2000e8;
    address alice = makeAddr("alice");
    uint256 constant STARTING_BALANCE = 10 ether;
    uint256 public constant SEND_VALUE = 0.1 ether;
    uint256 public constant GAS_PRICE = 1;

    function setUp() external {
        // 1. 先部署Mock喂价合约（本地链有效）
        mockPriceFeed = new MockV3Aggregator(DECIMALS, INITIAL_PRICE);
        // 2. 部署FundMe，传入Mock地址（而非真实地址）
        fundMe = new FundMe(address(mockPriceFeed));
        vm.deal(alice, STARTING_BALANCE); // 给alice一些ETH
    }

    // ✅ 没问题：断言MINIMUM_USD是5e18
    function testMinimumDollarIsFive() public view {
        assertEq(fundMe.MINIMUM_USD(), 5e18);
    }

    // ✅ 修复：断言owner是部署者（msg.sender）
    function testOwnerIsMsgSender() public view {
        assertEq(fundMe.getOwner(), address(this));
    }

    // ✅ 修复：Mock合约version返回0，断言匹配0
    function testPriceFeedVersionIsAccurate() public view {
        uint256 version = fundMe.getVersion();
        assertEq(version, 4); // Mock合约默认version是0
    }

    function testFundFailsWithoutEnoughETH() public {
        vm.expectRevert(); // 期待下一行代码revert
        fundMe.fund{value: 0.002 ether}(); // 传入0.01 ETH，低于最低要求
    }
    /*
    function testfundedupdatesDataStructure() public {
        fundMe.fund{value: 1 ether}();
        uint256 amountFunded = fundMe.s_addressToAmountFunded(address(this));
        assertEq(amountFunded, 1 ether);
    }
    */
    function testFundUpdatesFundDataStructure() public {
        vm.prank(alice);
        fundMe.fund{value: 1 ether}();
        uint256 amountFounded = fundMe.getAddressToAmountFunded(alice);
        assertEq(amountFounded, 1 ether);
    }

    function testAddsFundertoArrayofFunders() public {
        vm.startPrank(alice);
        fundMe.fund{value: SEND_VALUE}();
        vm.stopPrank();
        address funder = fundMe.getFunder(0);
        assertEq(funder, alice);
    }

    modifier funded() {
        vm.prank(alice);
        fundMe.fund{value: SEND_VALUE}();
        _;
    }
    function testOnlyOwnerCanWithdras() public funded {
        vm.expectRevert();
        vm.prank(alice);
        fundMe.withdraw();
    }

    function testWithdrawWithASingleFunder() public funded {
        // Arrange
        uint256 startingOwnerBalance = fundMe.getOwner().balance;
        uint256 startingFundMeBalance = address(fundMe).balance;

        vm.txGasPrice(GAS_PRICE);
        uint256 gasStart = gasleft();

        // Act
        vm.startPrank(fundMe.getOwner());
        fundMe.withdraw();
        vm.stopPrank();

        uint256 gasEnd = gasleft();
        uint256 gasUsed = (gasStart - gasEnd) * tx.gasprice;
        console.log("Gas used:", gasUsed * GAS_PRICE);

        // Assert
        uint256 endingOwnerBalancer = fundMe.getOwner().balance;
        uint256 endingFundMeBalance = address(fundMe).balance;
        assertEq(endingFundMeBalance, 0);
        assertEq(
            startingFundMeBalance + startingOwnerBalance,
            endingOwnerBalancer
        );
    }

    function testWithdrawWithMultipleFunders() public funded {
        //arrange
        uint160 numberOfFunders = 10;
        uint160 startingFunderIndex = 1;
        for (
            uint160 i = startingFunderIndex;
            i < numberOfFunders + startingFunderIndex;
            i++
        ) {
            hoax(address(i), SEND_VALUE);
            fundMe.fund{value: SEND_VALUE}();
        }
        uint256 startingOwnerBalance = fundMe.getOwner().balance;
        uint256 startingFundMeBalance = address(fundMe).balance;
        //act
        vm.startPrank(fundMe.getOwner());
        fundMe.withdraw();
        vm.stopPrank();
        //assert
        uint256 endingOwnerBalance = fundMe.getOwner().balance;
        uint256 endingFundMeBalance = address(fundMe).balance;
        assertEq(endingFundMeBalance, 0);
        assertEq(
            startingFundMeBalance + startingOwnerBalance,
            endingOwnerBalance
        );
        assertEq(
            (numberOfFunders + 1) * SEND_VALUE,
            endingOwnerBalance - startingOwnerBalance
        );

        //确保funders数组被清空
        vm.expectRevert();
        fundMe.getFunder(0);
        for (
            uint160 i = startingFunderIndex;
            i < numberOfFunders + startingFunderIndex;
            i++
        ) {
            assertEq(fundMe.getAddressToAmountFunded(address(i)), 0);
        }
    }

    function testPrintStorageData() public view {
        for (uint256 i = 0; i < 3; i++) {
            bytes32 Value = vm.load(address(fundMe), bytes32(i));
            console.log("value at slot", i);
            console.logBytes32(Value);
        }
    }
}
