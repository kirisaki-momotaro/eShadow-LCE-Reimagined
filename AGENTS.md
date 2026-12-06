# Agent guide

## Before changing code

- Load and follow the Ponytail skill for every code addition. Choose the smallest change that fully meets the request and verify it through the normal entry point.
- For every frontend change, load the relevant skills and use Mobbin to find references from real interfaces. Verify the resulting screen in a browser at the relevant viewport sizes and check the interaction you changed.
- Read the code and docs for the area you are changing. Follow the framework's conventions when the stack differs from the Angular and Spring examples below.

## Where code belongs

- Follow MVC. Controllers handle requests and responses. Services apply business rules and call repositories. Repositories own database queries and writes. Keep SQL, entity-manager calls, and direct database access out of services.
- In Angular, keep each screen's component, template, styles, and tests together in `frontend/src/app/pages/`. Keep routes in `app.routes.ts`, reusable components in `shared/components/`, API clients and shared application logic in `services/`, and data types in `models/`. Keep app-wide styles and assets in the frontend's standard locations.
- In Spring, group code under `backend/src/main/java/` by responsibility using packages such as `controller`, `service`, `repository`, `model`, and `dto`. Keep migrations under `backend/src/main/resources/db/migration/` and backend tests under `backend/src/test/`. Give specialized logic, such as a solver, its own package when it exists.
- Use short comments to explain intent, unfamiliar framework behavior, or assumptions a reader needs. When adding a specialized library, explain what it does and why it fits. Use headings or comments as signposts where they help readers navigate.

## Docs and developer commands

- Update the relevant documentation in the same change as the code. Update this guide when contributor or agent instructions change, and update `README.md` when setup, commands, or behavior change.
- Keep common commands in the root `Makefile` and list working targets in `make help`. As components land, add commands for local development, database tasks, builds, and Docker. Add sign-in, landing-page, or Storybook commands when those components exist. Prefer familiar names such as `dev`, `frontend`, `backend`, `db-start`, `db-shell`, `db-logs`, `build-frontend`, and `build-backend`, with shortcuts such as `fe`, `be`, and `db` where they help.

## Git and environments

- Use a lowercase commit type and a capitalized imperative subject, for example `feat: Add rehearsal scheduling`. End every code-change summary with a recommended commit subject.
- Make production changes through the project repository on GitHub and its deployment workflow. Never edit production server code directly.
- The usual setup runs the database in Docker and the application processes directly on the developer machine. In production, the database is installed on the host and the applications run in containers, commonly behind an Nginx reverse proxy. Document the actual setup as components are added.
