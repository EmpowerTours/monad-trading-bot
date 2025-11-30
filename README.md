# Monad Testnet Trading Bot

A demonstration trading bot for Monad Testnet with Telegram alerts. This bot monitors a SimpleTradingBot smart contract and sends real-time notifications via Telegram when price changes or trading signals are detected.

## Features

- Smart contract deployed on Monad Testnet
- Real-time price monitoring
- Automated buy/sell signal detection
- Telegram notifications for:
  - Price changes
  - Buy/Sell signals
  - Trade executions
  - Balance changes
- Simulated trading without external DEX dependency

## Prerequisites

- [Node.js](https://nodejs.org/) v18+
- [Foundry](https://book.getfoundry.sh/getting-started/installation) (for smart contract development)
- A Telegram account (for notifications)
- Some testnet MON tokens (get from [Monad Faucet](https://faucet.monad.xyz))

## Quick Start

### 1. Clone the Repository

```bash
git clone https://github.com/YOUR_USERNAME/monad-trading-bot.git
cd monad-trading-bot
```

### 2. Install Dependencies

```bash
# Install Foundry dependencies
forge install

# Install Node.js dependencies
npm install
```

### 3. Set Up Environment Variables

```bash
cp .env.example .env
```

Edit `.env` with your values:
```env
# Your private key (with testnet MON)
BOT_PRIVATE_KEY=0x_your_private_key_here

# Telegram Bot Token (create via @BotFather)
TELEGRAM_BOT_TOKEN=your_bot_token

# Telegram Chat ID (see instructions below)
TELEGRAM_CHAT_ID=your_chat_id
```

### 4. Create Your Telegram Bot

1. Open Telegram and search for `@BotFather`
2. Send `/newbot` and follow the prompts
3. Save the bot token you receive
4. Start a chat with your new bot
5. Get your chat ID:
   ```bash
   npx ts-node bot.ts --get-chat-id
   ```
   Then visit the URL shown and find your chat ID

### 5. Deploy Your Own Contract (Optional)

If you want to deploy your own contract instead of using the existing one:

```bash
# Set up Foundry environment
source .env.foundry

# Deploy to Monad Testnet
forge script script/DeploySimpleBot.s.sol:DeploySimpleBot \
  --rpc-url https://testnet-rpc.monad.xyz \
  --private-key $BOT_PRIVATE_KEY \
  --broadcast \
  --legacy
```

Update `TRADING_BOT_ADDRESS` in `bot.ts` with your new contract address.

### 6. Run the Bot

```bash
npx ts-node bot.ts
```

## Contract Interaction

### Check Current Price
```bash
cast call 0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e \
  "currentPrice()(uint256)" \
  --rpc-url https://testnet-rpc.monad.xyz
```

### Simulate Price Movement
```bash
cast send 0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e \
  "simulatePriceMovement()" \
  --rpc-url https://testnet-rpc.monad.xyz \
  --private-key $BOT_PRIVATE_KEY \
  --legacy
```

### Get Trading Stats
```bash
cast call 0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e \
  "getStats()(uint256,uint256,uint256,uint256,bool,bool)" \
  --rpc-url https://testnet-rpc.monad.xyz
```

### Execute Trade (when signal is active)
```bash
cast send 0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e \
  "executeTrade()" \
  --rpc-url https://testnet-rpc.monad.xyz \
  --private-key $BOT_PRIVATE_KEY \
  --legacy
```

## Project Structure

```
monad-trading-bot/
├── src/
│   └── SimpleTradingBot.sol    # Main trading bot contract
├── script/
│   └── DeploySimpleBot.s.sol   # Deployment script
├── bot.ts                       # TypeScript Telegram bot
├── package.json                 # Node.js dependencies
├── foundry.toml                 # Foundry configuration
└── README.md                    # This file
```

## Smart Contract Overview

The `SimpleTradingBot` contract includes:

- **Price Simulation**: Simulates price movements for demo purposes
- **Buy/Sell Signals**: Calculates when to buy (price drops 5%) or sell (price rises 5%)
- **Trade Tracking**: Records total trades and simulated profit
- **Events**: Emits events for all price changes and trades

### Key Functions

| Function | Description |
|----------|-------------|
| `currentPrice()` | Get current simulated price |
| `shouldBuy()` | Check if buy signal is active |
| `shouldSell()` | Check if sell signal is active |
| `executeTrade()` | Execute trade based on current signal |
| `simulatePriceMovement()` | Randomly move price for testing |
| `getStats()` | Get all trading statistics |

## Configuration

### Trading Parameters (in contract)

| Parameter | Default | Description |
|-----------|---------|-------------|
| `buyThreshold` | 9500 | Buy when price drops to 95% of base |
| `sellThreshold` | 10500 | Sell when price rises to 105% of base |
| `basePrice` | 10000 | Reference price (1.0 = 10000 basis points) |

### Bot Configuration (in bot.ts)

| Parameter | Default | Description |
|-----------|---------|-------------|
| `CHECK_INTERVAL_MS` | 30000 | Check interval in milliseconds |
| `MONAD_TESTNET_RPC` | testnet-rpc.monad.xyz | Monad RPC endpoint |

## Deployed Contract

The demo contract is already deployed:

- **Contract**: `0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e`
- **Network**: Monad Testnet (Chain ID: 10143)
- **Explorer**: [View on Explorer](https://testnet.monadexplorer.com/address/0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e)

## Troubleshooting

### "Transaction failed"
- Make sure you have testnet MON for gas
- Use `--legacy` flag for Monad Testnet

### "No trading signal"
- The price needs to move beyond thresholds
- Use `simulatePriceMovement()` multiple times

### Telegram not working
- Verify your bot token is correct
- Make sure you've started a chat with your bot
- Check your chat ID is correct

## Get Testnet Tokens

1. Visit [Monad Faucet](https://faucet.monad.xyz)
2. Connect your wallet
3. Request testnet MON

## Contributing

Feel free to fork and modify! Pull requests welcome.

## License

MIT

## Credits

Built with:
- [Foundry](https://book.getfoundry.sh/) - Smart contract development
- [Viem](https://viem.sh/) - TypeScript Ethereum library
- [Monad](https://monad.xyz/) - High-performance L1 blockchain
