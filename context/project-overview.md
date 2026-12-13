# Kairos - Project Overview

Kairos is a task tracking application for companies. Work is organised into workspaces, projects and tasks, so that everyone can see what is being worked on, who is doing it and how it is progressing. It is a single Phoenix LiveView application backed by a PostgreSQL database.

---

## Table of contents

1. [Problem](#problem)
2. [Target users](#target-users)
3. [Features](#features)
4. [Permissions](#permissions)
5. [Technology](#technology)
6. [Architecture](#architecture)
7. [Data model](#data-model)
8. [Data consistency](#data-consistency)
9. [Sequence diagrams](#sequence-diagrams)
10. [Routes](#routes)

---

## Problem

Employees' work is hard to follow when tasks are spread across messages, meetings and personal notes. Kairos records it in one place and answers two questions:

| Question                     | Answered by                                                        |
| ---------------------------- | ------------------------------------------------------------------ |
| **What** is being worked on? | Tasks, each with a project, an assignee, a priority and a deadline |
| **How** is it progressing?   | Task statuses, comments, notifications and progress summaries      |

## Target users

| Account type | Who they are                            | What they need                                                   |
| ------------ | --------------------------------------- | ---------------------------------------------------------------- |
| **Sudo**     | The person responsible for the platform | Control who has access, see everything, and step in anywhere     |
| **Admin**    | Managers and team leads                 | Set up workspaces and projects, invite people, follow progress   |
| **User**     | Employees                               | Know what to do, report progress, follow tasks in their projects |

---

## Features

Features marked _(added)_ were not in the original brief.

### Accounts

- Registration is by link only. A sudo account generates the link for an email address and chooses the account type. The link is emailed, works once and expires after 30 minutes.
- The account is `pending` until the person registers through the link, then `active`. If the link expires, a sudo account can send a new one, which cancels the previous link.
- Sudo accounts can suspend other accounts and activate them again. Suspension ends all of the account's sessions immediately.
- Sudo accounts can change an account's type. _(added)_
- Anyone with an active account can reset a forgotten password through an emailed link. The link works once and expires after 30 minutes. _(added)_

### Workspaces

- Sudo and admin accounts can create workspaces. The creator becomes the owner.
- A workspace groups projects. It has no members of its own: people see a workspace if they own it or belong to one of its projects, and only see those projects in it.
- Ownership can be transferred to another active sudo or admin account. _(added)_

### Projects

- Sudo and admin accounts can create, view, update and delete projects. Admins create them in the workspaces they own.
- Only people invited to a project can see it. Sudo accounts can see every project.
- Sudo accounts and the project manager can invite any active account to a project by username. The person is added immediately.
- Each project has one owner, the **project manager**. This is the creator by default and can be changed to another sudo or admin member of the project.

### Tasks

- Every project member can create, view and update the project's tasks, and comment on them.
- A task can be assigned to any active member of its project.
- Only the task's author or the project manager can delete a task.
- "My tasks" lists the tasks a person is assigned to, wrote or watches. _(added)_

### Watching

- Every project member can watch or stop watching any task in that project.
- The author and the assignee watch a task automatically. _(added)_

### Notifications and emails

Push notifications appear instantly on open pages and stay in an inbox until read. Emails are sent only in the six cases marked below.

| Event                             | Push notification                  | Email                |
| --------------------------------- | ---------------------------------- | -------------------- |
| Account created                   | None, the person cannot log in yet | ✅ Registration link |
| Project created in a workspace    | Workspace owner _(added)_          | ❌                   |
| Password reset requested          | None, the person is logged out     | ✅ Reset link        |
| Invited to a project              | Invited person                     | ✅ Invited person    |
| Task assigned                     | New assignee and other watchers    | ✅ New assignee      |
| Task deadline reached             | Watchers                           | ✅ Assignee          |
| Task priority changed             | Watchers                           | ✅ Assignee          |
| Other task update, or new comment | Watchers                           | ❌                   |

- Nobody is notified or emailed about a change they made themselves.
- An assignee who stops watching the task gets neither notifications nor emails about it, until it is assigned to them again or they watch it again.
- Saving a task sends each person at most one notification and one email, even if several fields changed. An assignment comes first, then a priority change, then other updates.
- A deadline is reached on the morning of its date. Completed tasks are skipped, and moving the deadline allows a new notification.
- Suspended accounts receive no emails.

### Progress summaries _(added)_

- Each workspace and project has a summary: tasks per status, overdue tasks, and completed tasks per person over a chosen period.
- A workspace summary only counts the projects the reader can see.

### Later versions

Browser push notifications while Kairos is closed, reminders ahead of a deadline, task change history and file attachments.

---

## Permissions

Sudo accounts have access everywhere. For admin and user accounts, access depends on the workspaces they own and the projects they have been invited to.

| Action                                                   |           Sudo            |           Admin           |           User            |
| -------------------------------------------------------- | :-----------------------: | :-----------------------: | :-----------------------: |
| Generate registration links, manage accounts             |            ✅             |            ❌             |            ❌             |
| Create a workspace                                       |            ✅             |            ✅             |            ❌             |
| Update, delete or transfer a workspace                   |            ✅             |      Workspace owner      |            ❌             |
| Create a project in a workspace                          |            ✅             |      Workspace owner      |            ❌             |
| View a project, its tasks and its summary                |            ✅             |      Project member       |      Project member       |
| Update or delete a project, invite or remove its members |            ✅             |      Project manager      |            ❌             |
| Create, update, assign or comment on tasks               |            ✅             |      Project member       |      Project member       |
| Watch a task                                             |      Project member       |      Project member       |      Project member       |
| Delete a task                                            | Author or project manager | Author or project manager | Author or project manager |

- Sudo accounts see and edit everything without being invited. To watch tasks, be assigned one or manage a project, they must be a project member, and they can add themselves.
- The task deletion rule has no exception. A sudo or admin account that must delete someone else's task first becomes the project manager.
- Authors who have left a project can no longer see or delete their tasks in it.
- An admin can only delete a workspace if they can see all of its projects. Otherwise a sudo account must do it, so that nobody deletes work they did not know existed.
- Only `active` accounts can log in, be invited or be assigned tasks.

---

## Technology

| Area              | Choice                                                                         |
| ----------------- | ------------------------------------------------------------------------------ |
| Application       | Phoenix and LiveView, as one monolith                                          |
| Styling           | Tailwind CSS                                                                   |
| Icons             | Lucide, through the `lucide_icons` package                                     |
| Database          | PostgreSQL 15 or later, through Ecto                                           |
| Real-time updates | Phoenix PubSub, delivered over the LiveView WebSocket                          |
| Email             | Swoosh, sent by Oban background jobs                                           |
| Authentication    | Username and password, hashed with Argon2                                      |
| Authorization     | One policy module per context, following the [permissions](#permissions) table |

---

## Architecture

```mermaid
flowchart LR
    Browser["Browser"]

    subgraph App["Phoenix application"]
        subgraph Web["KairosWeb"]
            Session["Session controller<br/>login, logout"]
            Live["LiveViews<br/>Tailwind CSS, Lucide icons"]
        end
        Contexts["Kairos contexts<br/>Accounts, Workspaces,<br/>Projects, Tasks, Notifications"]
        PubSub["Phoenix PubSub"]
        Email["Email service<br/>Oban and Swoosh"]
    end

    DB[("PostgreSQL")]
    SMTP["Email provider"]

    Browser -->|HTTPS| Session
    Browser <-->|HTTPS, then WebSocket| Live
    Session --> Contexts
    Live --> Contexts
    Contexts --> DB
    Contexts -->|broadcasts| PubSub
    PubSub -->|updates open pages| Live
    Contexts -->|queues job| Email
    Email --> SMTP
```

Everything runs and is deployed as one application. There is no separate front end and no public API. The email service is a module inside the application.

### Layers

| Module                 | Owns                                                                              |
| ---------------------- | --------------------------------------------------------------------------------- |
| `KairosWeb`            | Pages, components, login and logout                                               |
| `Kairos.Accounts`      | Accounts, registration links, sessions, password resets                           |
| `Kairos.Workspaces`    | Workspaces                                                                        |
| `Kairos.Projects`      | Projects, project members                                                         |
| `Kairos.Tasks`         | Tasks, comments, watchers                                                         |
| `Kairos.Notifications` | Notification inbox, real-time delivery, daily deadline check                      |
| `Kairos.Mailer`        | The six emails listed under [notifications and emails](#notifications-and-emails) |

- LiveViews and controllers call contexts and never query the database themselves.
- Every context function receives the current account and checks its permissions. Hiding a button in the page is never the only protection.
- Emails are queued in the same transaction as the change that causes them, so neither can happen without the other.
- Notifications are saved in the same transaction as the change and broadcast after it commits. Someone who was offline finds them in their inbox.
- An Oban job checks deadlines every morning, in the time zone set for the application. If a run is missed, the next one catches up.

### Sessions

- A WebSocket cannot set cookies, so the login form is submitted to a regular controller. It creates a random token, stored in the session cookie, and the database keeps only its hash.
- The cookie is signed, `HttpOnly`, `Secure` and `SameSite=Lax`. Phoenix adds CSRF protection to forms and checks the origin of WebSocket connections.
- The token is checked each time a page loads or a LiveView connects. When an account is suspended, its tokens are deleted and its open LiveViews are disconnected, so it is logged out at once.

### Real-time updates

| PubSub topic     | Subscribers                              | Broadcast when                                                 |
| ---------------- | ---------------------------------------- | -------------------------------------------------------------- |
| `account:<uuid>` | Every open page of that account          | It receives a notification, or its access to a project changes |
| `project:<uuid>` | Open pages of that project and its tasks | The project, its tasks or their comments change                |

When access changes, open pages check permissions again. Someone removed from a project is sent away from its pages immediately.

### Interface

Pages share one layout and one set of function components in `KairosWeb.CoreComponents`, so each element is styled once. Statuses and priorities always combine an icon, a colour and a label, so that colour is never the only sign.

| Meaning              | Lucide icon      | Tailwind colour |
| -------------------- | ---------------- | --------------- |
| Planning             | `lightbulb`      | `violet`        |
| To do                | `clipboard`      | `slate`         |
| In progress          | `refresh_cw`     | `blue`          |
| On hold              | `circle_pause`   | `amber`         |
| Completed            | `circle_check`   | `green`         |
| High priority        | `chevrons_up`    | `red`           |
| Medium priority      | `minus`          | `amber`         |
| Low priority         | `chevrons_down`  | `slate`         |
| Watch, stop watching | `eye`, `eye_off` | `slate`         |
| Notifications        | `bell`           | `slate`         |

Each icon is a component named after it, for example `<Lucideicons.circle_check class="size-4" aria-hidden="true" />`.

Every page is responsive and works on phones as well as on desktop. Selects follow the [shadcn field select](https://ui.shadcn.com/docs/components/base/field#select) through `<.select>` and `<.input type="select">`, never a native `<select>`, and date pickers follow the [shadcn basic date picker](https://ui.shadcn.com/docs/components/base/date-picker#basic).

---

## Data model

```mermaid
erDiagram
    ACCOUNTS ||--o{ ACCOUNT_TOKENS : "has"
    ACCOUNTS ||--o{ WORKSPACES : "owns"
    ACCOUNTS ||--o{ PROJECTS : "manages"
    ACCOUNTS ||--o{ PROJECT_MEMBERS : "joins as"
    ACCOUNTS ||--o{ TASKS : "authors"
    WORKSPACES ||--o{ PROJECTS : "contains"
    PROJECTS ||--|{ PROJECT_MEMBERS : "has"
    PROJECTS ||--o{ TASKS : "contains"
    PROJECT_MEMBERS |o--o{ TASKS : "is assigned"
    PROJECT_MEMBERS ||--o{ TASK_WATCHERS : "watches as"
    PROJECT_MEMBERS ||--o{ NOTIFICATIONS : "receives"
    TASKS ||--o{ TASK_WATCHERS : "has"
    TASKS |o--o{ NOTIFICATIONS : "concerns"

    ACCOUNTS {
        bigint id PK
        uuid uuid UK
        string username UK
        string first_name
        string last_name
        string email UK
        string phone
        string password_hash
        string status
        string type
    }
    ACCOUNT_TOKENS {
        bigint id PK
        bigint account_id FK
        string context
        binary token_hash UK
        datetime expires_at
    }
    WORKSPACES {
        bigint id PK
        uuid uuid UK
        string name
        text description
        string color
        bigint owner_id FK
    }
    PROJECTS {
        bigint id PK
        uuid uuid UK
        bigint workspace_id FK
        bigint owner_id FK
        string name
        text description
        string status
        string type
        date starting_date
        date deadline
    }
    PROJECT_MEMBERS {
        bigint project_id PK, FK
        bigint account_id PK, FK
    }
    TASKS {
        bigint id PK
        uuid uuid UK
        bigint project_id FK
        bigint author_id FK
        bigint assignee_id FK
        string name
        text description
        string priority
        string status
        date deadline
        date deadline_notified_for
        datetime completed_at
        jsonb comments
        integer lock_version
    }
    TASK_WATCHERS {
        bigint task_id PK, FK
        bigint account_id PK, FK
        bigint project_id FK
    }
    NOTIFICATIONS {
        bigint id PK
        uuid uuid UK
        bigint account_id FK
        bigint actor_id FK
        bigint project_id FK
        bigint task_id FK
        string type
        datetime read_at
    }
```

All tables also have `inserted_at`, and those whose rows can change have `updated_at`. A pending account has only an email, a type and a status; the other columns are filled in at registration.

Some columns need explaining:

- `notifications.account_id` is the recipient and `actor_id` is the account that made the change. `actor_id` is empty when a deadline is reached, since nobody caused it.
- `notifications.task_id` is empty for a project invitation or creation.
- The owner of a workspace may not belong to a project created in it, so a `project_created` notification references the recipient's account, not a project member.
- `tasks.deadline_notified_for` is the deadline that people were last notified about. The daily check only picks tasks where it differs from `deadline`, so nobody is notified twice.

### Conventions

- `id` is internal. URLs only use `uuid`.
- Columns that point to an account are named after its role: `owner_id`, `author_id`, `assignee_id`.
- `project_id` is repeated on watchers and notifications. This lets the database itself guarantee that assignees, watchers and notified accounts belong to the project.

### Allowed values

| Column                   | Stored values                                                                                                                             |
| ------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------- |
| `accounts.status`        | `pending`, `active`, `suspended`                                                                                                          |
| `accounts.type`          | `sudo`, `admin`, `user`                                                                                                                   |
| `account_tokens.context` | `registration`, `session`, `password_reset`                                                                                               |
| `workspaces.color`       | `slate`, `red`, `amber`, `green`, `blue`, `violet`                                                                                        |
| `projects.status`        | `planning`, `in_progress`, `on_hold`, `completed`                                                                                         |
| `projects.type`          | `continuous`, `non_continuous`                                                                                                            |
| `tasks.priority`         | `high`, `medium`, `low`                                                                                                                   |
| `tasks.status`           | `to_do`, `in_progress`, `on_hold`, `completed`                                                                                            |
| `notifications.type`     | `project_created`, `project_invited`, `task_assigned`, `task_priority_changed`, `task_deadline_reached`, `task_updated`, `task_commented` |

`workspaces.color` is a fixed list because Tailwind only generates the classes it finds in the source code.

### Comments

Comments are embedded in the task as a JSON list. Each entry has `id`, `account_uuid`, `account_username`, `comment` and `inserted_at`.

- Comments can be added but not edited or deleted.
- Usernames cannot be changed, so the stored `account_username` is always correct.
- Adding a comment locks the task row, so two simultaneous comments are both kept.
- Task lists do not load comments.

If comments later need editing, replies or search, they should move to their own table.

---

## Data consistency

### Delete rules

| Reference                                   | On delete                   | Effect                                                     |
| ------------------------------------------- | --------------------------- | ---------------------------------------------------------- |
| `account_tokens` → account                  | `delete_all`                | Links, sessions and reset tokens go with the account       |
| `workspaces.owner_id` → account             | `restrict`                  | An account that owns a workspace cannot be deleted         |
| `projects` → workspace                      | `delete_all`                | Projects go with the workspace                             |
| `projects.owner_id` → account               | `restrict`                  | An account that manages a project cannot be deleted        |
| `project_members` → project                 | `delete_all`                | The member list goes with the project                      |
| `project_members` → account                 | `restrict`                  | An account that belongs to a project cannot be deleted     |
| `tasks` → project                           | `delete_all`                | Tasks and their comments go with the project               |
| `tasks.author_id` → account                 | `restrict`                  | The author is always known                                 |
| `tasks.assignee_id` → project member        | `{:nilify, [:assignee_id]}` | The task stays and becomes unassigned                      |
| `task_watchers` → task                      | `delete_all`                | Watchers go with the task                                  |
| `task_watchers` → project member            | `delete_all`                | Leaving a project stops all watching in it                 |
| `notifications` → task                      | `delete_all`                | Notifications go with the task                             |
| `notifications.account_id` → project member | `delete_all`                | Leaving a project clears its notifications                 |
| `notifications.account_id` → account        | `delete_all`                | For `project_created`, whose recipient may not be a member |
| `notifications.actor_id` → account          | `restrict`                  | The person who made the change is always known             |

- References to a project member use `project_id` together with the account. References from watchers and notifications to a task also include `project_id`.
- Deleting a project removes its members, and their notifications go with them.
- Registered accounts are suspended, not deleted. Their tasks, comments and memberships stay intact. Only a `pending` account can be deleted, which cancels its registration link.

### Rules enforced by the database

- `username` and `email` are unique, ignoring case.
- Only a `pending` account can be without a username or password.
- A `non_continuous` project must have a deadline, on or after its starting date. A `continuous` project has none.
- `completed_at` is set if, and only if, the task's status is `completed`.
- A notification has a task unless its type is `project_created` or `project_invited`, and an `actor_id` unless its type is `task_deadline_reached`.
- Every column listed under [allowed values](#allowed-values) has a check constraint.

### Rules enforced by the application

Each of these runs in a single transaction.

- Registering checks the link, activates the account and deletes the link, so it cannot be used twice. Generating a new link deletes the previous one.
- Creating a project also adds its project manager to the project's members.
- Owners of workspaces and projects must be sudo or admin accounts. They cannot be changed to type `user` until ownership is transferred. A project manager cannot leave the project before handing it over.
- Creating a task adds its author to the watchers if they are a project member. Assigning a task adds the assignee to the watchers.
- Suspending an account deletes its session tokens, then disconnects its open LiveViews.
- Requesting a password reset deletes the previous link. Using the link deletes it. The page shows the same message whether or not the email address belongs to an account, so it cannot be used to find out who has one.
- Changing or resetting a password deletes all of the account's session tokens. After a change, the current browser gets a new one.
- The last active sudo account cannot be suspended or change type. The first one is created by a setup command.
- The daily check saves a task's notifications, its assignee email and `deadline_notified_for` together, so a failure never leaves a task half notified.
- Saving a task compares its `lock_version` with the one loaded in the form. If someone else has changed the task since, the form says so and offers the latest version instead of overwriting their work.

---

## Sequence diagrams

### Registration

```mermaid
sequenceDiagram
    actor Sudo
    actor Person
    participant Live as LiveView
    participant Accounts as Accounts context
    participant DB as PostgreSQL
    participant Mail as Email service

    Sudo->>Live: Submit email and account type
    Live->>Accounts: Create registration link
    Accounts->>DB: Save pending account and token hash<br/>(expires in 30 minutes), queue email
    Live-->>Sudo: Link sent
    Mail->>Person: Email with registration link

    Person->>Live: Open /register/:token and submit the form
    Live->>Accounts: Register with token
    Accounts->>DB: Find unexpired token
    alt Link invalid, used or expired
        Live-->>Person: Ask a sudo account for a new link
    else Link valid
        Accounts->>DB: Complete and activate account, delete token
        Live-->>Person: Redirect to login
    end
```

Opening the link does not use it up. Only a successful registration does.

### Project invitation

```mermaid
sequenceDiagram
    actor Admin
    actor Invitee
    participant Live as LiveView
    participant Projects as Projects context
    participant DB as PostgreSQL
    participant PubSub
    participant Mail as Email service

    Admin->>Live: Enter a username to invite
    Live->>Projects: Add project member
    Projects->>DB: Check that Admin can manage the project
    alt Not allowed
        Live-->>Admin: Error message
    else No active account with that username
        Live-->>Admin: Error next to the field
    else Allowed
        Projects->>DB: Add project member, save notification, queue email
        Live-->>Admin: Updated member list
        Projects->>PubSub: Access changed and notification
        PubSub-->>Invitee: Notification, and project appears on open pages
        Mail->>Invitee: Email about the new project
    end
```

### Login

```mermaid
sequenceDiagram
    actor User
    participant Session as Session controller
    participant Accounts as Accounts context
    participant DB as PostgreSQL
    participant Live as LiveView

    User->>Session: POST /login with username and password
    Session->>Accounts: Check credentials
    Accounts->>DB: Find account by username
    alt Wrong username or password
        Session-->>User: Back to login with an error
    else Account suspended
        Session-->>User: Back to login, account suspended
    else Account active
        Accounts->>DB: Save session token hash
        Session-->>User: Set cookie and redirect to My tasks
        User->>Live: Load page, then connect WebSocket
        Live->>Accounts: Check session token
        Live->>Live: Subscribe to account topic
    end
```

### Task update with notifications

```mermaid
sequenceDiagram
    actor Editor
    actor Watcher
    actor Assignee
    participant Live as LiveView
    participant Tasks as Tasks context
    participant DB as PostgreSQL
    participant PubSub
    participant Mail as Email service

    Editor->>Live: Save task form
    Live->>Tasks: Update task
    Tasks->>DB: Load task and project membership
    alt Project not visible to the editor
        Live-->>Editor: Not found
    else Task changed since it was loaded
        Live-->>Editor: Changed by someone else, show latest version
    else Update accepted
        Tasks->>DB: Save task, notify each watcher except the editor,<br/>queue assignee email if assigned or priority changed
        Live-->>Editor: Task saved
        Tasks->>PubSub: Publish task change and notifications
        PubSub-->>Watcher: Notification on open pages
        PubSub-->>Assignee: Notification on open pages
        opt Newly assigned or priority changed
            Mail->>Assignee: Email
        end
    end
    Note over Watcher,Assignee: Anyone who was offline finds it in their inbox
```

### Deadline reached

```mermaid
sequenceDiagram
    participant Job as Daily Oban job
    participant Notifications as Notifications context
    participant DB as PostgreSQL
    participant PubSub
    participant Mail as Email service
    actor Watcher
    actor Assignee

    Job->>Notifications: Check deadlines
    Notifications->>DB: Find uncompleted tasks whose deadline<br/>is reached and not yet notified
    loop Each task
        Notifications->>DB: Notify each watcher, queue assignee email,<br/>save deadline_notified_for
        Notifications->>PubSub: Publish notifications
        PubSub-->>Watcher: Notification on open pages
        PubSub-->>Assignee: Notification on open pages
        Mail->>Assignee: Email
    end
```

### Task deletion

```mermaid
sequenceDiagram
    actor Member
    participant Live as LiveView
    participant Tasks as Tasks context
    participant DB as PostgreSQL
    participant PubSub

    Member->>Live: Confirm deletion
    Live->>Tasks: Delete task
    Tasks->>DB: Load task, project and membership
    alt Project not visible to the member
        Live-->>Member: Not found
    else Neither author nor project manager
        Live-->>Member: Not allowed
    else Author or project manager
        Tasks->>DB: Delete task
        DB->>DB: Delete its watchers and notifications
        Tasks->>PubSub: Task deleted
        Live-->>Member: Return to the project
    end
```

---

## Routes

Pages are LiveViews. Creating, updating and deleting happen through events on those pages, so most actions need no route of their own. The access column says who can open the page. Each action on it also follows the [permissions](#permissions) table.

- **Project manager**: the project's owner, and every sudo account.
- **Project members**: accounts of any type that belong to the project, and every sudo account.

### Login and registration

| Path                     | LiveView               | Purpose               | Access            |
| ------------------------ | ---------------------- | --------------------- | ----------------- |
| `/login`                 | `SessionLive.New`      | Login form            | Logged out        |
| `/register/:token`       | `RegistrationLive.New` | Complete registration | Registration link |
| `/forgot-password`       | `PasswordLive.Forgot`  | Request a reset email | Logged out        |
| `/reset-password/:token` | `PasswordLive.Reset`   | Set a new password    | Reset link        |

These actions change the session cookie, so they use a regular controller:

| Method | Path                 | Controller action                   | Access     |
| ------ | -------------------- | ----------------------------------- | ---------- |
| POST   | `/login`             | `SessionController.create`          | Logged out |
| DELETE | `/logout`            | `SessionController.delete`          | Logged in  |
| PUT    | `/settings/password` | `SessionController.update_password` | Logged in  |

### Personal pages

| Path             | LiveView                 | Actions on the page                                       | Access    |
| ---------------- | ------------------------ | --------------------------------------------------------- | --------- |
| `/`              | `TaskLive.Mine`          | My tasks, filtered by `assigned`, `authored` or `watched` | Logged in |
| `/notifications` | `NotificationLive.Index` | Read, mark one or all as read                             | Logged in |
| `/settings`      | `SettingsLive.Edit`      | Update name, email, phone and password                    | Logged in |

The layout shows the number of unread notifications on every page.

### Accounts

| Path              | LiveView            | Actions on the page                                                                    | Access |
| ----------------- | ------------------- | -------------------------------------------------------------------------------------- | ------ |
| `/accounts`       | `AccountLive.Index` | List and filter by status                                                              | Sudo   |
| `/accounts/new`   | `AccountLive.Index` | Send a registration link                                                               | Sudo   |
| `/accounts/:uuid` | `AccountLive.Show`  | Suspend, activate, change type, send a new registration link, cancel a pending account | Sudo   |

### Workspaces

| Path                             | LiveView              | Actions on the page                                                     | Access                                                |
| -------------------------------- | --------------------- | ----------------------------------------------------------------------- | ----------------------------------------------------- |
| `/workspaces`                    | `WorkspaceLive.Index` | List owned workspaces and those with a visible project, or all for sudo | Logged in                                             |
| `/workspaces/new`                | `WorkspaceLive.Index` | Create                                                                  | Sudo, admin                                           |
| `/workspaces/:uuid`              | `WorkspaceLive.Show`  | Visible projects and progress summary                                   | Workspace owner, members of any of its projects, sudo |
| `/workspaces/:uuid/edit`         | `WorkspaceLive.Show`  | Update, transfer, delete                                                | Workspace owner, sudo                                 |
| `/workspaces/:uuid/projects/new` | `WorkspaceLive.Show`  | Create a project                                                        | Workspace owner, sudo                                 |

### Projects

| Path                        | LiveView              | Actions on the page                                                   | Access          |
| --------------------------- | --------------------- | --------------------------------------------------------------------- | --------------- |
| `/projects/:uuid`           | `ProjectLive.Show`    | Dashboard: progress, overdue and soon due tasks, completed per person | Project members |
| `/projects/:uuid/tasks`     | `ProjectLive.Show`    | Task board, filtered by priority or assignee, moving tasks by status  | Project members |
| `/projects/:uuid/tasks/new` | `ProjectLive.Show`    | Create a task                                                         | Project members |
| `/projects/:uuid/invite`    | `ProjectLive.Show`    | Invite by username                                                    | Project manager |
| `/projects/:uuid/edit`      | `ProjectLive.Show`    | Update, change project manager, delete                                | Project manager |
| `/projects/:uuid/members`   | `ProjectLive.Members` | List, and for the project manager remove                              | Project members |

### Tasks

| Path                | LiveView        | Actions on the page                        | Access          |
| ------------------- | --------------- | ------------------------------------------ | --------------- |
| `/tasks/:uuid`      | `TaskLive.Show` | View, comment, watch, see watchers, delete | Project members |
| `/tasks/:uuid/edit` | `TaskLive.Show` | Update, assign                             | Project members |

Paths that share a LiveView open a form over the same page.

### Errors

| Situation                                   | What the person sees                                |
| ------------------------------------------- | --------------------------------------------------- |
| Not logged in                               | Login page, then back to the page they wanted       |
| Action not allowed                          | Error message, and nothing changes                  |
| Not found, or not visible to the account    | The same "Not found" page in both cases             |
| Task changed by someone else                | Message in the form with the latest version         |
| Workspace has projects its owner cannot see | Deletion refused, with advice to ask a sudo account |
| Invalid data                                | Message next to each field                          |
| Invalid or expired link                     | Explanation of how to get a new one                 |
