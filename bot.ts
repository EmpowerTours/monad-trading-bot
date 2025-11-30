#!/usr/bin/env node

/**
 * Monad Testnet Trading Bot with Telegram Alerts
 *
 * Simple automated trading bot for demonstration
 * - Monitors token prices on Monad Testnet
 * - Sends alerts via Telegram
 * - Executes automated trades based on strategy
 */

// Load environment variables from .env file
import * as dotenv from 'dotenv';
dotenv.config();

import { createPublicClient, createWalletClient, http, parseUnits, formatUnits, parseEther, formatEther } from 'viem';
import { privateKeyToAccount } from 'viem/accounts';
import * as https from 'https';

// Types
type Address = `0x${string}`;

// ============================================================
// CONFIGURATION
// ============================================================

// Load from environment variables - create .env file from .env.example
const TELEGRAM_BOT_TOKEN = process.env.TELEGRAM_BOT_TOKEN || '';
const TELEGRAM_CHAT_ID = process.env.TELEGRAM_CHAT_ID || '';

const MONAD_TESTNET_RPC = 'https://testnet-rpc.monad.xyz';
const BOT_PRIVATE_KEY = (process.env.BOT_PRIVATE_KEY || '') as `0x${string}`;

// Validate required environment variables
if (!BOT_PRIVATE_KEY || BOT_PRIVATE_KEY === '') {
  console.error('ERROR: BOT_PRIVATE_KEY not set. Copy .env.example to .env and add your private key.');
  process.exit(1);
}

// Monad Testnet Chain
const monadTestnet = {
  id: 10143,
  name: 'Monad Testnet',
  nativeCurrency: { name: 'MON', symbol: 'MON', decimals: 18 },
  rpcUrls: {
    default: { http: [MONAD_TESTNET_RPC] },
  },
} as const;

// Token addresses on Monad Testnet
const TOKENS = {
  WMON: (process.env.WMON || '0xC3852efFa2D1291f4224151f5F1Bc8C72051C5Fd') as Address,
  TOURS: (process.env.TOURS || '0xa123600c82E69cB311B0e068B06Bfa9F787699B7') as Address,
};

// SimpleTradingBot contract address
const TRADING_BOT_ADDRESS = '0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e' as Address;

// Trading configuration
const CONFIG = {
  CHECK_INTERVAL_MS: 30000, // Check every 30 seconds
  BUY_THRESHOLD: 0.95, // Buy when price drops 5%
  SELL_THRESHOLD: 1.05, // Sell when price rises 5%
  TRADE_AMOUNT: '0.1', // Amount to trade
};

