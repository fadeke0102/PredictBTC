PredictBTC  Bitcoin Price Prediction Market

PredictBTC is a decentralized Bitcoin price prediction market platform built on the Stacks blockchain. Users can create prediction markets, place STX bets on Bitcoin price movements, and earn proportional payouts when their predictions are correct.

 Features

 Create Markets: Anyone can create a new prediction market by specifying a target Bitcoin price and settlement timeframe
 Place Bets: Users bet STX on whether Bitcoin's price will reach or exceed the target price at settlement
 Automatic Settlement: Markets settle automatically based on Bitcoin block height, ensuring trustless execution
 Proportional Payouts: Winning bets receive their original stake plus a share of losing bets proportional to their bet size
 Secure Transfers: All STX transfers are handled through Stacks' native transfer mechanism with full validation

 Smart Contract Functions

 Public Functions

 createmarket(title, description, targetprice, settlementblocks)  Create a new prediction market
 placebet(marketid, amount, prediction)  Place a bet on an existing market (prediction: true = price up, false = price down)
 settlemarket(marketid, finalprice)  Settle a market with the final Bitcoin price (creator only)
 claimwinnings(marketid, betid)  Claim winnings from a settled market

 ReadOnly Functions

 getmarket(marketid)  Retrieve market details
 getbet(marketid, betid)  Retrieve bet details
 gettotalmarkets()  Get total number of markets created
 gettotalbets(marketid)  Get total number of bets on a market

 Constraints

 Minimum bet: 1 STX (1,000,000 microSTX)
 Maximum bet: 100,000 STX
 Markets close at the specified settlement block height
 Only market creators can settle markets
 Bets can only be claimed once per market

 Testing

Run Clarinet checks to validate the contract:

bash
clarinet check


Development Setup
1. Install Clarinet
2. Clone the repository
3. Run clarinet check to validate contracts
4. Submit pull requests with comprehensive tests

 📄 License

MIT License (LICENSE)