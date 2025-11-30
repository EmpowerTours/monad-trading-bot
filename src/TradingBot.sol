// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title TradingBot
 * @dev Simple automated trading contract for Monad Testnet
 * @notice Executes swaps on Uniswap V3 based on price thresholds
 */

interface IERC20 {
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function approve(address spender, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

interface IUniswapV3Router {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }

    function exactInputSingle(ExactInputSingleParams calldata params)
        external
        payable
        returns (uint256 amountOut);
}

interface IUniswapV3Pool {
    function slot0()
        external
        view
        returns (
            uint160 sqrtPriceX96,
            int24 tick,
            uint16 observationIndex,
            uint16 observationCardinality,
            uint16 observationCardinalityNext,
            uint8 feeProtocol,
            bool unlocked
        );
}

contract TradingBot {
    // ============================================================
    // STATE VARIABLES
    // ============================================================

    address public owner;
    address public immutable router; // Uniswap V3 Router
    address public immutable pool;   // Uniswap V3 Pool for price
    address public immutable tokenA; // Token to trade (e.g., WMON)
    address public immutable tokenB; // Base token (e.g., USDC)

    uint256 public buyThreshold;     // Price threshold to buy (in basis points, e.g., 9500 = 95%)
    uint256 public sellThreshold;    // Price threshold to sell (in basis points, e.g., 10500 = 105%)
    uint256 public tradeAmount;      // Amount to trade per execution
    uint256 public basePrice;        // Reference price for strategy

    bool public isActive;            // Trading enabled/disabled
    bool public isHolding;           // Current position (true = holding tokenA, false = holding tokenB)

    uint256 public totalTrades;
    uint256 public successfulTrades;
    uint256 public failedTrades;

    // ============================================================
    // EVENTS
    // ============================================================

    event TradeExecuted(
        bool indexed isBuy,
        uint256 amountIn,
        uint256 amountOut,
        uint256 price,
        uint256 timestamp
    );

    event StrategyUpdated(
        uint256 buyThreshold,
        uint256 sellThreshold,
        uint256 tradeAmount
    );

    event BasePriceUpdated(uint256 oldPrice, uint256 newPrice);
    event TradingStatusChanged(bool isActive);
    event EmergencyWithdraw(address token, uint256 amount);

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
        address _router,
        address _pool,
        address _tokenA,
        address _tokenB,
        uint256 _buyThreshold,
        uint256 _sellThreshold,
        uint256 _tradeAmount
    ) {
        owner = msg.sender;
        router = _router;
        pool = _pool;
        tokenA = _tokenA;
        tokenB = _tokenB;
        buyThreshold = _buyThreshold;
        sellThreshold = _sellThreshold;
        tradeAmount = _tradeAmount;
        isActive = false;
        isHolding = false;

        // Set initial base price from pool
        basePrice = getCurrentPrice();

        emit BasePriceUpdated(0, basePrice);
    }

    // ============================================================
    // VIEW FUNCTIONS
    // ============================================================

    /**
     * @dev Get current price from Uniswap V3 pool
     * @return price Current price (scaled by 1e18)
     */
    function getCurrentPrice() public view returns (uint256 price) {
        (uint160 sqrtPriceX96, , , , , , ) = IUniswapV3Pool(pool).slot0();

        // Convert sqrtPriceX96 to price
        // price = (sqrtPriceX96 / 2^96)^2 * 1e18
        uint256 priceX192 = uint256(sqrtPriceX96) * uint256(sqrtPriceX96);
        price = (priceX192 * 1e18) / (2 ** 192);
    }

    /**
     * @dev Check if buy signal is triggered
     */
    function shouldBuy() public view returns (bool) {
        if (isHolding) return false;

        uint256 currentPrice = getCurrentPrice();
        uint256 targetPrice = (basePrice * buyThreshold) / 10000;

        return currentPrice <= targetPrice;
    }

    /**
     * @dev Check if sell signal is triggered
     */
    function shouldSell() public view returns (bool) {
        if (!isHolding) return false;

        uint256 currentPrice = getCurrentPrice();
        uint256 targetPrice = (basePrice * sellThreshold) / 10000;

        return currentPrice >= targetPrice;
    }

    /**
     * @dev Get contract statistics
     */
    function getStats() external view returns (
        uint256 _totalTrades,
        uint256 _successfulTrades,
        uint256 _failedTrades,
        uint256 _currentPrice,
        uint256 _basePrice,
        bool _isHolding
    ) {
        return (
            totalTrades,
            successfulTrades,
            failedTrades,
            getCurrentPrice(),
            basePrice,
            isHolding
        );
    }

