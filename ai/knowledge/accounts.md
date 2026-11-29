# Accounts and login
Last verified: 2026-11-29

## Summary

People sign up and log in with email and password. An account starts with no rights: the user
passes a mock identity step, asks for a right, and an admin decides in the web. Decisions:
`docs/decision/auth.md`, `docs/decision/product-direction.md`.

## Details

### Pages

| Page | URL |
|---|---|
| Sign up | `/accounts/registration/new` |
| Log in | `/accounts/session/new` |
| Log out | the button beside your name (`DELETE /accounts/session`) |
| Identity (mock) | `/accounts/identity` |
| My rights, and asking for one | `/accounts/rights` |
| Admin: requests waiting | `/admin/accounts/right_requests` |

### Code

- `User` (`app/models/user.rb`): email, display name, password digest, `admin`,
  `bidding_right_at`, `selling_right_at`. A right is the time it was granted; `bidding_right?` and
  `selling_right?` say whether the account holds it. Bidding asks through `BuyerStanding`.
- `Session` (`app/models/session.rb`): one row per logged-in browser, 14 days. The signed
  `session_id` cookie holds only its id.
- `Accounts::Authentication` (a concern on `ApplicationController`): `current_user`,
  `require_login`, logging in and out. Pages are public unless they call `require_login` or check
  a right.
- Identity: `User#verify_identity(full_name:, phone:)` saves both and sets `identity_verified_at`
  (kept on later edits). Nothing checks them. The pages inherit `Accounts::MemberBaseController`.
- Requests: `RightRequest` (`right_requests`; the column is `kind` because `right` is reserved in
  SQL). Ask and decide only through `Accounts::RightRequests` (`submit!`, `approve!`, `reject!`):
  it holds the rules, locks the rows and writes the audit rows. `waiting_count` feeds the menu.
- Admin pages: `Admin::Accounts::RightRequestsController`. Inside `module Admin`, write
  `::Accounts::...`, because `Accounts` alone means `Admin::Accounts` there.
- Text is in `config/locales/accounts.th.yml`; these pages run in the `:th` locale.

### Sample accounts (development and test)

`bin/rails db:seed` creates the people in `db/sample_users.yml` (admins 1 and 2, sellers 11 and
12, buyers 21 to 26), for example `admin-a@example.test` and `buyer-a@example.test`. Their
password is `SAMPLE_USER_PASSWORD` from your `.env`; if it is empty the seed makes one up and
prints it once. Setting the variable and seeding again changes it. Accounts that hold a right are
identity verified, and the seed leaves one bidding request from seller A waiting. Tests use the
same people through `test/fixtures/users.yml` and log in with `login(id)`.

### Production

There is no sample account and no seeded admin. A person does this in the app service's console on
Railway (agents don't, unless asked). Open `bin/rails console`, then:

```ruby
require "io/console"
# The first admin. The password is typed at the prompt, so it stays out of the console history.
User.create!(email: "<email>", display_name: "<name>", admin: true,
  password: IO.console.getpass("password: "))

# Reset a forgotten password (no email is sent). It logs the person out everywhere.
User.find_by!(email: "<email>").update!(password: IO.console.getpass("new password: "))
```

#### Rights

An admin grants a right by approving the user's request at `/admin/accounts/right_requests`.
An admin account can't hold one.

There is no page for removing a right. A person does it in the console: run only the block you
mean, both of its change lines, because the audit row is the only record of the change.

Remove the bidding right. The person's next bid is refused; bids already made stay and still rank,
so check the results before approving an auction they bid in.

```ruby
user = User.find_by!(email: "<email>")
user.update!(bidding_right_at: nil)
AuditLog.record!(action: "user.bidding_right_removed", entity: user)
```

The selling right works the same way: use `selling_right_at` with the action
`user.selling_right_removed`. Without it the person can't list items at `/selling`
([`selling.md`](selling.md)) and their approved items are offered to no new auction.

### Limits

Login: 10 tries per 3 minutes per IP and 10 per 15 minutes per email. Sign-up: 10 per hour per
IP. The counters are in the web process's memory (one Puma process); a restart clears them.

Behind Railway `request.remote_ip` is the proxy, so production reads the visitor's address from the
`X-Real-IP` header (`config.x.client_ip_header`), for the limits and for `sessions.ip_address`.

## Gotchas

- A user named by a bidding record, or who has items or right requests, can't be deleted
  (foreign keys).
- A right held without a verified identity (granted in the console earlier) still counts.
- The `Started ... for <ip>` log lines still show the proxy. To check the limits count real
  visitors, look at `Session.last.ip_address` after logging in.
- On another host, set `config.x.client_ip_header` to a header that host overwrites, or to `nil`.
- A WebSocket keeps the identity it connected with; logout closes the person's connections.
- Integration tests clear the limit counters before each test
  (`test/test_helpers/session_test_helper.rb`).

## References

- `docs/decision/auth.md`, `docs/specs/2026-11-28-foundation-design.md`,
  `docs/specs/2026-11-29-rights-and-item-review-design.md`
