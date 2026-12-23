# Kisan database

PostgreSQL schema, access rules, seed data and tests. The agreement with the API is `docs/api-contract.md`.

## A database for tests, without Docker

Run `npm install` in this folder once. Then, from any Node test:

```js
import { startDatabase } from '../db/testing/start.mjs'; // path from your file

const db = await startDatabase({ port: 5545 }); // default 5544; use another port to run beside others
// db.apiUrl     connection string for kisan_api: what the API uses
// db.ownerUrl   connection string for the owner: only for test setup, such as making a request overdue
// await db.createDatabase('name')  another migrated database on the same server, returns { apiUrl, ownerUrl }
await db.stop(); // always, in a finally or an after hook
```

It starts a real PostgreSQL 17 in a temporary folder in about 6 seconds, migrated and seeded, and deletes it on `stop()`. By hand: `npm run start:test -- 5545` prints both addresses and runs until Ctrl+C.

## Migrations

| Variable | Meaning |
|---|---|
| `DATABASE_OWNER_URL` | Owner of the database. Needs `CREATEROLE`, not superuser. Never give this to the API |
| `KISAN_API_PASSWORD` | Password for `kisan_api`, at least 16 characters. Every run sets it, so this is also how to change it |

```
npm run migrate          # apply new migrations
npm run migrate:seed     # the same, then load the vegetables
npm test
```

Applied migrations are recorded in `migrations.applied`. The runner stops if an applied file was changed, removed, or a new file sorts before it. Add a new file instead.

## Taking down a listing

The Kisan team works as the owner, directly in the database:

```sql
update listings set status = 'hidden' where id = '...';
```

A trigger cancels the listing's waiting requests in the same transaction. Use the normal `READ COMMITTED` isolation; others are refused, because they could miss a request sent just before. To suspend people as well, do that first or in a separate transaction, so that it cannot deadlock with a request being sent.

## What the API must do

- Connect as `kisan_api`. Run each request in one `READ COMMITTED` transaction that starts with `select set_config('app.user_id', $1, true)`.
- **Commit when `otp_verify` or `session_rotate` gives null or no row.** A rollback would undo the count of wrong tries or the ended session.
- Business errors have SQLSTATE `P0001` and the contract's code as the message. Direct profile updates can also give `23514` (a value is not allowed): answer `validation_failed`.
- `get_listing` and `get_order` raise `not_found`; they never return nothing.
- `request_order` returns the same id for a retry, so the API cannot tell a retry from a new request by the result.
- `session_active` runs on every request and must be committed: the first sight of a new generation is written, and a rollback would leave the old refresh token working. Do it in its own short transaction, before the request's work.
- `photo_visible` needs no signed-in user.
- For lists, ask for `limit + 1` rows (51 at most) and pass the last shown row's `created_at` and `id` as the cursor. `created_at` has milliseconds only, so a JavaScript `Date` keeps it exact.
- Direct access is limited to: reading and updating the own profile (`full_name`, `district`, `municipality`, `language`), reading `produce_types`, reading own listings without position, and reading and deleting own `device_tokens`. Register push tokens with `app.register_device_token`; it raises `unauthenticated` if the session has ended or is not the caller's.
- Events for `notification_targets`: `requested` and `cancelled` go to the farmer; `accepted`, `declined`, `expired` and `completed` to the consumer. The event must be the order's present status. An order cancelled because its listing was hidden has only the event `listing_removed`, for the consumer.
- The job calls `take_hidden_orders` as well as `expire_orders`. Both return each order once, so send the messages after the commit.
- Never log a database error's `detail`: PostgreSQL can put the row's values, such as a phone number, in it.
