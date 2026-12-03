# Hooking up your environment

This repo ships prompts, specs and schemas. You supply the runtime. This page
lists what you need and where each piece plugs in.

## What you supply

| Piece | Used for | Minimum |
|---|---|---|
| **An agent runtime** | Runs a model in a tool loop with a turn and time budget | Any framework that supports tool use and a required final tool call |
| **A query tool** | The hunter's queries and the positive control | Read-only credentials, a per-query timeout, a result cap, and a way to run a count |
| **Log-source references** | Field names and example queries per source | One document per source, loadable by name |
| **A hunt store** | Hunts, queries, gaps, hypotheses, runs | Any database. See [schemas/tables.sql](../schemas/tables.sql) |
| **A past-hunt search** | Dedup and prior knowledge | Text search over the hunt store |
| **Rule repositories with technique tags** | Coverage gaps | A required ATT&CK technique field on every rule |
| **An intel feed** | Generator input and coverage gaps | Articles with a relevance score and technique tags |
| **A review surface** | People read findings, proposed rules and gaps | A page, a ticket queue or a channel |
| **A scheduler and a queue** | The loop | A cron trigger and a queue with concurrency of one |

You can start with the first four. That gives you hunts on request with honest
closures. Add the rest in the order in [closed-loop.md](closed-loop.md).

## Prompt placeholders

### prompts/hunter.md

| Placeholder | Replace with |
|---|---|
| `{{TEAM}}` | Who the hunter works for |
| `{{QUERY_PLATFORMS}}` | The platforms it can query |
| `{{REPUTATION_TOOL}}` | Your indicator-reputation tool's name |
| `{{LOG_SOURCE_DOCS_TOOL}}` | The tool that loads a log source's field reference |
| `{{LOG_SOURCES}}` | The canonical names of your log sources, grouped by kind |
| `{{SENSOR_COVERAGE_NOTE}}` | Which sensors cover which hosts, if more than one. Delete the section if you have one. |

Add a short section on your query language's sharp edges. Every platform has
a handful of mistakes a model makes repeatedly (duration formats, operator
placement, case sensitivity). Collect them from failed queries in your query
audit and put them in the prompt.

### prompts/hypothesis-generator.md

| Placeholder | Replace with |
|---|---|
| `{{QUERY_PLATFORMS}}` | The platforms the hunter can query |
| `{{RULE_SEARCH_TOOL}}` | The tool that searches your deployed rules |

### Schemas

Both schemas have a `REPLACE_WITH_YOUR_LOG_SOURCE_NAMES` enum. Fill it with
the same closed list in both. A closed list is what lets you group hunts and
gaps by source later.

## The tools the hunter needs

| Tool | Notes |
|---|---|
| Query tools, one per platform | Read-only. Return counts or capped rows. Report `running` for long jobs and offer a fetch-result tool. |
| Log-source docs loader | Returns the field reference for a named source |
| `search_past_hunts` | Returns matching hunts with their conclusion, lessons and gaps |
| Rule search | Lists deployed rules by name or technique |
| Indicator reputation | So the model never needs to touch an indicator directly |
| `submit_hunt_findings` | The terminal tool. [schemas/hunt-findings.json](../schemas/hunt-findings.json) |

Give it no tool that writes anywhere and no tool that opens a URL.

## What your code does around the model

These are the parts that must be code. Each is specified in `docs/`.

1. **On submission of a negative**, validate and run the control, then decide
   the closure. [positive-control.md](positive-control.md),
   [closures.md](closures.md).
2. **Hold a submission once** per fixable problem and return it to the model.
3. **After the hunt**, build the query audit and the gap rows from the
   session's tool-call record. Do not ask the model what it ran.
4. **Before a generator run**, count the review queues and pause if any is
   over its limit. [closed-loop.md](closed-loop.md).
5. **Compute coverage gaps** from the rule repositories, intel and recent
   closures, and pass them to the generator. [coverage-gaps.md](coverage-gaps.md).
6. **After a generator run**, drop exact repeats by key and near repeats by
   similarity, then store everything including the duplicates.
7. **If auto-approval is on**, start the proposals that qualify, one hunt at a
   time.
8. **When a hunt closes with findings**, tell a person.

## Treat outside text as data

Intel articles, case descriptions and log content all reach the model. Fence
each block with markers that carry a random tag generated per run, tell the
model that only the matching pair delimits the block, and put the requester's
own instructions above the opening marker. The hunter prompt already says how
to read such a block. Your code has to build it that way.

## A first test

1. Pick a behaviour you know is absent and a log source you know is healthy.
   The hunt should close `closed_negative`.
2. Run the same hunt against a source you know is not collected. It should
   close `blocked_telemetry` and open a gap.
3. Run a hunt whose only available data is a proxy for the hypothesis. It
   should close `blocked_telemetry` with coverage `partly_tested`.
4. Break the control query on purpose. The hunt should be sent back once and
   then close `negative_unverified`.

If any of these closes as a tested negative, fix that before you run anything
on a schedule.
