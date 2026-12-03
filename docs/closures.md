# Closures

Most hunts find nothing. If "nothing found" is stored the same way whether the
telemetry was there or not, your hunt history overstates what you have tested.
So the model does not choose how a hunt closes. It submits three facts and
code decides.

## The five closures

| Closure | Meaning | Counts as tested coverage |
|---|---|---|
| `closed_findings` | The hunt confirmed malicious activity, an authorised test or a policy violation. | yes |
| `closed_negative` | Nothing found, the positive control passed, and the hunter says the hypothesis was fully tested. | yes |
| `blocked_telemetry` | Nothing found, but the data could not answer the question: the control was empty or sparse, or the hunt tested only a proxy. | no |
| `negative_unverified` | Nothing found, and the control could not be evaluated (missing, malformed, timed out). | no |
| `unfeasible` | The hunt ran out of turns or time before it could submit. | no |

`negative_unverified` exists to keep "the control could not be run" apart from
"the control ran and the telemetry is not there". Without it, a query timeout
raises a logging gap that does not exist.

Only `closed_findings` and `closed_negative` count when you report which
techniques you have tested.

## The three inputs

| Input | Who sets it | Values |
|---|---|---|
| `finding` | the model | `true`, `false` |
| control result | code, by running the model's `control_query` ([positive-control.md](positive-control.md)) | `passed`, `zero`, `sparse`, or not evaluated |
| `hypothesis_coverage` | the model, required on a negative | `tested`, `partly_tested`, `untested` |

## The decision

```
def closure_for(finding, control, coverage):
    if finding is True:
        return "closed_findings"
    if control in ("zero", "sparse"):
        return "blocked_telemetry"
    if control == "passed":
        if coverage == "tested":
            return "closed_negative"
        if coverage in ("partly_tested", "untested"):
            return "blocked_telemetry"
    return "negative_unverified"
```

`unfeasible` is set by the runner, outside this function, when the session
ends without a submission.

A finding always wins. A positive needs no control.

## Why coverage is a separate input

The control proves the data you queried was present. It does not prove that
data could show the behaviour. We learned this from a hunt for account changes
in one audit log. That log was not collected, so the hunter queried a
neighbouring log on the same platform. The control passed for the full window
and the hunt closed as a tested negative. It had tested nothing.

`hypothesis_coverage` asks the model to judge its queries against the
hypothesis. It is a self-report, so guard it:

- Require it on every negative.
- If the model sets `tested` and also lists telemetry gaps, send the
  submission back once and ask which it is.
- Anything but `tested` requires a named gap in `telemetry_gaps`.

## Sending a submission back

Hold a submission and return it to the model, once each, when:

- `finding` is false and no query returned;
- `finding` is false and there is no control, the control is malformed, or its
  source selector appears in no query the hunt ran;
- `finding` is false and `hypothesis_coverage` is missing or contradicts the
  listed gaps.

One return per reason. After that, accept the submission and let the closure
record what is missing. An agent that can be sent back forever will eventually
say whatever passes.
