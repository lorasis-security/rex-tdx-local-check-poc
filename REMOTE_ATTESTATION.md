# Extension: independent verification (not implemented)

The current `collect` and `verifyQuote` functions run in the same process. There is no remote verification endpoint, remote verdict or authorization feature.

To implement remote verification, move challenge generation, verification and policy to an independently operated relying party. Keep `collect` in the guest. A remote verifier should issue an unpredictable one-use challenge scoped to the intended session/request, enforce its own time window, and atomically consume it. Receive a bounded quote over an authenticated channel; validate the exact returned evidence against the issued challenge and current endorsements. Do not accept a guest's local verdict.

The relying party, not the guest, owns the approved measurements, trust roots, clock, TCB/debug policy and trusted verifier configuration. To associate a result with a Rex connection, also bind the intended endpoint key to the evidence and verify possession on the actual connection. A public key named in a quote doesn't guarantee that its private key couldn't be copied or relayed.

Treat unavailable or stale collateral, failed authentication, policy mismatch, replay or lost session binding as non-success. Keep local vs. remote labels distinct. Even a successful remote platform check alone does not prove what a command executed or whether its output is correct.
