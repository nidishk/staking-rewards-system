// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import "../src/staking/StakingRewards.sol";

contract TestToken {
    string public name;
    string public symbol;
    uint8 public decimals = 18;
    uint256 public totalSupply;
    
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    constructor(string memory _name, string memory _symbol) {
        name = _name;
        symbol = _symbol;
    }

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
        totalSupply += amount;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        if (allowance[from][msg.sender] != type(uint256).max) {
            allowance[from][msg.sender] -= amount;
        }
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        return true;
    }
}

contract StakingRewardsTest is Test {
    StakingRewards public staking;
    TestToken public stakingToken;
    TestToken public rewardToken;

    address public user1 = address(0x1);
    address public user2 = address(0x2);

    function setUp() public {
        stakingToken = new TestToken("Stake", "STK");
        rewardToken = new TestToken("Reward", "RWD");
        
        staking = new StakingRewards(address(stakingToken), address(rewardToken));
        
        stakingToken.mint(user1, 1000e18);
        stakingToken.mint(user2, 500e18);
        rewardToken.mint(address(staking), 10000e18);
        
        vm.prank(user1);
        stakingToken.approve(address(staking), type(uint256).max);
        vm.prank(user2);
        stakingToken.approve(address(staking), type(uint256).max);
    }

    function test_Stake() public {
        vm.prank(user1);
        staking.stake(100e18);
        
        assertEq(staking.balanceOf(user1), 100e18);
        assertEq(stakingToken.balanceOf(address(staking)), 100e18);
    }

    function test_Withdraw() public {
        vm.startPrank(user1);
        staking.stake(100e18);
        staking.unstake(50e18);
        vm.stopPrank();
        
        assertEq(staking.balanceOf(user1), 50e18);
    }

    function test_EarnRewards() public {
        staking.notifyRewardAmount(1000e18);
        
        vm.prank(user1);
        staking.stake(100e18);
        
        vm.warp(block.timestamp + 1 days);
        
        uint256 earned = staking.earned(user1);
        assertGt(earned, 0);
    }

    function test_ClaimRewards() public {
        staking.notifyRewardAmount(1000e18);
        
        vm.prank(user1);
        staking.stake(100e18);
        
        vm.warp(block.timestamp + 1 days);
        
        vm.prank(user1);
        staking.getReward();
        
        assertGt(rewardToken.balanceOf(user1), 0);
    }

    function test_MultipleStakers() public {
        staking.notifyRewardAmount(1000e18);
        
        vm.prank(user1);
        staking.stake(100e18);
        
        vm.prank(user2);
        staking.stake(100e18);
        
        vm.warp(block.timestamp + 1 days);
        
        assertGt(staking.earned(user1), 0);
        assertGt(staking.earned(user2), 0);
    }
}
