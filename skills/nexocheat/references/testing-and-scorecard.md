# Automated Testing and Security Scorecard

## Safe test rules
- Use isolated fixtures, mocks, temporary databases, or a local test resource.
- Never target public servers, live player sessions, production databases, or live webhooks without explicit authorization.
- Do not grant real items/money or run destructive SQL as a test.
- Test both rejection paths and valid gameplay paths.
- Label static analysis separately from runtime-tested behavior.

## Minimum test matrix
| Area | Negative test | Positive regression test |
|---|---|---|
| Payload | malformed type, missing field, out-of-range | valid expected payload |
| Permissions | wrong job/gang/rank/ACE | authorized player |
| Economy | client-supplied price/reward tampering | server-derived price/reward |
| Rate limit | burst/repeated request | normal user cadence |
| Replay | duplicate one-time request | first request succeeds |
| State | wrong state/ownership/distance | valid state and target |
| Honeypot | decoy invoked, no business side effect | ordinary gameplay never calls decoy |
| SQL | malformed input | parameterized expected query |
| NUI | forged UI message | normal UI flow still works |

## Scorecard rubric
Prefer reporting counts and severity rather than a single opaque score:
- Critical: direct unauthorized money/item/permission/state mutation, secret exposure, or exploitable arbitrary execution.
- High: sensitive action lacks effective authorization/validation, replay/transaction flaw with meaningful impact.
- Medium: incomplete validation, abuse/rate-limit weakness, unsafe logging/config exposure with limited impact.
- Low: defense-in-depth, observability, or maintainability issue with limited direct exploit impact.

Always show:
- critical/high unresolved findings separately;
- number of sensitive entry points identified and protected;
- tests passed/failed/skipped/not run;
- confidence/limitations.

A numeric score, if used, must state its formula and must never override unresolved critical findings.
