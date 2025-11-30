// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/TradingBot.sol";

/**
 * @title DeployTradingBot
 * @dev Deployment script for TradingBot contract on Monad Testnet
 */
contract DeployTradingBot is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");

        // Monad Testnet configuration
        address UNISWAP_V3_ROUTER = 0xE592427A0AEce92De3Edee1F18E0157C05861564; // Standard Uniswap V3 Router
        address WMON = 0xC3852efFa2D1291f4224151f5F1Bc8C72051C5Fd; // Wrapped MON
        address TOURS = 0xa123600c82E69cB311B0e068B06Bfa9F787699B7; // TOURS token

        // Pool address (WMON/TOURS pair) - you'll need to create this on Uniswap V3
        // For demo, use placeholder
        address POOL = vm.envOr("POOL_ADDRESS", address(0));

        // Strategy parameters
        uint256 BUY_THRESHOLD = 9500;  // Buy at 95% of base price
        uint256 SELL_THRESHOLD = 10500; // Sell at 105% of base price
        uint256 TRADE_AMOUNT = 1 ether; // 1 token per trade

        vm.startBroadcast(deployerPrivateKey);

        TradingBot bot = new TradingBot(
            UNISWAP_V3_ROUTER,
            POOL != address(0) ? POOL : UNISWAP_V3_ROUTER, // Fallback if no pool
            WMON,
            TOURS,
            BUY_THRESHOLD,
            SELL_THRESHOLD,
            TRADE_AMOUNT
        );

        console.log("TradingBot deployed to:", address(bot));
        console.log("Owner:", bot.owner());
        console.log("TokenA (WMON):", bot.tokenA());
        console.log("TokenB (TOURS):", bot.tokenB());
        console.log("Buy Threshold:", bot.buyThreshold());
        console.log("Sell Threshold:", bot.sellThreshold());

        vm.stopBroadcast();
    }
}
