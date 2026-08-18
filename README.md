# Morpheus Capital — DepositPool `lockClaim` PoC

## Target

Morpheus Capital `DepositPool` (stETH) on Ethereum mainnet:

`0x47176B2Af9885dC6C4575d4eFd63895f7Aaa4790`

The test runs only on a pinned Ethereum mainnet fork.

## What the PoC demonstrates

A staker can:

1. stake with `claimLockEnd = 0`;
2. remain staked while no future custom reward lock exists;
3. much later call `lockClaim(now + 1 day)`;
4. receive a Power Factor calculated from the historical `claimLockStart`,
   rather than from the start of the newly undertaken one-day lock.

The economic test compares two equal stakers:

- `OLD`: staked one year earlier with no future custom claim lock;
- `FRESH`: stakes immediately before both users choose the exact same new one-day `claimLockEnd`.

Both users have equal principal and the same new future lock commitment.

The test asserts that the historical account receives:

- a larger multiplier;
- a larger `virtualDeposited`;
- a larger future MOR reward delta.

## Reproduced result

Research run on Ethereum fork block `25785006`:

- OLD future reward delta: `70,362,160,391,896`
- FRESH future reward delta: `36,525,599,909,781`
- OLD multiplier: `19,263,793,220,560,705,250,000,000`
- FRESH multiplier: `10,000,000,000,000,000,000,000,000`
- OLD virtualDeposited: `1.926379322056070525 stETH`
- FRESH virtualDeposited: `1.000000000000000000 stETH`

Result:

`ECONOMIC POC PASSED`

## Run

Requirements:

- Foundry (`forge`, `cast`)
- Ethereum mainnet RPC

Default:

```bash
bash run.sh
```

Or provide your own RPC:

```bash
export ETH_RPC_URL="https://your.ethereum.rpc"
bash run.sh
```

For an exact pinned replay:

```bash
export ETH_BLOCK=25785006
bash run.sh
```

The test performs no mainnet transaction. All state-changing calls execute only on the local fork.

## Fork-environment notes

After `vm.warp`, a static historical fork does not receive future Chainlink rounds.
The PoC therefore mocks only the Chainlink price-read result needed to keep the
historical fork environment live.

For the future reward-allocation step, a local test EOA obtains stETH through the
real Lido contract on the fork and provides a small local yield event to the
deployed Distributor.

No Morpheus storage slot is overwritten with `vm.store`, and no owner/admin/multisig
account is impersonated.
