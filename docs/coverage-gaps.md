# Coverage gaps, proposals and duplicates

The generator proposes hunts from three inputs: recent intel, follow-ups from
earlier hunts, and coverage gaps. This page defines a coverage gap and the
rules that keep the generator from repeating itself.

## A coverage gap

You do not need a curated technique list. Your rule repositories and your
intel feed are enough.

A technique is a coverage gap when all three hold:

1. **Intel names it.** An article your feed scored as relevant in the last 30
   days is tagged with the technique.
2. **No rule covers it.** No active rule in any of your rule repositories is
   tagged with that exact technique id.
3. **No hunt tested it.** No hunt in the last 90 days that names the technique
   closed as `closed_findings` or `closed_negative`. A hunt that closed
   `blocked_telemetry`, `negative_unverified` or `unfeasible` did not test it.

Rank gaps by how many articles name the technique and pass the top 25 to the
generator. With each, pass a few article titles and any rules tagged with the
same parent technique. Those rules do not close the gap, but the model should
read their names before proposing.

This only works if rules carry technique tags. If one of your repositories
does not require them, fix that first: make the tag a required field and fail
validation without it. Reading techniques out of free-text descriptions misses
most rules.

### Measuring it

Snapshot rule coverage on every generator run: one row per technique and
repository. That gives three numbers worth tracking over time:

| | |
|---|---|
| Techniques in scope | named by relevant intel, or tagged on a rule |
| With a rule | at least one active rule tagged |
| Tested by a hunt | at least one hunt closed as tested in 90 days |

Expect "tested by a hunt" to be small at first. It is the honest number.

## What a proposal must carry

See [schemas/hypothesis.json](../schemas/hypothesis.json). The field that
matters most is `discriminator`: the field condition that separates the
malicious case from routine activity in the same telemetry. Refuse a proposal
without one. The hunt's positive control is the query with the discriminator
removed, so a proposal with no discriminator cannot be verified later.

Cap proposals per run. Ours is three. Zero is a valid result.

## Dropping repeats

A generator that reads the same intel twice proposes the same hunt twice. Two
checks, both in code.

**Exact repeat.** Derive a key from the technique, the sorted log sources and
the normalised title words. Derive the proposal's id from the key. The same
idea proposed again produces the same id and cannot be filed twice.

**Near repeat.** Score the proposal's title and hypothesis against the last 90
days of hunts and the backlog, using TF-IDF cosine similarity. Add each
accepted proposal to the corpus so later proposals in the same run are
compared with it.

| Score | What happens |
|---|---|
| 0.8 and above | Stored as `duplicate`, naming what it repeats. Not hunted. |
| 0.5 to 0.8 | Stored as `proposed`, naming what it resembles. Held for a person. It does not start on its own. |
| below 0.5 | New. |

Store duplicates. A reviewer should be able to see what was filtered and why.

Tune the thresholds on your own history. When we scored our analyst-written
hunts against each other, about a third had a near neighbour, which is why the
middle band is held and not dropped.
