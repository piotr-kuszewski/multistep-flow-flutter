# Card request: backend contract

The envelope, the calls, the rules (validation, rewind, idempotency,
completion) and the error codes are those of
[docs/BACKEND_GUIDE.md](../../../docs/BACKEND_GUIDE.md). This file only
specifies what is particular to the card request flow.
`FakeCardRequestBackend` (`card_request_data`) implements it in memory and
`FakeCardRequestHttpAdapter` puts it behind a dio `HttpClientAdapter`;
`CardRequestApi` (retrofit), `RetrofitFlowTransport` and
`cardRequestStepCodecs()` (through the `*Dto` classes) are its client side.

## Base path

`/card-requests`, so Start is `POST /card-requests`, Submit is
`POST /card-requests/{flowId}/submit`, and so on. `params` of Start is not
used. The only command is `next`; any other is answered with
`UNKNOWN_COMMAND`.

## Step types

Order: `SELECT_CARD` -> `PERSONAL_DATA` -> (`EMPLOYMENT_DETAILS`, premium card
only) -> `REVIEW_TERMS` -> `DECISION` -> completed.

Fields not listed for a type are not sent. Money amounts are whole numbers.

### `SELECT_CARD`

```json
{
  "payload": { "offers": [
    { "id": "standard", "name": "Standard Card", "description": "...",
      "creditLimit": 2000, "monthlyFee": 0 },
    { "id": "premium", "name": "Premium Card", "description": "...",
      "creditLimit": 10000, "monthlyFee": 15 } ] },
  "input": { "offerId": "standard" }
}
```

No `validation`. An unknown or missing `offerId` answers the same step again.

### `PERSONAL_DATA`

```json
{
  "input": { "fullName": "Ada Lovelace", "monthlyIncome": 5000 },
  "validation": {
    "fullName": "Full name is required.",
    "monthlyIncome": "Income must be greater than zero."
  }
}
```

No `payload`. `validation` has a key only for a field with a problem. It is
sent when the trimmed name is empty or `monthlyIncome <= 0`, and then the step
is answered again with the submitted `input`.

### `EMPLOYMENT_DETAILS` (premium card only)

```json
{
  "input": { "employer": "ACME", "yearsEmployed": 4 },
  "validation": { "employer": "Enter your employer" }
}
```

No `payload`. `validation` is sent when `employer` is blank.

### `REVIEW_TERMS`

```json
{
  "payload": { "cardName": "Premium Card", "creditLimit": 10000, "monthlyFee": 15 },
  "input": { "accepted": true }
}
```

No `validation`. Not accepted answers the same step again.

### `DECISION`

```json
{ "payload": { "approved": false, "reason": "A monthly income of at least 3000 is required for the Standard Card." } }
```

`payload` is `{ "approved": true, "creditLimit": 2000 }` when approved. No
`input`, no `validation`. Submitting it with `next` completes the flow.

## Branching

| from | rule |
|---|---|
| `SELECT_CARD` | a known `offerId`: `PERSONAL_DATA` |
| `PERSONAL_DATA` | no problems: `EMPLOYMENT_DETAILS` if the selected card is `premium`, otherwise `REVIEW_TERMS` |
| `EMPLOYMENT_DETAILS` | `employer` not blank: `REVIEW_TERMS` |
| `REVIEW_TERMS` | `accepted` is `true`: `DECISION` |
| `DECISION` | `COMPLETED` |

The selection and the income are read from the stored `input` of the
`SELECT_CARD` and `PERSONAL_DATA` steps, so a rewind to `SELECT_CARD` with
another card leads to the other branch.

After a rewind, a new `PERSONAL_DATA` or `EMPLOYMENT_DETAILS` step is
prefilled with the input of the dropped step of that type. `REVIEW_TERMS` is
never prefilled: the terms are accepted anew.

## Decision

Approved when `monthlyIncome >= 3000` (standard) or `>= 8000` (premium), with
the card's `creditLimit`; otherwise declined with a `reason`.

## Result

```json
{ "flowId": "flow-1", "status": "COMPLETED",
  "result": { "approved": true, "creditLimit": 2000 } }
```

`result` is the payload of the `DECISION` step; on a decline it has
`approved: false` and `reason`.

## The fake backend

Besides the contract it has `latency` (default 500 ms, every call),
`failNextCall` (the next call, whatever the operation, fails once with
`TEMPORARY_FAILURE`, status 503, retryable) and `callLog`, the operations it received
(`start`, `submit`, `back`, `cancel`). `back` is implemented for completeness;
the app keeps the history and never calls it.