// ERC20 ABI
const ERC20_ABI = [
  {
    inputs: [{ name: 'account', type: 'address' }],
    name: 'balanceOf',
    outputs: [{ name: '', type: 'uint256' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'symbol',
    outputs: [{ name: '', type: 'string' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [
      { name: 'to', type: 'address' },
      { name: 'amount', type: 'uint256' },
    ],
    name: 'transfer',
    outputs: [{ name: '', type: 'bool' }],
    stateMutability: 'nonpayable',
    type: 'function',
  },
] as const;

// SimpleTradingBot ABI
const TRADING_BOT_ABI = [
  {
    inputs: [],
    name: 'currentPrice',
    outputs: [{ name: '', type: 'uint256' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'basePrice',
    outputs: [{ name: '', type: 'uint256' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'buyThreshold',
    outputs: [{ name: '', type: 'uint256' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'sellThreshold',
    outputs: [{ name: '', type: 'uint256' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'isActive',
    outputs: [{ name: '', type: 'bool' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'isHolding',
    outputs: [{ name: '', type: 'bool' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'totalTrades',
    outputs: [{ name: '', type: 'uint256' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'totalProfit',
    outputs: [{ name: '', type: 'uint256' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'shouldBuy',
    outputs: [{ name: '', type: 'bool' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'shouldSell',
    outputs: [{ name: '', type: 'bool' }],
    stateMutability: 'view',
    type: 'function',
  },
  {
    inputs: [],
    name: 'getStats',
    outputs: [
      { name: '_totalTrades', type: 'uint256' },
      { name: '_totalProfit', type: 'uint256' },
      { name: '_currentPrice', type: 'uint256' },
      { name: '_basePrice', type: 'uint256' },
      { name: '_isHolding', type: 'bool' },
      { name: '_isActive', type: 'bool' },
    ],
    stateMutability: 'view',
    type: 'function',
  },
  {
    anonymous: false,
    inputs: [
      { indexed: true, name: 'isBuy', type: 'bool' },
      { indexed: false, name: 'price', type: 'uint256' },
      { indexed: false, name: 'timestamp', type: 'uint256' },
      { indexed: false, name: 'tradeNumber', type: 'uint256' },
    ],
    name: 'TradeExecuted',
    type: 'event',
  },
  {
    anonymous: false,
    inputs: [
      { indexed: false, name: 'oldPrice', type: 'uint256' },
      { indexed: false, name: 'newPrice', type: 'uint256' },
    ],
    name: 'PriceUpdated',
    type: 'event',
  },
  {
    anonymous: false,
    inputs: [
      { indexed: false, name: 'buyThreshold', type: 'uint256' },
      { indexed: false, name: 'sellThreshold', type: 'uint256' },
    ],
    name: 'StrategyUpdated',
    type: 'event',
  },
  {
    anonymous: false,
    inputs: [
      { indexed: false, name: 'isActive', type: 'bool' },
    ],
    name: 'TradingStatusChanged',
    type: 'event',
  },
] as const;

// ============================================================
// TELEGRAM BOT FUNCTIONS
// ============================================================

function sendTelegramMessage(message: string): Promise<void> {
  return new Promise((resolve, reject) => {
    if (!TELEGRAM_CHAT_ID) {
      console.log(`📱 Telegram (no chat ID): ${message}`);
      resolve();
      return;
    }

    const data = JSON.stringify({
      chat_id: TELEGRAM_CHAT_ID,
      text: message,
      parse_mode: 'HTML',
    });

    const options = {
      hostname: 'api.telegram.org',
      port: 443,
      path: `/bot${TELEGRAM_BOT_TOKEN}/sendMessage`,
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Content-Length': data.length,
      },
    };

    const req = https.request(options, (res) => {
      let responseData = '';

      res.on('data', (chunk) => {
        responseData += chunk;
      });

      res.on('end', () => {
        if (res.statusCode === 200) {
          console.log(`📱 Telegram message sent: ${message.slice(0, 50)}...`);
          resolve();
        } else {
          console.error(`❌ Telegram error (${res.statusCode}):`, responseData);
          resolve(); // Don't reject, just continue
        }
      });
    });

    req.on('error', (error) => {
      console.error('❌ Telegram request error:', error.message);
      resolve(); // Don't reject, just continue
    });

    req.write(data);
    req.end();
  });
}

// ============================================================
// INITIALIZE CLIENTS
// ============================================================

const account = privateKeyToAccount(BOT_PRIVATE_KEY);

const publicClient = createPublicClient({
  chain: monadTestnet,
  transport: http(MONAD_TESTNET_RPC),
});

const walletClient = createWalletClient({
  account,
  chain: monadTestnet,
  transport: http(MONAD_TESTNET_RPC),
});

console.log('🤖 MONAD TESTNET TRADING BOT');
console.log('=============================');
console.log(`Bot wallet: ${account.address}`);
console.log(`Network: Monad Testnet (Chain ID: ${monadTestnet.id})`);
console.log(`Trading Bot Contract: ${TRADING_BOT_ADDRESS}`);
console.log(`Telegram Bot: ${TELEGRAM_BOT_TOKEN ? '✅ Connected' : '❌ Not configured'}`);
console.log('');

// ============================================================
// BOT STATE
// ============================================================

let lastWMONBalance = 0n;
let lastTOURSBalance = 0n;
let checkCount = 0;

// Trading bot state
let lastPrice = 0n;
let lastTotalTrades = 0n;
let lastProfit = 0n;
let lastIsHolding = false;

// ============================================================
// TRADING LOGIC
// ============================================================

// Helper function to format price from basis points
function formatPrice(basisPoints: bigint): string {
  return (Number(basisPoints) / 10000).toFixed(4);
}

async function checkTradingBot() {
  try {
    // Get current contract state
    const stats = await publicClient.readContract({
      address: TRADING_BOT_ADDRESS,
      abi: TRADING_BOT_ABI,
      functionName: 'getStats',
    }) as [bigint, bigint, bigint, bigint, boolean, boolean];

    const [totalTrades, totalProfit, currentPrice, basePrice, isHolding, isActive] = stats;

    // Check if price changed
    if (currentPrice !== lastPrice && lastPrice !== 0n) {
      const priceChange = Number(currentPrice - lastPrice) / 10000;
      const priceChangePercent = ((Number(currentPrice - lastPrice) / Number(lastPrice)) * 100).toFixed(2);

      const emoji = currentPrice > lastPrice ? '📈' : '📉';
      const direction = currentPrice > lastPrice ? 'UP' : 'DOWN';

      const message = `${emoji} <b>PRICE ${direction}</b>\n\n` +
        `Old: ${formatPrice(lastPrice)}\n` +
        `New: ${formatPrice(currentPrice)}\n` +
        `Change: ${priceChangePercent}%\n\n` +
        `📊 Base Price: ${formatPrice(basePrice)}\n` +
        `${isHolding ? '💼 Holding' : '💵 Not Holding'}`;

      await sendTelegramMessage(message);
    }

    // Check shouldBuy/shouldSell
    const shouldBuy = await publicClient.readContract({
      address: TRADING_BOT_ADDRESS,
      abi: TRADING_BOT_ABI,
      functionName: 'shouldBuy',
    }) as boolean;

    const shouldSell = await publicClient.readContract({
      address: TRADING_BOT_ADDRESS,
      abi: TRADING_BOT_ABI,
      functionName: 'shouldSell',
    }) as boolean;

    if (shouldBuy && !lastIsHolding) {
      const message = `🟢 <b>BUY SIGNAL!</b>\n\n` +
        `Current Price: ${formatPrice(currentPrice)}\n` +
        `Base Price: ${formatPrice(basePrice)}\n\n` +
        `✅ Price dropped below buy threshold!\n` +
        `Execute: cast send ${TRADING_BOT_ADDRESS} "executeTrade()"`;

      await sendTelegramMessage(message);
    }

    if (shouldSell && lastIsHolding) {
      const message = `🔴 <b>SELL SIGNAL!</b>\n\n` +
        `Current Price: ${formatPrice(currentPrice)}\n` +
        `Base Price: ${formatPrice(basePrice)}\n\n` +
        `✅ Price rose above sell threshold!\n` +
        `Execute: cast send ${TRADING_BOT_ADDRESS} "executeTrade()"`;

      await sendTelegramMessage(message);
    }

    // Check if trade was executed
    if (totalTrades !== lastTotalTrades && lastTotalTrades !== 0n) {
      const tradeType = isHolding ? 'BUY' : 'SELL';
      const emoji = isHolding ? '🟢' : '🔴';

      const message = `${emoji} <b>TRADE EXECUTED: ${tradeType}</b>\n\n` +
        `Price: ${formatPrice(currentPrice)}\n` +
        `Trade #${totalTrades}\n` +
        `Total Profit: ${Number(totalProfit) / 1000}%\n` +
        `Status: ${isHolding ? 'Now Holding' : 'Position Closed'}`;

      await sendTelegramMessage(message);
    }

    // Update state
    lastPrice = currentPrice;
    lastTotalTrades = totalTrades;
    lastProfit = totalProfit;
    lastIsHolding = isHolding;

    // Log to console
    console.log(`  📊 Trading Bot:`);
    console.log(`     Price: ${formatPrice(currentPrice)} | Base: ${formatPrice(basePrice)}`);
    console.log(`     Trades: ${totalTrades} | Profit: ${Number(totalProfit) / 1000}%`);
    console.log(`     Status: ${isActive ? 'Active' : 'Inactive'} | ${isHolding ? 'Holding' : 'Not Holding'}`);
    console.log(`     Signals: ${shouldBuy ? 'BUY' : ''} ${shouldSell ? 'SELL' : ''}`);

  } catch (error: any) {
    console.error('❌ Trading bot check error:', error.message);
  }
}

async function checkBalances() {
  try {
    checkCount++;

    // Get MON balance
    const monBalance = await publicClient.getBalance({ address: account.address });

    // Get WMON balance
    let wmonBalance = 0n;
    try {
      wmonBalance = await publicClient.readContract({
        address: TOKENS.WMON,
        abi: ERC20_ABI,
        functionName: 'balanceOf',
        args: [account.address],
      }) as bigint;
    } catch (e) {
      // WMON contract might not exist or have issues
    }

    // Get TOURS balance
    let toursBalance = 0n;
    try {
      toursBalance = await publicClient.readContract({
        address: TOKENS.TOURS,
        abi: ERC20_ABI,
        functionName: 'balanceOf',
        args: [account.address],
      }) as bigint;
    } catch (e) {
      // TOURS contract might not exist or have issues
    }

    // Log status
    console.log(`[${new Date().toISOString()}] Check #${checkCount}`);
    console.log(`  💰 MON: ${formatEther(monBalance)}`);
    console.log(`  🌀 WMON: ${formatEther(wmonBalance)}`);
    console.log(`  🎫 TOURS: ${formatEther(toursBalance)}`);

    // Detect balance changes and alert
    if (wmonBalance > lastWMONBalance) {
      const increase = wmonBalance - lastWMONBalance;
      const message = `🟢 <b>WMON INCREASED!</b>\n\nAmount: +${formatEther(increase)} WMON\nNew Balance: ${formatEther(wmonBalance)} WMON\n\nBot: ${account.address}`;
      await sendTelegramMessage(message);
    } else if (wmonBalance < lastWMONBalance) {
      const decrease = lastWMONBalance - wmonBalance;
      const message = `🔴 <b>WMON DECREASED!</b>\n\nAmount: -${formatEther(decrease)} WMON\nNew Balance: ${formatEther(wmonBalance)} WMON\n\nBot: ${account.address}`;
      await sendTelegramMessage(message);
    }

    if (toursBalance > lastTOURSBalance) {
      const increase = toursBalance - lastTOURSBalance;
      const message = `🟢 <b>TOURS INCREASED!</b>\n\nAmount: +${formatEther(increase)} TOURS\nNew Balance: ${formatEther(toursBalance)} TOURS\n\nBot: ${account.address}`;
      await sendTelegramMessage(message);
    } else if (toursBalance < lastTOURSBalance) {
      const decrease = lastTOURSBalance - toursBalance;
      const message = `🔴 <b>TOURS DECREASED!</b>\n\nAmount: -${formatEther(decrease)} TOURS\nNew Balance: ${formatEther(toursBalance)} TOURS\n\nBot: ${account.address}`;
      await sendTelegramMessage(message);
    }

    // Update last balances
    lastWMONBalance = wmonBalance;
    lastTOURSBalance = toursBalance;

    // Check trading bot contract
    await checkTradingBot();

  } catch (error: any) {
    console.error('❌ Check error:', error.message);
  }
}

// ============================================================
// START BOT
// ============================================================

async function start() {
  console.log('🚀 Starting trading bot...\n');

  // Send startup notification
  const startupMessage = `🤖 <b>Monad Trading Bot Started</b>\n\n` +
    `Wallet: ${account.address}\n` +
    `Network: Monad Testnet\n` +
    `Trading Bot: ${TRADING_BOT_ADDRESS}\n\n` +
    `📊 Monitoring:\n` +
    `• Token balances (MON, WMON, TOURS)\n` +
    `• SimpleTradingBot contract\n` +
    `• Price changes & trading signals\n\n` +
    `⏱️ Check interval: ${CONFIG.CHECK_INTERVAL_MS / 1000}s`;
  await sendTelegramMessage(startupMessage);

  // Initial balance check
  await checkBalances();

  // Start monitoring loop
  setInterval(checkBalances, CONFIG.CHECK_INTERVAL_MS);

  // Handle shutdown
  process.on('SIGINT', async () => {
    console.log('\n\n👋 Shutting down trading bot...');
    await sendTelegramMessage('🛑 <b>Monad Trading Bot Stopped</b>\n\nBot has been shut down.');
    process.exit(0);
  });
}

// Get Telegram chat ID helper
async function getChatId() {
  console.log('\n📱 Getting your Telegram Chat ID...\n');
  console.log('1. Open Telegram and search for your bot');
  console.log('2. Send any message to your bot');
  console.log('3. Visit this URL in your browser:\n');
  console.log(`   https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/getUpdates\n`);
  console.log('4. Look for "chat":{"id":XXXXXXX} in the response');
  console.log('5. Set TELEGRAM_CHAT_ID environment variable to that ID\n');
}

// Main
if (process.argv.includes('--get-chat-id')) {
  getChatId();
} else {
  start().catch(console.error);
}
