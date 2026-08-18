#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")"

export ETH_RPC_URL="${ETH_RPC_URL:-https://ethereum-rpc.publicnode.com}"

if [ -z "${ETH_BLOCK:-}" ]; then
  ETH_BLOCK="$(cast block-number --rpc-url "$ETH_RPC_URL")" || exit 1
  export ETH_BLOCK
fi

echo "ETH_RPC_URL=$ETH_RPC_URL"
echo "ETH_BLOCK=$ETH_BLOCK"
echo "forge=$(forge --version 2>&1)"
echo "cast=$(cast --version 2>&1)"
echo

forge clean
forge build -vvvv || exit $?

forge test \
  --match-contract LockClaimHistoricalStartPOC \
  --match-test test_Diagnostic_ReadOnlyDeploymentState \
  -vvvv
