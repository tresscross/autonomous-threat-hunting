# The closed loop

In a closed loop the generator's proposals start as hunts without anyone
approving them. People review what comes out: findings, proposed detection
rules and telemetry gaps. This page covers what makes that safe to switch on.

## The loop

```
schedule ─▶ backpressure check ─▶ generator ─▶ dedup ─▶ hunt queue (one at a time)
                 ▲                                            │
                 │                                            ▼
          review queues ◀── findings, proposed rules, gaps ◀── hunt ─▶ control ─▶ closure
```

## Backpressure

The loop's output is human review work. The generator must stop when review
falls behind, or it buries the team in unread results.

Before each run, count the review queues. If any is over its limit, record the
run as `paused` with the reason and propose nothing.

| Queue | Our limit | Why |
|---|---|---|
| Proposals waiting for a person | 20 | Only fills when proposals are held |
| Findings not yet reviewed | 10 | An unreviewed finding may be a live compromise. Keep this low. |
| Proposed detections not yet triaged | 150 | Each hunt produces about one |
| Hunts queued or running | 3 | New proposals should reflect finished hunts |

Record paused runs. "Nothing proposed today" should always have a stated
reason a person can read.

A manual "generate now" should respect the same limits unless the person
explicitly forces it.

## What starts on its own

A proposal starts as a hunt without approval when all hold:

- auto-approval is on (one flag, in code, off by default);
- the proposal is `proposed`, not `duplicate`;
- it does not resemble an earlier hunt (the 0.5 to 0.8 band is held);
- the backpressure check passed for this run.

Record who started it. Use a fixed hunter name for the agent so you can always
separate hunts a person asked for from hunts the loop started.

## One hunt at a time

Run hunts through a queue with a concurrency of one. Hunts share your SIEM's
query quota with your analysts and your detections. Raise proposal volume and
schedule frequency before you raise hunt concurrency.

Inside a hunt, cap concurrent queries too, and admit a partial batch when the
cap is nearly reached. In our first runs, ten of fifteen failed queries were
refused by our own four-job limit and not by the SIEM.

## What the agent cannot do

Enforce these in the tools you give it, not in the prompt.

- It cannot change state anywhere: no containment, no account changes.
- It cannot open or close a case.
- It cannot merge or deploy a detection rule. It drafts one. A person merges.
- It cannot mark its own negative as tested. Code runs the control and decides
  the closure.
- It cannot fetch or resolve an indicator from intel.

## When a hunt finds something

A finding is the one output that cannot wait in a queue. At minimum, post a
message to the channel your team watches when a hunt closes
`closed_findings`, separate from any routine "hunt finished" notice. Say in
the message that the finding has not been reviewed by a person.

Opening a case automatically is a reasonable next step. We started with the
message.

## Switch it on last

Order we would repeat:

1. Hunts on request, with the control and closures.
2. Query audit and the telemetry-gap register.
3. The generator, with every proposal waiting for approval.
4. Coverage gaps as a generator input.
5. Metrics.
6. Auto-approval.

Run step 3 until you would have approved nearly everything it proposed. The
loop is only as good as the proposals you stopped reading.

## What to measure

- Closures per week, by type. A rising share of `blocked_telemetry` is a
  logging problem, not a hunting problem.
- Techniques in scope, with a rule, and tested by a hunt.
- Open telemetry gaps and their age.
- Generator runs: generated, paused (and why), failed.
- Cost per hunt. Ours is a few dollars at list prices, most of it the hunt
  itself.

Check the scheduled path, not only the manual one. Our first scheduled run
failed silently on a condition the manual path never reached.
