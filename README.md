# AIBit (AIBIT)

Minimal MVP repository for the AIBit (formerly AIBIT) smart contracts.

## What’s inside
- `src/AIBIT.sol` — ERC20-based token with mining schedule, halving, and maintenance fee.
- `src/AIAgentRegistry.sol` — AI-agent registry with registration bonus and access control.

## Status
- MVP code integrated
- Ready for testnet deployment & verification

## Quickstart (Foundry)
```bash
forge build
forge test
```

## Notes
- Treasury address and registry are constructor params.
- Mining is gated by registry registration.
- Registration bonus decays linearly over100 days.

## License
MIT
