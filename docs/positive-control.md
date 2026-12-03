# The positive control

A negative hunt is a coverage claim. An empty result from a source that is
dark, or from a field that is never populated, reads exactly like a clean one.
The positive control is the check that tells them apart.

## Definition

```
hunt    = telemetry selector AND discriminator
control = telemetry selector
```

The model submits the control with every negative: its main hunt query with
the discriminator and every exclusion removed, and no aggregation. It keeps
any plain field the hunt depends on being populated.

```
hunt    = source=edr event=process_start os=linux parent_name="nginx" command_line=/curl|wget/
control = source=edr event=process_start os=linux
```

Code runs the control. The model never sees raw control events and cannot
mark its own control as passed.

## What code checks before running it

| Check | Fails as |
|---|---|
| A control was submitted | `missing` |
| It has a source selector, and sensor telemetry names an event type | `invalid` |
| Its source selector appears in at least one query the hunt ran | `unrelated` |

All three are fixable by the model, so the submission is sent back once.

## Running it

Two read-only aggregates, never raw events.

1. **A timed one-day count.** It shows whether anything is there and how
   expensive the stream is.
2. **A per-day count over the window**, using the query language's own time
   bucketing.

The control passes when events appear on at least 80% of the days in the
window. Fewer is `sparse`. None is `zero`.

Use the platform's bucketing function for the per-day count. Our first version
formatted each event's timestamp to a date string and grouped by it. That
query timed out on streams the bucketing function counted in seconds.

## The window ladder

The window to verify is the one the negative claims (`control_window_days`,
default 30, capped at 90). Heavy streams cannot always be counted that far
back inside one tool call, so step down:

1. **The claimed window**, when its cost projected from the timed one-day
   count fits the query timeout.
2. **Seven days**, when the claimed window does not fit or times out. If the
   week comes back fast, the claimed window gets one more attempt.
3. **One day**, from the probe itself.
4. **One hour**, only when the one-day count itself times out.

Record the window actually measured beside the window claimed. A control that
verified one day of a thirty-day claim is not the same as one that verified
thirty, and a reviewer should be able to see which they got.

Two things we got wrong first:

- We sized the window against a fraction of the timeout and never retried. A
  probe that ran a few seconds slow verified one day of the thirty claimed, on
  a source whose thirty days count in under a minute. The second attempt in
  step 2 fixes that.
- We tried projecting a day's cost from a one-hour count. The hour's time said
  nothing about the day's. The hour is now only a fallback after a timeout,
  and it shows that events are arriving now, not that the feed held across the
  window.

## Budgets

Bound the whole check so a submission never holds the hunt longer than one
tool call may. Ours:

| Step | Timeout |
|---|---|
| one-day probe | 45 s |
| one-hour fallback | 45 s |
| per-day count | 120 s |
| the whole check | 180 s |

A timeout or an exhausted budget is `error` or `skipped`. Neither is a
telemetry gap. Both close the hunt as `negative_unverified`.

## What the result feeds

| Control status | Closure on a negative |
|---|---|
| `passed` | `closed_negative` if coverage is `tested`, else `blocked_telemetry` |
| `zero`, `sparse` | `blocked_telemetry`, and a row in the telemetry-gap register |
| `missing`, `invalid`, `unrelated` (after one return) | `negative_unverified` |
| `error`, `skipped` | `negative_unverified` |

See [closures.md](closures.md).

## A known limit

The control shows the events were there. It does not show the discriminator's
field was populated on them. A hunt that keys on a command-line field passes
its control even if that field is empty on half the hosts. Keeping the field
in the control as a presence test (`command_line=*`) narrows this, and
`hypothesis_coverage` covers the rest by self-report. We have not closed it in
code.
