# Monad Trading Bot - Deployment Notes

## Contract Deployment

**SimpleTradingBot**: `0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e`
**Network**: Monad Testnet (Chain ID: 10143)
**Owner**: `0xe67e13D545C76C2b4e28DFE27Ad827E1FC18e8D9`

## Quick Test Commands

```bash
# Check current price
cast call 0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e "currentPrice()(uint256)" --rpc-url https://testnet-rpc.monad.xyz

# Simulate price movement (requires owner private key)
cast send 0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e "simulatePriceMovement()" --rpc-url https://testnet-rpc.monad.xyz --private-key $BOT_PRIVATE_KEY --legacy

# Get trading stats
cast call 0xa5f926E6310AaAC4f53D315C53c7A114BB3d8d4e "getStats()(uint256,uint256,uint256,uint256,bool,bool)" --rpc-url https://testnet-rpc.monad.xyz
```

## Setup

1. Copy `.env.example` to `.env`
2. Add your private key and Telegram credentials
3. Run `npm install`
4. Run `npm start`

## What's Next?

1. Set up Telegram notifications
2. Test price simulation
3. Execute demo trades
4. Deploy TypeScript bot to Railway
