#!/usr/bin/env bash
set -uo pipefail

cd "$(dirname "$0")"

echo "============================================================"
echo " Morpheus Capital lockClaim historical-start fork PoC"
echo "============================================================"
echo

echo "[0/7] Toolchain"
if ! command -v forge >/dev/null 2>&1; then
  echo "ERROR: forge not found in PATH"
  exit 1
fi
if ! command -v cast >/dev/null 2>&1; then
  echo "ERROR: cast not found in PATH"
  exit 1
fi

forge --version
cast --version
echo

export ETH_RPC_URL="${ETH_RPC_URL:-https://ethereum-rpc.publicnode.com}"

echo "[1/7] Ethereum RPC connectivity"
echo "RPC: $ETH_RPC_URL"

CHAIN_ID="$(cast chain-id --rpc-url "$ETH_RPC_URL" 2>&1)"
RPC_RC=$?
if [ "$RPC_RC" -ne 0 ]; then
  echo "ERROR: RPC chain-id failed:"
  echo "$CHAIN_ID"
  exit 1
fi

echo "Chain ID: $CHAIN_ID"
if [ "$CHAIN_ID" != "1" ]; then
  echo "ERROR: expected Ethereum mainnet chain ID 1"
  exit 1
fi
echo

if [ -z "${ETH_BLOCK:-}" ]; then
  echo "[2/7] Reading current Ethereum block for pinned fork"
  BLOCK_OUT="$(cast block-number --rpc-url "$ETH_RPC_URL" 2>&1)"
  RC=$?
  if [ "$RC" -ne 0 ]; then
    echo "ERROR: could not get Ethereum block:"
    echo "$BLOCK_OUT"
    exit 1
  fi
  ETH_BLOCK="$BLOCK_OUT"
  export ETH_BLOCK
else
  echo "[2/7] Using supplied pinned Ethereum block"
fi

echo "Pinned Ethereum block: $ETH_BLOCK"
echo "$ETH_BLOCK" > .last_eth_block
echo

POOL="0x47176B2Af9885dC6C4575d4eFd63895f7Aaa4790"
STETH="0xae7ab96520DE3A18E5e111B5EaAb095312D7fE84"

echo "[3/7] Deployment bytecode sanity"
POOL_CODE="$(cast code "$POOL" --rpc-url "$ETH_RPC_URL" --block "$ETH_BLOCK" 2>&1)"
RC1=$?
STETH_CODE="$(cast code "$STETH" --rpc-url "$ETH_RPC_URL" --block "$ETH_BLOCK" 2>&1)"
RC2=$?

if [ "$RC1" -ne 0 ]; then
  echo "ERROR reading DepositPool bytecode:"
  echo "$POOL_CODE"
  exit 1
fi

if [ "$RC2" -ne 0 ]; then
  echo "ERROR reading stETH bytecode:"
  echo "$STETH_CODE"
  exit 1
fi

if [ "$POOL_CODE" = "0x" ]; then
  echo "ERROR: DepositPool has no bytecode at block $ETH_BLOCK"
  exit 1
fi

if [ "$STETH_CODE" = "0x" ]; then
  echo "ERROR: stETH has no bytecode at block $ETH_BLOCK"
  exit 1
fi

echo "DepositPool bytecode: OK"
echo "stETH bytecode: OK"
echo

echo "[4/7] Clean + compile"
echo "Compiler mode: optimizer=true, via_ir=true"
forge clean

BUILD_LOG=".forge_lockclaim_build.log"
forge build -vvvv 2>&1 | tee "$BUILD_LOG"
BUILD_RC=${PIPESTATUS[0]}

if [ "$BUILD_RC" -ne 0 ]; then
  echo
  echo "================ COMPILATION FAILED ================"
  echo "Build log saved to: $BUILD_LOG"
  exit "$BUILD_RC"
fi

echo
echo "Compilation: OK"
echo

echo "[5/7] Read-only deployed-state diagnostic"
DIAG_LOG=".forge_lockclaim_diag.log"
forge test \
  --match-contract LockClaimHistoricalStartPOC \
  --match-test test_Diagnostic_ReadOnlyDeploymentState \
  -vvvv 2>&1 | tee "$DIAG_LOG"
DIAG_RC=${PIPESTATUS[0]}

if [ "$DIAG_RC" -ne 0 ]; then
  echo
  echo "================ DIAGNOSTIC FAILED ================"
  echo "Diagnostic log saved to: $DIAG_LOG"
  echo "Candidate PoC was NOT executed."
  exit "$DIAG_RC"
fi

echo
echo "[6/8] Execute historical-start accounting PoC"
ACCOUNTING_LOG=".forge_lockclaim_accounting.log"
forge test \
  --match-contract LockClaimHistoricalStartPOC \
  --match-test test_POC_HistoricalClaimLockStartInflatesPowerFactor \
  -vvvv 2>&1 | tee "$ACCOUNTING_LOG"
ACCOUNTING_RC=${PIPESTATUS[0]}

if [ "$ACCOUNTING_RC" -ne 0 ]; then
  echo
  echo "================ ACCOUNTING POC FAILED ================"
  echo "Accounting log: $ACCOUNTING_LOG"
  echo "Economic PoC was NOT executed."
  exit "$ACCOUNTING_RC"
fi

echo
echo "[7/8] Execute economic future-reward PoC"
ECON_LOG=".forge_lockclaim_economic.log"
forge test \
  --match-contract LockClaimHistoricalStartPOC \
  --match-test test_POC_InflatedVirtualDepositProducesExcessFutureMORReward \
  -vvvv 2>&1 | tee "$ECON_LOG"
ECON_RC=${PIPESTATUS[0]}

echo
echo "[8/8] Summary"
echo "RPC:            $ETH_RPC_URL"
echo "Chain ID:       $CHAIN_ID"
echo "Ethereum block: $ETH_BLOCK"
echo "Build log:      $BUILD_LOG"
echo "Diag log:       $DIAG_LOG"
echo "Accounting log: $ACCOUNTING_LOG"
echo "Economic log:   $ECON_LOG"
echo

if [ "$ECON_RC" -eq 0 ]; then
  echo "RESULT: ECONOMIC POC PASSED"
  echo "Key lines:"
  echo "  OLD future reward delta"
  echo "  FRESH future reward delta"
  echo "  OLD virtualDeposited"
  echo "  FRESH virtualDeposited"
  echo "  new MOR allocated to stETH pool"
else
  echo "RESULT: ECONOMIC POC FAILED / REVERTED"
  echo "Send the final ~100 lines or .forge_lockclaim_economic.log."
fi

exit "$ECON_RC"