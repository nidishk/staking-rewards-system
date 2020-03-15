// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title StakingRewards
 * @notice Synthetix-style staking rewards with continuous distribution
 * @dev Implements efficient reward distribution for stakers
 * 
 * Features:
 * - Continuous reward streaming
 * - Flexible stake/unstake
 * - Reward notification system
 * - Recovery for accidentally sent tokens
 */
interface IERC20 {
    function totalSupply() external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

contract StakingRewards {
    // ============ State Variables ============

    IERC20 public immutable stakingToken;
    IERC20 public immutable rewardsToken;

    address public owner;
    address public rewardsDistribution;

    uint256 public duration = 7 days;
    uint256 public finishAt;
    uint256 public updatedAt;
    uint256 public rewardRate;
    uint256 public rewardPerTokenStored;

    mapping(address => uint256) public userRewardPerTokenPaid;
    mapping(address => uint256) public rewards;

    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;

    // ============ Events ============

    event Staked(address indexed user, uint256 amount);
    event Unstaked(address indexed user, uint256 amount);
    event RewardPaid(address indexed user, uint256 reward);
    event RewardsDurationUpdated(uint256 newDuration);
    event RewardAdded(uint256 reward);
    event Recovered(address token, uint256 amount);

    // ============ Errors ============

    error NotAuthorized();
    error ZeroAmount();
    error RewardPeriodNotFinished();
    error RewardTooHigh();

    // ============ Modifiers ============

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotAuthorized();
        _;
    }

    modifier onlyRewardsDistribution() {
        if (msg.sender != rewardsDistribution) revert NotAuthorized();
        _;
    }

    modifier updateReward(address account) {
        rewardPerTokenStored = rewardPerToken();
        updatedAt = lastTimeRewardApplicable();

        if (account != address(0)) {
            rewards[account] = earned(account);
            userRewardPerTokenPaid[account] = rewardPerTokenStored;
        }
        _;
    }

    // ============ Constructor ============

    constructor(address _stakingToken, address _rewardsToken) {
        stakingToken = IERC20(_stakingToken);
        rewardsToken = IERC20(_rewardsToken);
        owner = msg.sender;
        rewardsDistribution = msg.sender;
    }

    // ============ Staking Functions ============

    /**
     * @notice Stakes tokens
     */
    function stake(uint256 amount) external updateReward(msg.sender) {
        if (amount == 0) revert ZeroAmount();

        stakingToken.transferFrom(msg.sender, address(this), amount);
        balanceOf[msg.sender] += amount;
        totalSupply += amount;

        emit Staked(msg.sender, amount);
    }

    /**
     * @notice Unstakes tokens
     */
    function unstake(uint256 amount) external updateReward(msg.sender) {
        if (amount == 0) revert ZeroAmount();

        balanceOf[msg.sender] -= amount;
        totalSupply -= amount;
        stakingToken.transfer(msg.sender, amount);

        emit Unstaked(msg.sender, amount);
    }

    /**
     * @notice Claims pending rewards
     */
    function getReward() external updateReward(msg.sender) {
        uint256 reward = rewards[msg.sender];
        if (reward > 0) {
            rewards[msg.sender] = 0;
            rewardsToken.transfer(msg.sender, reward);
            emit RewardPaid(msg.sender, reward);
        }
    }

    /**
     * @notice Exits: unstakes all and claims rewards
     */
    function exit() external {
        uint256 amount = balanceOf[msg.sender];
        if (amount > 0) {
            // First update rewards
            rewardPerTokenStored = rewardPerToken();
            updatedAt = lastTimeRewardApplicable();
            rewards[msg.sender] = earned(msg.sender);
            userRewardPerTokenPaid[msg.sender] = rewardPerTokenStored;

            // Unstake
            balanceOf[msg.sender] = 0;
            totalSupply -= amount;
            stakingToken.transfer(msg.sender, amount);
            emit Unstaked(msg.sender, amount);
        }

        // Claim rewards
        uint256 reward = rewards[msg.sender];
        if (reward > 0) {
            rewards[msg.sender] = 0;
            rewardsToken.transfer(msg.sender, reward);
            emit RewardPaid(msg.sender, reward);
        }
    }

    // ============ View Functions ============

    function lastTimeRewardApplicable() public view returns (uint256) {
        return _min(finishAt, block.timestamp);
    }

    function rewardPerToken() public view returns (uint256) {
        if (totalSupply == 0) {
            return rewardPerTokenStored;
        }

        return rewardPerTokenStored + 
            (rewardRate * (lastTimeRewardApplicable() - updatedAt) * 1e18) / totalSupply;
    }

    function earned(address account) public view returns (uint256) {
        return (balanceOf[account] * 
            (rewardPerToken() - userRewardPerTokenPaid[account])) / 1e18 
            + rewards[account];
    }

    function getRewardForDuration() external view returns (uint256) {
        return rewardRate * duration;
    }

    // ============ Admin Functions ============

    /**
     * @notice Notifies contract of new rewards
     */
    function notifyRewardAmount(uint256 reward) 
        external 
        onlyRewardsDistribution 
        updateReward(address(0)) 
    {
        if (block.timestamp >= finishAt) {
            rewardRate = reward / duration;
        } else {
            uint256 remaining = (finishAt - block.timestamp) * rewardRate;
            rewardRate = (reward + remaining) / duration;
        }

        // Ensure reward rate is not too high
        uint256 balance = rewardsToken.balanceOf(address(this));
        if (rewardRate > balance / duration) revert RewardTooHigh();

        finishAt = block.timestamp + duration;
        updatedAt = block.timestamp;

        emit RewardAdded(reward);
    }

    function setRewardsDuration(uint256 _duration) external onlyOwner {
        if (block.timestamp < finishAt) revert RewardPeriodNotFinished();
        duration = _duration;
        emit RewardsDurationUpdated(_duration);
    }

    function setRewardsDistribution(address _rewardsDistribution) external onlyOwner {
        rewardsDistribution = _rewardsDistribution;
    }

    /**
     * @notice Recovers accidentally sent tokens
     */
    function recoverERC20(address tokenAddress, uint256 tokenAmount) external onlyOwner {
        require(tokenAddress != address(stakingToken), "Cannot withdraw staking token");
        IERC20(tokenAddress).transfer(owner, tokenAmount);
        emit Recovered(tokenAddress, tokenAmount);
    }

    // ============ Internal ============

    function _min(uint256 x, uint256 y) internal pure returns (uint256) {
        return x <= y ? x : y;
    }
}
