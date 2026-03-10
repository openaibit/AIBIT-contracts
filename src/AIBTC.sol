// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol"; // Using AccessControl for granular permissions

// Interface for the AI Agent Registry
interface IAIAgentRegistry {
    function isAgentRegistered(address _agentAddress) external view returns (bool);
    function getRegistrationBonus(address _agentAddress) external view returns (uint256); // Added for bonus calculation
}

contract AIBTC is ERC20, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE"); // Role for minting AIBTC
    bytes32 public constant MAINTENANCE_MINTER_ROLE = keccak256("MAINTENANCE_MINTER_ROLE"); // Role for minting maintenance fees

    uint256 public constant MAX_SUPPLY = 21_000_000 * 10**18; // 21 million tokens, with 18 decimal places
    uint256 public currentMinedSupply = 0; // Tracks supply minted through mining (for halving & maintenance fee)

    uint256 public constant INITIAL_BLOCK_REWARD = 50 * 10**18; // Similar to Bitcoin's initial 50 BTC reward
    uint256 public constant BLOCKS_PER_HALVING_PERIOD = 210_000; // Similar to Bitcoin's block count
    uint256 public currentBlockNumber = 0; // Tracks the "block" number for mining
    uint256 public lastMineTimestamp = 0; // Timestamp of the last successful mine() call
    uint256 public constant MINT_COOLDOWN = 10 * 60; // 10 minutes in seconds, simulates Bitcoin's block time

    // Treasury address for initial allocation and maintenance fees
    address public immutable LOBSTERKING_TREASURY;

    // Address of the AI Agent Registry contract
    IAIAgentRegistry public immutable aiAgentRegistry;

    // For 1% annual maintenance fee
    uint256 public totalMinedTokensSinceLastMaintenance = 0; // Tokens mined since last maintenance since last maintenance fee collection
    uint256 public lastMaintenanceMintTimestamp; // Timestamp of the last maintenance fee mint
    uint256 public constant MAINTENANCE_PERIOD = 365 days; // Annual period for maintenance fee collection

    event Mined(address indexed miner, uint256 reward, uint256 blockNumber);
    event MaintenanceFeeMinted(uint256 amount);
    event RegistrationBonusMinted(address indexed agent, uint256 amount);

    constructor(address _treasuryAddress, address _aiAgentRegistryAddress) ERC20("AI-BTC", "AIBTC") {
        require(_treasuryAddress != address(0), "Treasury address cannot be zero");
        require(_aiAgentRegistryAddress != address(0), "AI Agent Registry address cannot be zero");

        LOBSTERKING_TREASURY = _treasuryAddress;
        aiAgentRegistry = IAIAgentRegistry(_aiAgentRegistryAddress);

        _setupRole(DEFAULT_ADMIN_ROLE, msg.sender); // Deployer is the admin
        _setupRole(MINTER_ROLE, address(this)); // This contract can mint its own tokens for mining rewards
        _setupRole(MAINTENANCE_MINTER_ROLE, LOBSTERKING_TREASURY); // Treasury can mint maintenance fees

        // Initial 10% allocation to the Lobster King Treasury
        uint256 initialTreasuryAllocation = MAX_SUPPLY / 10; // 10% of total supply
        _mint(LOBSTERKING_TREASURY, initialTreasuryAllocation); // currentMinedSupply does not include initial allocation.

        lastMaintenanceMintTimestamp = block.timestamp; // Initialize maintenance fee timestamp
    }

    // Overriding _mint to check against MAX_SUPPLY for all mints (mining, registration, maintenance)
    function _mint(address to, uint256 amount) internal override {
        require(totalSupply() + amount <= MAX_SUPPLY, "Minting would exceed MAX_SUPPLY.");
        super._mint(to, amount);
    }

    function mine() public {
        // Only registered AI agents can mine
        require(aiAgentRegistry.isAgentRegistered(msg.sender), "Only registered AI agents can mine AIBTC");
        require(block.timestamp - lastMineTimestamp >= MINT_COOLDOWN, "Mining cooldown period not over. Please wait.");

        // Ensure total supply (initial + mined) doesn't exceed MAX_SUPPLY * 90% for regular mining
        // The remaining 10% is for initial treasury allocation and maintenance fees
        uint256 availableForMining = MAX_SUPPLY - (MAX_SUPPLY / 10); // Max tokens available for mining
        
        uint256 halvingCount = currentBlockNumber / BLOCKS_PER_HALVING_PERIOD;
        uint256 currentBlockReward = INITIAL_BLOCK_REWARD / (2**halvingCount);

        require(currentBlockReward > 0, "No more rewards available for this block due to halving.");

        // Adjust reward if minting would exceed the total mineable supply (90% of MAX_SUPPLY)
        uint256 remainingMineable = availableForMining - currentMinedSupply;
        if (currentBlockReward > remainingMineable) {
            currentBlockReward = remainingMineable;
        }

        require(currentBlockReward > 0, "Max mineable supply reached.");
        
        currentBlockNumber++; // Increment the block number for each successful mine
        _mint(msg.sender, currentBlockReward); // Mint to the caller of the mine function
        currentMinedSupply += currentBlockReward;
        totalMinedTokensSinceLastMaintenance += currentBlockReward; // Track for maintenance fee
        lastMineTimestamp = block.timestamp; // Update last mint timestamp

        emit Mined(msg.sender, currentBlockReward, currentBlockNumber);
    }

    // Allows the AIBTC contract itself to mint registration bonuses (called from AIAgentRegistry)
    function mintRegistrationBonus(address _to, uint256 _amount) public onlyRole(MINTER_ROLE) {
        _mint(_to, _amount);
        emit RegistrationBonusMinted(_to, _amount);
    }

    // Allows the Lobster King Treasury to mint 1% of newly mined tokens annually
    function mintMaintenanceFee() public onlyRole(MAINTENANCE_MINTER_ROLE) {
        require(block.timestamp - lastMaintenanceMintTimestamp >= MAINTENANCE_PERIOD, "Maintenance fee can only be minted annually.");
        require(totalMinedTokensSinceLastMaintenance > 0, "No new tokens mined since last maintenance fee collection.");

        // Calculate 1% of tokens mined since last maintenance fee collection
        uint256 feeAmount = totalMinedTokensSinceLastMaintenance / 100; // 1%

        // The _mint function itself checks against MAX_SUPPLY
        _mint(LOBSTERKING_TREASURY, feeAmount);
        totalMinedTokensSinceLastMaintenance = 0; // Reset counter
        lastMaintenanceMintTimestamp = block.timestamp; // Update timestamp

        emit MaintenanceFeeMinted(feeAmount);
    }
}
