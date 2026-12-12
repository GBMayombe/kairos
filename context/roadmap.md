# Kairos - Roadmap

This roadmap turns the [project overview](PROJECT_OVERVIEW.md) into seven phases. Each phase builds on the previous one and ends with something that works and can be shown.

| Phase                                                          | Result                                                                | Size |
| -------------------------------------------------------------- | --------------------------------------------------------------------- | :--: |
| [0. Project setup](#phase-0-project-setup)                     | An empty application that runs, is styled and is tested automatically |  S   |
| [1. Accounts](#phase-1-accounts)                               | People can register by link and log in                                |  L   |
| [2. Workspaces and projects](#phase-2-workspaces-and-projects) | Managers can organise work and invite people                          |  M   |
| [3. Tasks](#phase-3-tasks)                                     | Teams can work with tasks: **first version to try with a real team**  |  L   |
| [4. Notifications](#phase-4-notifications)                     | People are told about what concerns them                              |  M   |
| [5. Deadlines and summaries](#phase-5-deadlines-and-summaries) | Managers can see how work is progressing                              |  M   |
| [6. Launch](#phase-6-launch)                                   | **Version 1 in production**                                           |  M   |

Sizes compare the phases with each other (S is small, L is large). They are not time estimates.

## Every phase

A phase is finished when its "done when" list is met and:

- every context function has tests for who may and who may not use it, following the [permissions](PROJECT_OVERVIEW.md#permissions) table
- new tables have the [delete rules](PROJECT_OVERVIEW.md#delete-rules) and constraints from the overview, with tests
- new pages work on a phone and with a keyboard
- all automated checks pass

---

## Phase 0: Project setup

- [ ] Create the Phoenix project with LiveView and PostgreSQL 15 or later
- [ ] Add `lucide_icons`, and replace the Heroicons used in the generated `CoreComponents`
- [ ] Remove daisyUI, which new Phoenix projects include, so that styling is Tailwind only
- [ ] Add Oban, Swoosh and Argon2
- [ ] Build the shared layout and the status and priority badges from the [interface](PROJECT_OVERVIEW.md#interface) table
- [ ] Run formatting, compiler warnings and tests automatically on every change

**Done when**

- A new developer can start the application by following the README.
- A page shows every badge with its icon, colour and label.

## Phase 1: Accounts

- [ ] Create the `accounts` and `account_tokens` tables
- [ ] Write the setup command that creates the first sudo account
- [ ] Generate, email and renew registration links that expire after 30 minutes
- [ ] Build the registration page
- [ ] Build login and logout through the session controller
- [ ] Build password change and password reset by email
- [ ] Build the sudo pages: list, suspend, activate, change type, cancel a pending account
- [ ] Protect the last active sudo account
- [ ] Build the settings page

**Done when**

- Someone can register from an emailed link and log in. Expired and used links are refused.
- Suspending an account logs it out of every open page at once.

## Phase 2: Workspaces and projects

- [ ] Create the `workspaces`, `projects` and `project_members` tables
- [ ] Build the workspace pages: list, create, update, transfer, delete
- [ ] Build the project pages: list, create, update, delete
- [ ] Invite people to a project by username, with an email, and remove them
- [ ] Change the project manager
- [ ] Update open pages when someone's access changes
- [ ] Refuse to delete a workspace with projects its owner cannot see

**Done when**

- Admins and users only see the projects they belong to, and sudo accounts see all of them.
- Opening the address of a hidden project shows the same "Not found" page as one that does not exist.
- Someone removed from a project is sent away from its open pages.

## Phase 3: Tasks

- [ ] Create the `tasks` table with embedded comments
- [ ] Create, view, update and assign tasks
- [ ] Allow deletion by the author or the project manager only
- [ ] Filter a project's tasks by status, priority and assignee
- [ ] Add comments
- [ ] Warn when someone else changed the task first
- [ ] Update open project and task pages live
- [ ] Build "My tasks" for assigned and authored tasks
- [ ] Put the application on a test server and try it with a real team

**Done when**

- Two people commenting at the same moment both keep their comment.
- Two people editing the same task never overwrite each other without a warning.
- Removing someone from a project leaves their tasks in place, unassigned.

## Phase 4: Notifications

- [ ] Create the `task_watchers` and `notifications` tables
- [ ] Watch and stop watching tasks, and add the author and assignee automatically
- [ ] Add authors and assignees of existing tasks as watchers
- [ ] Add watched tasks to "My tasks"
- [ ] Save and push notifications for project invitations and for task assignments, priority changes, updates and comments
- [ ] Build the inbox and the unread counter
- [ ] Email the new assignee on assignment, and the assignee on a priority change

**Done when**

- Every event except deadlines follows the [notifications and emails](PROJECT_OVERVIEW.md#notifications-and-emails) table, checked by one test per row.
- Nobody is notified about their own changes.
- One save never sends the same person two notifications or two emails.

## Phase 5: Deadlines and summaries

- [ ] Run the daily deadline check with Oban
- [ ] Notify watchers and email the assignee when a deadline is reached
- [ ] Build the project summary: tasks per status, overdue tasks, completed tasks per person
- [ ] Build the workspace summary, limited to the projects the reader can see

**Done when**

- A missed daily check is caught up by the next one, and nobody is notified twice for the same deadline.
- Two people with access to different projects see different totals in the same workspace.

## Phase 6: Launch

- [ ] Fix the problems found while trying the application with a real team
- [ ] Limit repeated login attempts and password reset requests
- [ ] Check every page and action against the permissions table once more
- [ ] Check performance with a realistic amount of data, and add missing indexes
- [ ] Set up the production server, the email domain, error reporting and monitoring
- [ ] Set up automatic database backups, and test restoring one
- [ ] Write a short guide for sudo accounts

**Done when**

- A backup has been restored successfully.
- All six emails arrive in real inboxes, not in spam.
- The first sudo account has been created in production and has invited a real person.

---

## After version 1

These are not planned in detail yet. The order is a suggestion.

1. Reminders ahead of a deadline
2. Browser push notifications while Kairos is closed
3. Task change history
4. File attachments

## Decisions needed

| Decision                               | Needed before                                                   |
| -------------------------------------- | --------------------------------------------------------------- |
| Email provider and sender address      | Emails leave the development environment, at the end of phase 3 |
| Where the application is hosted        | Putting it on a test server, at the end of phase 3              |
| Which team tries it first              | End of phase 3                                                  |
| Time zone for the daily deadline check | Phase 5                                                         |
| How long backups are kept              | Phase 6                                                         |
