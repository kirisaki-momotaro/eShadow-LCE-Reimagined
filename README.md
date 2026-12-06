# eShadow-LCE-V2

This repository starts with contributor instructions and a Makefile. Application code and runtime setup will be documented here as they are added.

## Getting started

Run `make help` from the repository root to list the available developer commands. See [AGENTS.md](AGENTS.md) for the project layout, coding conventions, and Git workflow.

## Environment conventions

The usual local setup runs the database in Docker and the frontend and backend directly on the developer machine. The usual production setup runs the applications in containers, with a host-installed database and Nginx as the reverse proxy where needed. Production changes start in this GitHub repository and go through the deployment workflow.
