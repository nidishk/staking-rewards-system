# Staking Rewards System

A Synthetix-style staking rewards implementation with continuous reward distribution.

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                   STAKING REWARDS                                │
├─────────────────────────────────────────────────────────────────┤
│ - Stake tokens to earn rewards                                  │
│ - Continuous reward streaming                                   │
│ - Pro-rata distribution based on stake                          │
│ - Flexible stake/unstake anytime                                │
└─────────────────────────────────────────────────────────────────┘
```

## ✨ Features

- **Continuous Rewards**: Rewards stream continuously per second
- **Flexible Staking**: Stake/unstake anytime
- **Fair Distribution**: Pro-rata based on stake
- **Compounding**: Claim and restake rewards
- **Recovery**: Rescue accidentally sent tokens

## 🚀 Quick Start

```bash
git clone https://github.com/nidishk/staking-rewards-system.git
cd staking-rewards-system
forge build
forge test -vvv
```

## 🔧 Usage

### Stake Tokens

```solidity
// Approve staking contract
stakingToken.approve(stakingRewards, amount);

// Stake
stakingRewards.stake(amount);
```

### Claim Rewards

```solidity
// Check pending rewards
uint256 pending = stakingRewards.earned(myAddress);

// Claim
stakingRewards.getReward();
```

### Exit

```solidity
// Unstake all and claim rewards
stakingRewards.exit();
```

### Notify Rewards (Admin)

```solidity
// Transfer rewards to contract
rewardsToken.transfer(stakingRewards, rewardAmount);

// Notify to start distribution
stakingRewards.notifyRewardAmount(rewardAmount);
```

## 📊 Reward Math

**Reward Per Token**:
```
rewardPerToken = rewardPerTokenStored + 
    (rewardRate * (now - lastUpdate) * 1e18) / totalStaked
```

**User Earnings**:
```
earned = (balance * (rewardPerToken - userPaid)) / 1e18 + rewards
```

## ⚙️ Configuration

| Parameter | Default | Description |
|-----------|---------|-------------|
| `duration` | 7 days | Reward distribution period |

## 📄 License

MIT
