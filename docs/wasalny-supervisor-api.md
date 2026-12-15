# Wasalny supervisor API integration

The Flutter app uses mock complaints in debug builds unless an API URL is
configured. In remote mode it calls the following REST contract:

- `GET /api/v1/supervisor/wasalny/complaints`
- `POST /api/v1/supervisor/wasalny/complaints/{id}/escalation`
  with `{ "reason": "..." }`
- `POST /api/v1/supervisor/wasalny/complaints/{id}/resolution`
  with `{ "note": "..." }`
- `POST /api/v1/supervisor/wasalny/complaints/{id}/inspection`
  with `{ "notes": "..." }`

Every successful response must be JSON with a `data` property. The list route
returns `data` as an array; mutation routes return `data` as the updated
complaint object. Complaint fields use the camelCase names consumed by
`WasalnyComplaintModel`; status values are `under_review`,
`escalated_to_chief`, `action_taken_blocked`, and `resolved`. Malformed
responses and non-success HTTP statuses are surfaced as errors; there is no
mock data.

The complaints use the same Berwah API client as the rest of the app
(`ApiConsumer` registered as `berwah` in `injection_container.dart`), with the
signed-in account's token. There is no `API_BASE_URL` or `USE_MOCK_DATA`
setting any more.
