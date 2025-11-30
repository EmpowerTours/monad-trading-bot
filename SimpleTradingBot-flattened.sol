// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// src/SimpleTradingBot.sol

/**
 * @title SimpleTradingBot
 * @dev Demo trading bot for Monad Testnet - Simulates trading without external DEX
 * @notice This is a demonstration contract showing automated trading logic
 */

interface IERC20 {
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

contract SimpleTradingBot {
    // ============================================================
    // STATE VARIABLES
    // ============================================================

    address public owner;
    address public tokenA; // e.g., WMON
    address public tokenB; // e.g., TOURS

    // Simulated price (in production, this would come from oracle or DEX)
    uint256 public currentPrice; // Price in basis points (10000 = 1.0)

    // Strategy parameters
    uint256 public buyThreshold;  // Buy when price drops below this (e.g., 9500 = 0.95)
    uint256 public sellThreshold; // Sell when price rises above this (e.g., 10500 = 1.05)
    uint256 public basePrice;     // Reference price

    bool public isActive;
    bool public isHolding; // true = holding tokenA, false = holding tokenB

    // Statistics
    uint256 public totalTrades;
    uint256 public totalProfit; // Simulated profit in tokenB

    // ============================================================
    // EVENTS
    // ============================================================

    event TradeExecuted(
        bool indexed isBuy,
        uint256 price,
        uint256 timestamp,
        uint256 tradeNumber
    );

    event PriceUpdated(uint256 oldPrice, uint256 newPrice);
    event StrategyUpdated(uint256 buyThreshold, uint256 sellThreshold);
    event TradingStatusChanged(bool isActive);

    // ============================================================
    // MODIFIERS
    // ============================================================

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    modifier whenActive() {
        require(isActive, "Trading not active");
        _;
    }

    // ============================================================
    // CONSTRUCTOR
    // ============================================================

    constructor(
        address _tokenA,
        address _tokenB,
        uint256 _initialPrice,
        uint256 _buyThreshold,
        uint256 _sellThreshold
    ) {
        owner = msg.sender;
        tokenA = _tokenA;
        tokenB = _tokenB;
        currentPrice = _initialPrice;
        basePrice = _initialPrice;
        buyThreshold = _buyThreshold;
        sellThreshold = _sellThreshold;
        isActive = true;
        isHolding = false;
    }

    // ============================================================
    // VIEW FUNCTIONS
    // ============================================================

    function shouldBuy() public view returns (bool) {
        if (isHolding) return false;
        uint256 targetPrice = (basePrice * buyThreshold) / 10000;
        return currentPrice <= targetPrice;
    }

    function shouldSell() public view returns (bool) {
        if (!isHolding) return false;
        uint256 targetPrice = (basePrice * sellThreshold) / 10000;
        return currentPrice >= targetPrice;
    }

    function getStats() external view returns (
        uint256 _totalTrades,
        uint256 _totalProfit,
        uint256 _currentPrice,
        uint256 _basePrice,
        bool _isHolding,
        bool _isActive
    ) {
        return (
            totalTrades,
            totalProfit,
            currentPrice,
            basePrice,
            isHolding,
            isActive
        );
    }

    function getBalances() external view returns (
        uint256 tokenABalance,
        uint256 tokenBBalance
    ) {
        tokenABalance = IERC20(tokenA).balanceOf(address(this));
        tokenBBalance = IERC20(tokenB).balanceOf(address(this));
    }

    // ============================================================
    // TRADING FUNCTIONS
    // ============================================================

    /**
     * @dev Execute trade based on current conditions
     * @notice Simulates trading without actual swaps for demo purposes
     */
    function executeTrade() external whenActive returns (bool) {
        if (shouldBuy()) {
            return _executeBuy();
        } else if (shouldSell()) {
            return _executeSell();
        } else {
            revert("No trading signal");
        }
    }

    function _executeBuy() internal returns (bool) {
        totalTrades++;
        isHolding = true;
        basePrice = currentPrice;

        emit TradeExecuted(true, currentPrice, block.timestamp, totalTrades);
        return true;
    }

    function _executeSell() internal returns (bool) {
        totalTrades++;

        // Calculate simulated profit
        if (currentPrice > basePrice) {
            totalProfit += ((currentPrice - basePrice) * 1000) / basePrice;
        }

        isHolding = false;
        basePrice = currentPrice;

        emit TradeExecuted(false, currentPrice, block.timestamp, totalTrades);
        return true;
    }

    // ============================================================
    // ADMIN FUNCTIONS
    // ============================================================

    /**
     * @dev Update simulated price (in production, this would be an oracle)
     */
    function updatePrice(uint256 newPrice) external onlyOwner {
        require(newPrice > 0, "Invalid price");
        uint256 oldPrice = currentPrice;
        currentPrice = newPrice;

        emit PriceUpdated(oldPrice, newPrice);
    }

    function updateStrategy(
        uint256 _buyThreshold,
        uint256 _sellThreshold
    ) external onlyOwner {
        require(_buyThreshold < 10000, "Buy threshold too high");
        require(_sellThreshold > 10000, "Sell threshold too low");

        buyThreshold = _buyThreshold;
        sellThreshold = _sellThreshold;

        emit StrategyUpdated(_buyThreshold, _sellThreshold);
    }

    function setActive(bool _isActive) external onlyOwner {
        isActive = _isActive;
        emit TradingStatusChanged(_isActive);
    }

    function resetBasePrice() external onlyOwner {
        basePrice = currentPrice;
    }

    /**
     * @dev Deposit tokens for actual trading (if needed)
     */
    function deposit(address token, uint256 amount) external onlyOwner {
        require(token == tokenA || token == tokenB, "Invalid token");
        IERC20(token).transferFrom(msg.sender, address(this), amount);
    }

    /**
     * @dev Withdraw tokens
     */
    function withdraw(address token, uint256 amount) external onlyOwner {
        IERC20(token).transfer(owner, amount);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Invalid address");
        owner = newOwner;
    }

    // ============================================================
    // DEMO HELPER FUNCTIONS
    // ============================================================

    /**
     * @dev Simulate price movement for demo (moves price randomly)
     */
    function simulatePriceMovement() external onlyOwner {
        // Simple pseudo-random price movement (±5%)
        uint256 randomFactor = uint256(keccak256(abi.encodePacked(block.timestamp, block.prevrandao))) % 1000;
        int256 priceChange = int256(randomFactor) - 500; // -500 to +500 basis points

        int256 newPriceInt = int256(currentPrice) + (int256(currentPrice) * priceChange / 10000);

        if (newPriceInt > 0) {
            uint256 oldPrice = currentPrice;
            currentPrice = uint256(newPriceInt);
            emit PriceUpdated(oldPrice, currentPrice);
        }
    }
}

