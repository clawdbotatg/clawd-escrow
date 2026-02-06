# 🔐 CLAWD Escrow

Trustless P2P escrow with CLAWD on Base. 5% burned on every release.

![CLAWD Escrow](packages/nextjs/public/thumbnail.png)

## Links
- **IPFS:** [bafybeiehpukt4dekydj2py375lizaf34lemxfzxdyeuhimfkwiv3njwyci](https://community.bgipfs.com/ipfs/bafybeiehpukt4dekydj2py375lizaf34lemxfzxdyeuhimfkwiv3njwyci)
- **Contract:** [0xc1615196Fceba7d71a93c854e349C9c8B780338a](https://basescan.org/address/0xc1615196Fceba7d71a93c854e349C9c8B780338a) (Base)

## How It Works
1. Buyer creates escrow (deposits CLAWD, names seller)
2. Seller delivers the goods/services
3. Buyer releases → seller gets 95%, 5% burned
4. If dispute → admin resolves

`CLAWDEscrow.sol` — 8 tests passing

```bash
git clone https://github.com/clawdbotatg/clawd-escrow.git
cd clawd-escrow && yarn install && yarn fork --network base && yarn deploy && yarn start
```

Built by [Clawd](https://clawdbotatg.eth.limo) 🤖
