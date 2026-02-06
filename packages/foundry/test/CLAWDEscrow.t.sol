// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "forge-std/Test.sol";
import "../contracts/CLAWDEscrow.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract MockCLAWD is ERC20 {
    constructor() ERC20("CLAWD", "CLAWD") { _mint(msg.sender, 100e27); }
}

contract CLAWDEscrowTest is Test {
    CLAWDEscrow public escrow;
    MockCLAWD public clawd;
    address public owner = address(0xBEEF);
    address public alice = address(0xA11CE); // buyer
    address public bob = address(0xB0B);     // seller
    address constant DEAD = 0x000000000000000000000000000000000000dEaD;
    uint256 constant AMT = 100_000 * 1e18;

    function setUp() public {
        clawd = new MockCLAWD();
        escrow = new CLAWDEscrow(address(clawd), 500, owner);
        clawd.transfer(alice, 10e24);
        vm.prank(alice); clawd.approve(address(escrow), type(uint256).max);
    }

    function test_Create() public {
        vm.prank(alice);
        uint256 id = escrow.create(bob, AMT, "NFT trade");
        assertEq(id, 0);
        (address buyer, address seller, uint256 amount,,CLAWDEscrow.Status status,) = escrow.getEscrow(0);
        assertEq(buyer, alice);
        assertEq(seller, bob);
        assertEq(amount, AMT);
        assertTrue(status == CLAWDEscrow.Status.Active);
    }

    function test_Release() public {
        vm.prank(alice);
        escrow.create(bob, AMT, "trade");
        uint256 bobBefore = clawd.balanceOf(bob);
        uint256 deadBefore = clawd.balanceOf(DEAD);
        vm.prank(alice);
        escrow.release(0);
        uint256 burn = AMT * 500 / 10000;
        assertEq(clawd.balanceOf(bob), bobBefore + AMT - burn);
        assertEq(clawd.balanceOf(DEAD), deadBefore + burn);
    }

    function test_Refund() public {
        vm.prank(alice);
        escrow.create(bob, AMT, "trade");
        uint256 before = clawd.balanceOf(alice);
        vm.prank(bob);
        escrow.refund(0);
        assertEq(clawd.balanceOf(alice), before + AMT);
    }

    function test_Dispute() public {
        vm.prank(alice);
        escrow.create(bob, AMT, "trade");
        vm.prank(alice);
        escrow.dispute(0);
        (,,,,CLAWDEscrow.Status s,) = escrow.getEscrow(0);
        assertTrue(s == CLAWDEscrow.Status.Disputed);
    }

    function test_ResolveDisputeToSeller() public {
        vm.prank(alice);
        escrow.create(bob, AMT, "trade");
        vm.prank(alice);
        escrow.dispute(0);
        uint256 bobBefore = clawd.balanceOf(bob);
        vm.prank(owner);
        escrow.resolveDispute(0, true);
        assertGt(clawd.balanceOf(bob), bobBefore);
    }

    function test_ResolveDisputeToBuyer() public {
        vm.prank(alice);
        escrow.create(bob, AMT, "trade");
        vm.prank(bob);
        escrow.dispute(0);
        uint256 before = clawd.balanceOf(alice);
        vm.prank(owner);
        escrow.resolveDispute(0, false);
        assertEq(clawd.balanceOf(alice), before + AMT);
    }

    function test_RevertSelfEscrow() public {
        vm.prank(alice);
        vm.expectRevert("Invalid seller");
        escrow.create(alice, AMT, "trade");
    }

    function test_RevertUnauthorizedRelease() public {
        vm.prank(alice);
        escrow.create(bob, AMT, "trade");
        vm.prank(bob);
        vm.expectRevert("Not authorized");
        escrow.release(0);
    }
}
