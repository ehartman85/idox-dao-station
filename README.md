# iDOX DAO Tooling Station

Modular Gno.land DAO governance and treasury firewall suite.

- `gno.land/p/edwin/dao` — Pure DAO station engine with pluggable `VoterGate` and `Executor`, plus Markdown & JSON `Render()` routes.
- `gno.land/p/edwin/guard` — Reusable treasury firewall (`MaxSinglePayout`, rolling `WindowSpendLimit`, `CooldownBlocks`, `Paused` circuit breaker).
- `gno.land/r/edwin/dao_station` — Live DAO Station realm wiring `p/edwin/dao` + `p/edwin/guard`.
