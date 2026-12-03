# autonomous-threat-hunting

<p align="center">
  <img src="assets/banner.webp" alt="A robot scanning a network of hosts with a radar sweep" width="100%">
</p>

Prompts, specs and schemas for a threat hunting agent that proposes its own
hunts, runs them, and tells you honestly what each one tested.

It ships **no code**: two prompts, two tool schemas, reference tables and the
rules your own code needs to enforce around the model. Bring your own agent
runtime, SIEM, store and review surface.

## The idea

Most hunts find nothing. The useful question is what that nothing means. An
empty result from a log source that is dark looks exactly like an empty result
from a healthy one, and an agent will report both as "no evidence found".

This harness does not let the model decide how a hunt closes. The model
submits a verdict, a **positive control** (its hunt query with the
discriminator removed) and a statement of how much of the hypothesis its
queries could answer. Code runs the control and picks one of five closures.
Only two of them count as tested coverage.

```
hunt    = telemetry selector AND discriminator
control = telemetry selector
```

Everything else in the repo builds on that: a generator that proposes hunts
from coverage gaps and is refused without a discriminator, a telemetry-gap
register filled by hunts that could not see, and a closed loop that stops
itself when human review falls behind.

## How it fits together

```
intel ─┐
gaps  ─┼─▶ generator ─▶ dedup ─▶ hunt (one at a time) ─▶ control ─▶ closure
hunts ─┘       ▲                                                      │
               │                                                      ▼
        backpressure ◀──────── people review: findings · proposed rules · telemetry gaps
```

## What is in here

| | |
|---|---|
| [prompts/hunter.md](prompts/hunter.md) | System prompt for the hunt agent |
| [prompts/hypothesis-generator.md](prompts/hypothesis-generator.md) | System prompt for the generator |
| [schemas/hunt-findings.json](schemas/hunt-findings.json) | The hunter's terminal tool |
| [schemas/hypothesis.json](schemas/hypothesis.json) | The generator's terminal tool |
| [schemas/tables.sql](schemas/tables.sql) | Reference tables for hunts, queries, gaps, hypotheses and runs |
| [docs/closures.md](docs/closures.md) | The five closures and the decision that picks one |
| [docs/positive-control.md](docs/positive-control.md) | How the control is validated and run, and the window ladder |
| [docs/coverage-gaps.md](docs/coverage-gaps.md) | Defining gaps from your rule repositories, and dropping repeat proposals |
| [docs/closed-loop.md](docs/closed-loop.md) | Backpressure, auto-approval and what the agent cannot do |
| [docs/hooking-up.md](docs/hooking-up.md) | What you supply, the placeholders, and a first test |

## Start here

1. Read [docs/closures.md](docs/closures.md). It is one page and the rest
   follows from it.
2. Follow [docs/hooking-up.md](docs/hooking-up.md) to wire the hunter prompt
   and the findings schema into your agent runtime.
3. Implement the control check and `closure_for` in your own code.
4. Run the four test hunts at the end of the hook-up guide.

Add the generator, coverage gaps and the closed loop after that, in the order
[docs/closed-loop.md](docs/closed-loop.md) gives.

## What this is not

- **Not a runnable agent.** There is no runtime, no query client and no
  deploy. The parts that depend on your SIEM and your store are yours.
- **Not autonomous response.** The agent is read-only. It cannot open a case,
  merge a rule or change anything. It drafts and reports. People decide.
- **Not tuned for you.** The numbers in the docs (80% of days, 0.8 and 0.5
  similarity, the queue limits) are what we run. Measure your own.

## Related

- [detection-agent-harness](https://github.com/tresscross/detection-agent-harness):
  the detection engineering lifecycle as a skill suite. The hunter's
  `suggested_detection_rule` is meant to feed a builder like it.
- Write-ups at [tresscross.blog](https://tresscross.blog).

## License

Apache-2.0. See [LICENSE](LICENSE).
