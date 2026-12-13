# Current Feature

<!-- Feature name and short description -->

## Status

<!-- Not Started | In progress | Completed -->

## Goals

<!-- Goals and requirements -->

## Notes

<!-- Any extra notes -->

## History

<!-- Keep this updated. Earliest to latest -->

### Home and login (2026-12-12)

Public home page at `/`, and logging in and out with a username and password. Light and dark themes, English and French, and the `accounts` and `account_tokens` tables. Sessions last 14 days, with only the token's hash in the database.

- Left for later: registration, "Forgot your password?", and "My tasks" at `/`. Until that page exists, login returns to the home page.
- `priv/repo/seeds.exs` creates a development account.
- `lucide_icons` stays on 2.3, because 2.4 needs LiveView 1.2.

### Create workspace (2026-12-12)

Workspace list at `/workspaces` and a create form at `/workspaces/new`, inside a new layout for logged-in accounts: sidebar on desktop, navigation at the top on phones. Adds the `workspaces` table and the `Kairos.Workspaces` context. Sudo accounts see every workspace, admins see the ones they own, and both can create them. "Manage accounts" only appears for sudo accounts.

- Logged-out visitors go to the login page, then back to the page they wanted. Logging out closes the account's other open pages.
- `priv/repo/seeds.exs` creates one development account of each type.
- Left for later: viewing, updating, transferring and deleting a workspace, and a description field in the form.
- Waiting for projects: cards show 0 projects, and members of a project cannot see its workspace yet.
- Waiting for their pages: Dashboard, Projects, My tasks and Manage accounts have no link in the navigation. The project switcher and notification bell are left out of the header.

### Login to workspaces and shadcn select (2026-12-13)

Logging in now opens `/workspaces`, or the page the visitor wanted. Logged-in accounts that open `/login` go there too. A new `<.select>` component looks and behaves like the shadcn select: a button that opens a list with a check beside the chosen option. `<.input type="select">` and the language switcher use it. A divider separates the language and theme buttons from the account name in both headers.

- From now on, selects use `<.select>`, date pickers follow the shadcn basic date picker, and every page is responsive. These rules are in the Interface section of `context/project-overview.md`.
- `assets/js/select.js` handles the list on regular pages and LiveViews: keyboard, closing on outside clicks, and `input`/`change` events for `phx-change`. Add `data-submit-on-change` to submit the form on choice.
- `<.select>` cannot pick several values.
- No page has a date field yet, so there is no date picker.
- The screenshots in `context/features/` were removed.

### Self-closing flash messages, notification bell and demo workspaces (2026-12-13)

Flash messages close by themselves after 10 seconds, and can still be closed earlier by hand. The header of logged-in pages shows a notification bell (Lucide `bell`, slate) beside the account avatar. `priv/repo/seeds.exs` creates workspaces owned by `demo` and `admin`.

- `<.flash>` closes itself through the colocated `.AutoCloseFlash` hook, which runs the flash's own `phx-click`, so the server forgets it too. A new message starts the 10 seconds again. Pass `auto_close={false}` to keep a flash open: "We can't find the internet" and "Something went wrong!" stay until the connection is back.
- Hooks only run in LiveViews, so a flash on a regular page would not close by itself. Every flash is shown on a LiveView today.
- The bell does nothing yet: no count, no list. When notifications are sent to accounts will be decided later.
- The seeded workspaces are only created in development, and running the seeds twice does not duplicate them.

### Workspace projects and notifications (2026-12-13)

Clicking a workspace opens its projects at `/workspaces/:uuid`, following `context/features/projects.png`: a breadcrumb, status filters, and one row per project with its manager, status, deadline or "Continuous", and task progress. Sudo accounts and the workspace owner create projects in a form at `/workspaces/:uuid/projects/new`. When someone else creates a project in a workspace, its owner is notified: the bell shows a dot and opens a list, which marks them as read. Adds the `projects`, `project_members` and `notifications` tables, and the `Kairos.Projects` and `Kairos.Notifications` contexts.

- Sudo accounts see every project. Others see the projects they are members of, and the workspaces of those projects. Hidden and missing workspaces show the same "Not found" page.
- The creator becomes the project manager and a member. Projects need a starting date, today by default, and a non-continuous project a deadline on or after it.
- New `<.date_picker>` component, also used by `<.input type="date">`, following the shadcn basic date picker. `assets/js/date_picker.js` draws the calendar, with weeks starting on Monday, and handles the keyboard. Month names come from `KairosWeb.Dates`, which also writes dates as "29 Jan 2027".
- New `<.project_status>` badge, with the icons and colours of the Interface table.
- `KairosWeb.NotificationBell` keeps the bell up to date on every logged-in LiveView, through the `account:<uuid>` PubSub topic. `Layouts.app_shell` needs `notifications={@notifications}`.
- `context/project-overview.md` adds the `project_created` notification, whose recipient references the account, as the workspace owner may not be a project member.
- Workspace cards count the projects the account can see.
- The flash hook moved from a `<script>` in HEEx to `assets/js/flash.js`, as `AGENTS.md` requires.
- `priv/repo/seeds.exs` creates projects in the seeded workspaces, one of which notifies `admin`.
- Left for later: the Edit button and project page (`/projects/:uuid`), members and invitations, tasks, the project switcher, and the `/notifications` page.
