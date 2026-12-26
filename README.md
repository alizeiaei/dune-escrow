# Dune Escrow

Dune Escrow is a Solidity contract for fixed-price freelance work. The client deposits an ERC-20 payment, the freelancer submits a delivery hash, and the client reviews the work. An independent arbiter can divide a disputed payment.

**[Download the offline demo](https://github.com/alizeiaei/dune-escrow/raw/refs/heads/main/demo/Dune-Escrow.html)** · [Test workflow](https://github.com/alizeiaei/dune-escrow/actions/workflows/test.yml)

[راهنمای فارسی](START-FA.md) · [Contract](src/DuneEscrow.sol) · [Test scenarios](test/DuneEscrow.t.sol) · [Next.js source](web/app/page.jsx)

## Try a sample job

The example uses a local copy of [DUNE](https://github.com/alizeiaei/dune-erc20) and a 2,400 DUNE brand identity commission. Download the HTML file above and open it locally in a browser. The demo starts just after the client funds the job. It uses simulated tokens and requires no wallet.

1. Choose **Submit work** and then **Release funds**. The freelancer receives all 2,400 DUNE.
2. Choose **Reset** and **Fund escrow** to replay the client's deposit.
3. Choose **Submit work** and **Open dispute**. Set the freelancer's share to 75% and settle. The freelancer gets 1,800 DUNE and the client recovers 600.
4. Try **Skip to deadline & settle** in each active phase. This advances the example clock and executes the timeout settlement together.

The interface switches roles and replays 30 snapshots recorded in [Foundry](test/Demo.t.sol). Each snapshot holds the contract state, token balance, payouts, timestamps and delivery digest. The browser never connects to a wallet or sends a transaction. The HTML build uses the same component and stylesheet as Next.js. The bundler uses the pinned Next.js toolchain, so test both builds when upgrading Next.

## Build the demo from source

Use Node.js 24 and npm. Run these commands from the repository root.

```sh
cd web
npm ci
npm run demo
```

Open `web/out/Dune-Escrow.html` in a browser. The file works offline. For development, run `npm run dev` from `web/` and open [localhost](http://127.0.0.1:3000). Use `npm run build` for the production Next.js build.

After changing the interface or snapshots, copy the rebuilt HTML from `web/out/` to `demo/` before publishing.

## Contract rules

The deployer is the buyer. A separate instance is required for each job. The token, seller, arbiter and amount in token base units are immutable. The buyer approves the price on the token, then calls `fund()`. These are two separate calls. The client, freelancer and arbiter must have distinct addresses.

| State | Action before the deadline | Result when anyone calls `settleExpired()` at or after the deadline |
| --- | --- | --- |
| Unfunded | Buyer calls `fund()` | No deadline |
| Funded | Within 7 days, seller calls `submit(digest)` or voluntarily returns the deposit with `refund()` | Buyer recovers the full price |
| Submitted | Within 3 days, buyer calls `approve()` or `dispute()` | Seller receives the full price |
| Disputed | Within 5 days, arbiter calls `resolve(sellerShare)` | Seller gets floor(price / 2), buyer gets the remainder |
| Settled | Terminal state | Further settlement reverts |

Each clock begins at the corresponding transition. Expiration closes the normal actions. **Someone must submit a settlement transaction** for tokens to move. The UI offers 5% increments. Solidity accepts any seller award from zero through the full price in base units.

## Verification

Install [Foundry](https://getfoundry.sh/introduction/installation/). The project uses Solidity 0.8.28, Cancun and a vendored subset of OpenZeppelin Contracts 5.4.0. The first Forge run may download the compiler. Run from the repository root.

```sh
sh check.sh -vv
node script/export-demo.mjs --check
cd web
npm ci
npm test
npm run build
npm run demo
```

The suite includes 20 Foundry tests and 4 JavaScript tests of the demo state model. The Solidity tests exercise permissions, exact deadlines, rollback after failed transfers, double settlement and payout conservation. Two fuzz tests run 256 cases each. To update the checked-in snapshots after a contract change, run `node script/export-demo.mjs` from the root, inspect the diff and rerun the checks. The wrapper prefers ignored local Forge and solc binaries when both are available.

## Trust assumptions and limitations

- **Unaudited portfolio example.** No deployment or real funds are required. The parties must agree on scope and evidence off-chain. A seller can submit any nonzero digest, so a client needs to monitor the review window.
- The example digest is the Keccak-256 hash of the UTF-8 string `Dune / Identity design / delivery v1`. Production use would require a reliable delivery channel and a way to verify the exact file.
- The arbiter can direct the entire award to either party. A missing arbiter triggers an equal split on settlement. This can incentivize disputes and should be agreed before funding.
- Use only a trusted, conventional, exact-transfer ERC-20. The example checks balance increases and uses SafeERC20 and ReentrancyGuard. Rebasing, transfer fees, blacklists, pausing and malicious tokens can prevent settlement or invalidate accounting assumptions.
- Direct token transfers never fund an agreement. Extra tokens sent to the contract can be stranded. There is no administrator, emergency withdrawal or role replacement. A lost key may leave a party unable to act before a deadline.
