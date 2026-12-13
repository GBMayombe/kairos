# Kairos – Task Manager Backend

## Introduction

Kairos is a task management backend designed to help organizations track employee tasks, monitor progress, and improve overall productivity and operational efficiency.

The application provides the backend foundation for managing employees, workspaces, projects, and tasks.

## Context Files

Before making changes, read the following files to understand the project architecture, conventions, requirements, and current development priorities:

- `@AGENTS.md`
- `@context/roadmap.md`
- `@context/project-overview.md`
- `@context/ai-intraction.md`
- `@context/current-feature.md`

These files provide additional context and should guide implementation decisions.

## Commands

The following Mix tasks are available for common development workflows:

- `mix setup` – Installs project dependencies and prepares the application for local development.
- `mix test` – Runs the test suite to verify application behavior.
- `mix precommit` – Runs the project's pre-commit checks, including code formatting, static analysis, and tests as configured.

## Stack and Versions

- **Language:** Elixir `1.21.0-rc.0`
- **Web Framework:** Phoenix `1.8.18`
- **Build Tool:** Mix

## Development Guidelines

- Follow the existing project architecture and coding conventions.
- Prefer small, focused functions with clear responsibilities.
- Write readable, maintainable, and well-tested code.
- Avoid introducing unnecessary dependencies.
- Add or update tests whenever application behavior changes.
- Consult the context files before implementing new features.
- Do not make assumptions about existing functionality; inspect the relevant code first.
