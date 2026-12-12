# Current Feature

<!-- Feature name and short description -->

**Home and login**: a public home page, and logging in and out with a username and password.

Mockups: [home](features/home/), [login](features/login/).

## Status

<!-- Not Started | In progress | Completed -->

In progress

## Goals

<!-- Goals and requirements -->

- [x] Home page at `/` matching the mockups, on desktop and phone
- [x] Light and dark themes, following the system until the visitor chooses one
- [x] English and French, chosen from the header and remembered in the session
- [x] `accounts` and `account_tokens` tables, with the constraints from the project overview
- [x] Login page at `/login` (`SessionLive.New`), submitted to `SessionController.create`
- [x] Wrong username or password, and suspended accounts, return to the login page with an error
- [x] Session token kept in the cookie, with only its hash in the database
- [x] Logout through `DELETE /logout`
- [x] Tests for the above, and `mix precommit` passes

## Notes

<!-- Any extra notes -->

- Registration is not part of this feature. `priv/repo/seeds.exs` creates a development account so that login can be tried.
- "Forgot your password?" is in the login mockup but is left out until `/forgot-password` exists.
- The overview gives `/` to "My tasks" for logged-in accounts. Until that page exists, login returns to the home page, which then shows the account name and a logout button.
- Sessions last 14 days. The overview does not give a duration.
- `lucide_icons` stays on 2.3, because 2.4 needs LiveView 1.2.

## History

<!-- Keep this updated. Earliest to latest -->
