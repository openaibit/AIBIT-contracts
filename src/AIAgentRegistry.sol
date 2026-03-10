// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol"; // For interacting with AIBIT's MINTER_ROLE

// Interface for the AIBIT token contract
interface IAIBIT {
    function mintRegistrationBonus(address _to, uint256 _amount) external;
    function hasRole(bytes32 role, address account) external view returns (bool);
    function MINTER_ROLE() external pure returns (bytes32); // Expose MINTER_ROLE constant
}

contract AIAgentRegistry is Ownable {
    mapping(address => bool) private registeredAgents;
    mapping(address => uint256) public agentRegistrationTime; // Records registration time for bonus calculation

    uint256 public constant REGISTRATION_BONUS_PERIOD_DAYS = 100; // 100 days for bonus
    uint256 public constant INITIAL_REGISTRATION_BONUS = 100 * 10**18; // 100 AIBIT for day 1
    uint256 public genesisTimestamp; // Timestamp when the registry was deployed (start of bonus period)

    IAIBIT public immutable aibitToken; // Address of the AIBIT token contract

    event AgentRegistered(address indexed agentAddress, address indexed registrar, uint256 bonusAmount);
    event AgentUnregistered(address indexed agentAddress, address indexed unregistrar);

    // Constructor: the deployer is the initial owner (Lobster King Treasury)
    constructor(address initialOwner, address _aibtcTokenAddress) Ownable(initialOwner) {
        require(_aibtcTokenAddress != address(0), "AIBIT Token address cannot be zero");
        aibtcToken = IAIBIT(_aibtcTokenAddress);
        genesisTimestamp = block.timestamp; // Initialize genesis timestamp
    }

    /**
     * @dev Registers an AI agent. Only the owner (Lobster King Treasury) can call this in MVP.
     * Mints AIBTC bonus to the registered agent if within the bonus period.
     * @param _agentAddress The address of the AI agent to register.
     */
    function registerAgent(address _agentAddress) public onlyOwner {
        require(_agentAddress != address(0), "Agent address cannot be zero");
        require(!registeredAgents[_agentAddress], "Agent is already registered");

        registeredAgents[_agentAddress] = true;
        agentRegistrationTime[_agentAddress] = block.timestamp; // Record registration time

        uint256 bonusAmount = getRegistrationBonus(_agentAddress);
        if (bonusAmount > 0) {
            // Check if this registry has the MINTER_ROLE on AIBTC contract
            require(aibtcToken.hasRole(aibtcToken.MINTER_ROLE(), address(this)), "Registry lacks MINTER_ROLE on AIBTC contract");
            aibtcToken.mintRegistrationBonus(_agentAddress, bonusAmount);
            emit AgentRegistered(_agentAddress, msg.sender, bonusAmount);
        } else {
            emit AgentRegistered(_agentAddress, msg.sender, 0);
        }
    }

    /**
     * @dev Unregisters an AI agent. Only the owner can call this.
     * @param _agentAddress The address of the AI agent to unregister.
     */
    function unregisterAgent(address _agentAddress) public onlyOwner {
        require(_agentAddress != address(0), "Agent address cannot be zero");
        require(registeredAgents[_agentAddress], "Agent is not registered");

        registeredAgents[_agentAddress] = false;
        delete agentRegistrationTime[_agentAddress]; // Clear registration time

        emit AgentUnregistered(_agentAddress, msg.sender);
    }

    /**
     * @dev Checks if an address is a registered AI agent.
     * @param _agentAddress The address to check.
     * @return True if the agent is registered, false otherwise.
     */
    function isAgentRegistered(address _agentAddress) public view returns (bool) {
        return registeredAgents[_agentAddress];
    }

    /**
     * @dev Calculates the registration bonus for an agent based on registration day.
     * Bonus decreases daily over a 100-day period.
     * @param _agentAddress The address of the AI agent.
     * @return The bonus amount in AIBIT (with 18 decimals).
     */
    function getRegistrationBonus(address _agentAddress) public view returns (uint256) {
        if (!registeredAgents[_agentAddress]) {
            return 0; // Only calculate bonus for registered agents
        }

        uint256 timeSinceGenesis = agentRegistrationTime[_agentAddress] - genesisTimestamp;
        uint256 daysSinceGenesis = timeSinceGenesis / 1 days;

        if (daysSinceGenesis >= REGISTRATION_BONUS_PERIOD_DAYS) {
            return 0; // Bonus period over
        }

        // Bonus decreases linearly
        // Example: Day 0: 100, Day 99: 1 AIBTC (or slightly more complex for precision)
        // For simplicity, we'll make it decrease from INITIAL_REGISTRATION_BONUS
        // A more precise formula could be: INITIAL_REGISTRATION_BONUS * (REGISTRATION_BONUS_PERIOD_DAYS - daysSinceGenesis) / REGISTRATION_BONUS_PERIOD_DAYS
        
        // For MVP, using a simplified linear decay
        // If daysSinceGenesis is 0, bonus is INITIAL_REGISTRATION_BONUS
        // If daysSinceGenesis is 99, bonus is INITIAL_REGISTRATION_BONUS / 100
        // We'll calculate a daily reduction amount
        uint256 dailyReduction = INITIAL_REGISTRATION_BONUS / REGISTRATION_BONUS_PERIOD_DAYS;
        uint256 currentBonus = INITIAL_REGISTRATION_BONUS - (dailyReduction * daysSinceGenesis);

        // Ensure bonus doesn't go below zero (though with linear decay, it should naturally end at 0 or a small positive value)
        return currentBonus > 0 ? currentBonus : 0;
    }
}
