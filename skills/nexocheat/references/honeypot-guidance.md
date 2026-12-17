# Honeypot / Canary Event Guidance

A honeypot event is a decoy network entry point with no business functionality. Its only purpose is to record that a client invoked a request that normal gameplay should never invoke.

## Safe implementation
- Choose decoy names that do not overlap legitimate events.
- Search the entire target resource to prove there are no normal callers.
- Register a server handler that only records telemetry.
- Never grant, remove, transfer, or reveal anything in the handler.
- Do not send secrets or useful server data back to the caller.
- Rate-limit alerts and persist minimal evidence.
- Mark logs clearly as suspicious, not conclusive.
- Keep an admin review path and configurable escalation policy.

## Important caveats
- The event name may be visible in client-delivered files by design; this does not make it a secret.
- A player may trigger it manually, by a cheat, by a mistaken script, or by a future code regression. Correlate with other evidence.
- It cannot identify the executor product/name.
- Do not automatically permanently ban a player on one canary event.
- Do not make decoy handlers mimic real rewards or return fake sensitive data; that creates unnecessary risk and can itself become an exploit surface.