    /**
     * @dev Get token balances
     */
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
     * @dev Execute trade based on current market conditions
     * @notice Can be called by anyone when trading is active
     */
    function executeTrade() external whenActive returns (bool success) {
        totalTrades++;

        if (shouldBuy()) {
            success = _executeBuy();
        } else if (shouldSell()) {
            success = _executeSell();
        } else {
            revert("No trading signal");
        }

        if (success) {
            successfulTrades++;
        } else {
            failedTrades++;
        }
    }

    /**
     * @dev Internal function to execute buy
     */
    function _executeBuy() internal returns (bool) {
        uint256 amountIn = tradeAmount;
        uint256 balance = IERC20(tokenB).balanceOf(address(this));

        require(balance >= amountIn, "Insufficient tokenB balance");

        // Approve router
        IERC20(tokenB).approve(router, amountIn);

        // Execute swap
        uint256 amountOut;
        try IUniswapV3Router(router).exactInputSingle(
            IUniswapV3Router.ExactInputSingleParams({
                tokenIn: tokenB,
                tokenOut: tokenA,
                fee: 3000, // 0.3% fee
                recipient: address(this),
                deadline: block.timestamp + 300,
                amountIn: amountIn,
                amountOutMinimum: 0, // For demo - in production, calculate slippage
                sqrtPriceLimitX96: 0
            })
        ) returns (uint256 _amountOut) {
            amountOut = _amountOut;
            isHolding = true;
            basePrice = getCurrentPrice(); // Reset base price

            emit TradeExecuted(true, amountIn, amountOut, basePrice, block.timestamp);
            return true;
        } catch {
            return false;
        }
    }

    /**
     * @dev Internal function to execute sell
     */
    function _executeSell() internal returns (bool) {
        uint256 amountIn = IERC20(tokenA).balanceOf(address(this));

        require(amountIn > 0, "No tokenA to sell");

        // Approve router
        IERC20(tokenA).approve(router, amountIn);

        // Execute swap
        uint256 amountOut;
        try IUniswapV3Router(router).exactInputSingle(
            IUniswapV3Router.ExactInputSingleParams({
                tokenIn: tokenA,
                tokenOut: tokenB,
                fee: 3000,
                recipient: address(this),
                deadline: block.timestamp + 300,
                amountIn: amountIn,
                amountOutMinimum: 0,
                sqrtPriceLimitX96: 0
            })
        ) returns (uint256 _amountOut) {
            amountOut = _amountOut;
            isHolding = false;
            basePrice = getCurrentPrice(); // Reset base price

            emit TradeExecuted(false, amountIn, amountOut, basePrice, block.timestamp);
            return true;
        } catch {
            return false;
        }
    }

    // ============================================================
    // ADMIN FUNCTIONS
    // ============================================================

    /**
     * @dev Update trading strategy parameters
     */
    function updateStrategy(
        uint256 _buyThreshold,
        uint256 _sellThreshold,
        uint256 _tradeAmount
    ) external onlyOwner {
        require(_buyThreshold < 10000, "Buy threshold too high");
        require(_sellThreshold > 10000, "Sell threshold too low");

        buyThreshold = _buyThreshold;
        sellThreshold = _sellThreshold;
        tradeAmount = _tradeAmount;

        emit StrategyUpdated(_buyThreshold, _sellThreshold, _tradeAmount);
    }

    /**
     * @dev Update base price manually
     */
    function updateBasePrice(uint256 newPrice) external onlyOwner {
        uint256 oldPrice = basePrice;
        basePrice = newPrice;

        emit BasePriceUpdated(oldPrice, newPrice);
    }

    /**
     * @dev Reset base price to current market price
     */
    function resetBasePrice() external onlyOwner {
        uint256 oldPrice = basePrice;
        basePrice = getCurrentPrice();

        emit BasePriceUpdated(oldPrice, basePrice);
    }

    /**
     * @dev Enable/disable trading
     */
    function setActive(bool _isActive) external onlyOwner {
        isActive = _isActive;
        emit TradingStatusChanged(_isActive);
    }

    /**
     * @dev Deposit tokens into contract
     */
    function deposit(address token, uint256 amount) external onlyOwner {
        require(
            token == tokenA || token == tokenB,
            "Invalid token"
        );

        IERC20(token).transferFrom(msg.sender, address(this), amount);
    }

    /**
     * @dev Emergency withdraw tokens
     */
    function emergencyWithdraw(address token) external onlyOwner {
        uint256 balance = IERC20(token).balanceOf(address(this));
        require(balance > 0, "No balance");

        IERC20(token).transfer(owner, balance);

        emit EmergencyWithdraw(token, balance);
    }

    /**
     * @dev Transfer ownership
     */
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Invalid address");
        owner = newOwner;
    }

    // ============================================================
    // RECEIVE FUNCTION
    // ============================================================

    receive() external payable {
        // Accept MON for gas
    }
}
