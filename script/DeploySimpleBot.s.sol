// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {SimpleTradingBot} from "../src/SimpleTradingBot.sol";

contract DeploySimpleBot is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");

        // Monad Testnet tokens
        address WMON = 0xC3852efFa2D1291f4224151f5F1Bc8C72051C5Fd;
        address TOURS = 0xa123600c82E69cB311B0e068B06Bfa9F787699B7;

        // Strategy parameters
        uint256 INITIAL_PRICE = 10000;  // 1.0 (in basis points)
        uint256 BUY_THRESHOLD = 9500;   // Buy at 95%
        uint256 SELL_THRESHOLD = 10500; // Sell at 105%

        vm.startBroadcast(deployerPrivateKey);

        SimpleTradingBot bot = new SimpleTradingBot(
            WMON,
            TOURS,
            INITIAL_PRICE,
            BUY_THRESHOLD,
            SELL_THRESHOLD
        );

        console.log("SimpleTradingBot deployed to:", address(bot));
        console.log("Owner:", bot.owner());
        console.log("TokenA (WMON):", bot.tokenA());
        console.log("TokenB (TOURS):", bot.tokenB());
        console.log("Initial Price:", bot.currentPrice());
        console.log("Buy Threshold:", bot.buyThreshold());
        console.log("Sell Threshold:", bot.sellThreshold());
        console.log("Is Active:", bot.isActive());

        vm.stopBroadcast();
    }
}
