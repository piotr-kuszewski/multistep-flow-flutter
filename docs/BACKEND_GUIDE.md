# Backend guide: driving a multi-step flow

This guide is for backend teams that implement a process (onboarding, a card
request, a loan application) whose steps the mobile app renders with the
Multistep Flow library.

## Who does what

- **The backend owns the process.** It decides which step comes next, keeps
  the history of steps and validates everything.
- **The app renders the step it is given.** It collects the user's input for
  that step and sends it back with a command. It never decides what the next
  step is.
- **Going back is free.** The app lets the user walk back through the history
  without calling the backend. The backend finds out when the user continues
  from an earlier step (see [Rewind](#rewind-continuing-from-an-earlier-step)).
- **The app keeps nothing between launches.** If the app is killed, the flow
  is gone on the device. Whether the user can resume is a backend/product
  decision outside this contract.

## The response envelope

Every successful call returns the same shape: the whole flow as the backend
sees it now.

```json
{
  "flowId": "9f1c7a52",
  "status": "ACTIVE",
  "steps": [
    {
      "id": "s-1",
      "type": "SELECT_CARD",
      "payload": { "offers": [ { "id": "standard", "name": "Standard" } ] },
      "input": { "offerId": "standard" }
    },
    {
      "id": "s-2",
      "type": "PERSONAL_DATA",
      "input": { "fullName": "", "monthlyIncome": 0 },
      "validation": { "fullName": "Enter your full name" }
    }
  ]
}
```

| Field | Required | Meaning |
|---|---|---|
| `flowId` | yes | Identifies this run of the flow. |
| `status` | yes | `ACTIVE` or `COMPLETED`. |
| `steps` | when `ACTIVE` | The history, oldest first. **The last element is the current step.** |
| `result` | optional, when `COMPLETED` | Whatever the app needs to know about the outcome. |
| `canGoBack` | optional | Only for backends that do not return the history, see [Without history](#variant-without-history). |

A step object:

| Field | Required | Meaning |
|---|---|---|
| `id` | yes | Identifies this step **instance**. Unique within the flow, never reused, and stable for as long as the step stays in the history. |
| `type` | yes | The kind of step, e.g. `PERSONAL_DATA`. The app has one screen per type. |
| `payload` | per type | Read-only data the screen needs (offers, terms, texts, limits). |
| `input` | per type | What the user entered on this step, as the backend has it stored. Omit or `null` if nothing yet. May be prefilled. |
| `validation` | per type | Problems with `input` found by the backend. Omit or `null` when there are none. |

The shapes of `payload`, `input` and `validation` are agreed per step type.
Everything else in the envelope is fixed.

## Calls

All calls are `POST` with a JSON body, relative to the base URL of the flow
(for example `/flows/card-request`).

| Call | Path | Body |
|---|---|---|
| Start | `/` | `{ "transactionId": "...", "params": { ... } }` (`params` optional) |
| Submit | `/{flowId}/submit` | `{ "stepId": "...", "stepType": "...", "command": "next", "input": { ... }, "transactionId": "..." }` |
| Cancel | `/{flowId}/cancel` | none |
| Back | `/{flowId}/back` | `{ "transactionId": "..." }` (only [without history](#variant-without-history)) |

Start, Submit and Back answer with the envelope. Cancel answers with any 2xx;
the app does not wait for it.

### Submit

- `stepId` is the `id` of the step the user acted on.
- `stepType` repeats that step's `type` as a sanity check.
- `command` says what the user did. The default is `next`. Agree further
  commands per step type when a screen has more than one action (for example
  `resendCode`, `skip`).
- `input` is the user's input for that step, in the agreed shape.

Store `input` on the step, validate it, decide, and answer with the new
envelope.

## Rules

### Validation problems are not errors

If the input is not acceptable, answer `200` with the **same current step**
(same `id`), the submitted `input`, and `validation` describing the problems.
Do not add a step. The app stays on the screen and shows the messages.

Use HTTP errors only when the call itself failed.

### Rewind: continuing from an earlier step

The user can go back any number of steps in the app without a backend call.
So a Submit can arrive with a `stepId` that is not the last step.

When that happens:

1. Find the step with that `id` in the history. If it does not exist, answer
   `STEP_NOT_FOUND`.
2. Drop every step after it.
3. Continue as for any Submit: store the new `input` on that step, decide the
   next step, answer with the envelope.

The next step may differ from last time, because the input may have changed
(another card selected leads to a different branch).

You may keep the input of dropped steps aside and use it to prefill `input`
when the user reaches a step of the same type again. New step instances
always get new ids.

### Return the full history, including inputs

The app replaces its history with `steps` from every answer. Return every
step with the `input` you have stored, so that screens the user goes back to
show what they entered. Do not include secrets in `input` (see below).

### Idempotency

Every Start, Submit and Back carries a `transactionId` generated by the app.
When the app retries after a timeout or a lost connection, it sends the same
request with the **same** `transactionId`.

If you have already processed a `transactionId` for that flow, return the
answer you gave the first time and do not apply the command again. Keep
processed ids for at least the lifetime of the flow.

### One request at a time

The app sends at most one request per flow at a time and waits for the
answer. Still, serialise processing per `flowId`; a concurrent request can be
answered with `FLOW_BUSY`.

### Completing and cancelling

- When the process is finished, answer `{"flowId": "...", "status": "COMPLETED", "result": { ... }}`.
  The app closes the flow. A final screen that the user must see (a decision,
  a confirmation) is an ordinary step; completion follows when the user
  confirms it.
- Cancel means the user abandoned the flow. Clean up as you see fit. Later
  calls for that flow may be answered with `FLOW_NOT_FOUND`.

### Errors

Answer a failed call with a non-2xx status and this body:

```json
{ "code": "FLOW_EXPIRED", "message": "The application has expired.", "retryable": false }
```

`retryable` tells the app whether to offer "Try again" (same request, same
`transactionId`) or only to report the problem.

| Code | Status | Retryable | When |
|---|---|---|---|
| `FLOW_NOT_FOUND` | 404 | no | Unknown or cancelled `flowId`. |
| `STEP_NOT_FOUND` | 409 | no | `stepId` is not in the history. |
| `STEP_TYPE_MISMATCH` | 409 | no | `stepType` does not match the step with that id. |
| `UNKNOWN_COMMAND` | 400 | no | The step type has no such command. |
| `FLOW_EXPIRED` | 410 | no | The flow timed out on the backend. |
| `FLOW_BUSY` | 409 | yes | Another request for the flow is being processed. |
| `TEMPORARY_FAILURE` | 503 | yes | A dependency is down; trying again may work. |

Timeouts, 5xx without a body and network failures are treated as retryable by
the app.

### Step types and app versions

An app can only show step types it knows. If it receives an unknown `type`
it reports an error that cannot be retried and the user is stuck.

- Never send a new step type to app versions that predate it. Have the app
  send its version (a header) and choose the flow definition accordingly.
- Adding optional fields to `payload`, `input` or `validation` is safe.
  Removing or renaming fields is a breaking change.

### Security

- Treat everything from the app as untrusted. Validate `input` on every
  Submit, including after a rewind, even though the app also validates
  locally for instant feedback.
- Check on every call that the flow belongs to the authenticated user.
- Do not echo secrets (passwords, full card numbers, one-time codes) back in
  `input`. Return a masked or empty value for such fields.

### Performance

The user waits for each Submit with a spinner on the button, so:

- Put everything the next screen needs into the step's `payload`. A screen
  should not need a second call to render.
- Keep Submit fast (aim for well under one second). If a decision takes
  longer, return a "processing" step type and agree with the app team how it
  is polled.

## Variant: without history

If the backend cannot return the history, return only the current step in
`steps` and set `canGoBack` to say whether stepping back is possible. The app
then calls **Back** when the user goes back, and waits for the answer.

This costs a round trip for every back navigation and is noticeably slower
for the user. Prefer the full history.

## Worked example: card request

Step types: `SELECT_CARD` → `PERSONAL_DATA` → (`EMPLOYMENT_DETAILS`, premium
card only) → `REVIEW_TERMS` → `DECISION`.

**1. Start**

```json
POST /flows/card-request
{ "transactionId": "t-1" }
```
```json
{ "flowId": "f-1", "status": "ACTIVE", "steps": [
  { "id": "s-1", "type": "SELECT_CARD",
    "payload": { "offers": [
      { "id": "standard", "name": "Standard", "creditLimit": 5000, "monthlyFee": 0 },
      { "id": "premium", "name": "Premium", "creditLimit": 20000, "monthlyFee": 15 } ] } }
] }
```

**2. The user picks the standard card**

```json
POST /flows/card-request/f-1/submit
{ "stepId": "s-1", "stepType": "SELECT_CARD", "command": "next",
  "input": { "offerId": "standard" }, "transactionId": "t-2" }
```
```json
{ "flowId": "f-1", "status": "ACTIVE", "steps": [
  { "id": "s-1", "type": "SELECT_CARD", "payload": { "offers": [ "..." ] },
    "input": { "offerId": "standard" } },
  { "id": "s-2", "type": "PERSONAL_DATA" }
] }
```

**3. Invalid personal data: same step, with validation**

```json
POST /flows/card-request/f-1/submit
{ "stepId": "s-2", "stepType": "PERSONAL_DATA", "command": "next",
  "input": { "fullName": "", "monthlyIncome": 4000 }, "transactionId": "t-3" }
```
```json
{ "flowId": "f-1", "status": "ACTIVE", "steps": [
  { "id": "s-1", "type": "SELECT_CARD", "payload": { "offers": [ "..." ] },
    "input": { "offerId": "standard" } },
  { "id": "s-2", "type": "PERSONAL_DATA",
    "input": { "fullName": "", "monthlyIncome": 4000 },
    "validation": { "fullName": "Enter your full name" } }
] }
```

**4. Valid personal data: on to the terms**

The answer's history is `s-1`, `s-2`, `s-3` (`REVIEW_TERMS` with the terms in
`payload`).

**5. Rewind: the user goes back twice and picks the premium card**

No call is made while the user goes back. Then:

```json
POST /flows/card-request/f-1/submit
{ "stepId": "s-1", "stepType": "SELECT_CARD", "command": "next",
  "input": { "offerId": "premium" }, "transactionId": "t-5" }
```

The backend drops `s-2` and `s-3`, stores the new input on `s-1` and
continues. It may prefill the new personal data step from what it kept:

```json
{ "flowId": "f-1", "status": "ACTIVE", "steps": [
  { "id": "s-1", "type": "SELECT_CARD", "payload": { "offers": [ "..." ] },
    "input": { "offerId": "premium" } },
  { "id": "s-4", "type": "PERSONAL_DATA",
    "input": { "fullName": "Jane Doe", "monthlyIncome": 4000 } }
] }
```

**6. Completion**

After the user confirms the `DECISION` step:

```json
{ "flowId": "f-1", "status": "COMPLETED",
  "result": { "approved": true, "creditLimit": 20000 } }
```

## Checklist

- [ ] Every answer is the envelope with the full history; the last step is current.
- [ ] Step ids are unique per instance, never reused, and stable while the step is in the history.
- [ ] Stored `input` is returned for every step; secrets are masked.
- [ ] Unacceptable input answers 200 with the same step and `validation`.
- [ ] Submit from an earlier step drops the later steps and continues.
- [ ] A repeated `transactionId` returns the first answer without side effects.
- [ ] Failed calls use the error body with a correct `retryable`.
- [ ] No step type is sent to an app version that does not know it.
- [ ] Input is validated server-side on every Submit and the flow is checked against the authenticated user.
