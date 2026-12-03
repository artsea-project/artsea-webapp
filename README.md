# Artsea

Artsea is a self-hosted portfolio website for a single visual artist, built as an engineering
thesis project. It is under active development and will consist of two parts:

- **Public portfolio** - a homepage with an artwork bento grid, individual artwork pages and an
  about page.
- **Admin dashboard** (`/admin`) - where the artist manages their works, categories, profile and
  the site's appearance.

## Tech stack

- [Next.js](https://nextjs.org) (App Router) with React 19 and TypeScript
- [Tailwind CSS v4](https://tailwindcss.com) (CSS-based theme in `app/globals.css`), with
  [shadcn/ui](https://ui.shadcn.com) configured for UI components
- [PostgreSQL 16](https://www.postgresql.org) with [Drizzle ORM](https://orm.drizzle.team)
- [Playwright](https://playwright.dev) for tests
- ESLint and Prettier for code quality

## Prerequisites

- [Node.js](https://nodejs.org) 22 (the version used in CI) and npm
- [Docker](https://www.docker.com) with Docker Compose, for the local PostgreSQL database
- Port `5432` free on your machine (or change the port mapping in `docker-compose.dev.yml` and
  `DATABASE_URL` accordingly)

## Getting started

1. **Clone the repository and install dependencies**

    ```bash
    git clone https://github.com/artsea-project/artsea-webapp.git
    cd artsea-webapp
    npm install
    npx playwright install chromium
    ```

2. **Create your local environment file**

    ```bash
    cp .env.example .env.local
    ```

    The default `DATABASE_URL` already points at the Docker database from the next step. All
    tooling (Next.js, Drizzle, the seed script and Playwright) reads `.env.local`.

3. **Start the database**

    ```bash
    npm run db:up
    ```

    This starts a PostgreSQL 16 container (`artsee-postgres-dev`) with a persistent volume.

4. **Create the schema**

    ```bash
    npm run db:push
    ```

    It prints the SQL it is about to run and asks for confirmation, so answer "Yes" in the prompt.

5. **Seed sample data**

    ```bash
    npm run db:seed
    ```

    This inserts a sample artist, profile, site settings and a set of artworks with images from
    `db/fixtures/`. The script refuses to overwrite a database that already contains a different
    user; pass `--reset` to replace existing data:

    ```bash
    npm run db:seed -- --reset
    ```

6. **Run the app**

    ```bash
    npm run dev
    ```

    - Portfolio: [http://localhost:3000](http://localhost:3000)
    - Admin dashboard: [http://localhost:3000/admin](http://localhost:3000/admin)
    - Database health check:
      [http://localhost:3000/api/health/db](http://localhost:3000/api/health/db)

## Commands

Scripts run with `npm run <script>`; type-check with `npx tsc --noEmit`.

| Script                      | Description                                                   |
| --------------------------- | ------------------------------------------------------------- |
| `dev`, `build`, `start`     | Dev server, production build, serve the build                 |
| `lint`                      | ESLint (fails on any warning)                                 |
| `format`, `format:check`    | Format with Prettier, or only check formatting                |
| `test`                      | Playwright tests (all except end-to-end)                      |
| `test:auth`                 | Admin authentication tests against the development server     |
| `test:e2e`                  | End-to-end tests in Chromium against the built app            |
| `db:up`, `db:down`          | Start or stop the database container (data stays in a volume) |
| `db:push`                   | Sync the database schema with `db/schema.ts`                  |
| `db:generate`, `db:migrate` | Generate or apply migrations in `drizzle/`                    |
| `db:studio`, `db:logs`      | Browse the database in Drizzle Studio, follow its logs        |
| `db:seed`                   | Insert sample data (`-- --reset` replaces existing data)      |
| `db:reset`                  | Delete app data from the target database, keeping the schema  |
| `auth:first-login`          | Generate a private link to create the artist account          |
| `auth:reset-password`       | Change the artist password and invalidate active sessions     |

### Repeat first login

Stop the dev server, then run:

```bash
npm run db:reset
npm run auth:first-login
npm run dev
```

### Test data

`test` runs against the database from `.env.local` and overwrites its data; run `npm run db:seed`
afterwards to get the sample data back. `test:e2e` builds the app and serves it on port `3000`.
It expects the sample data from `npm run db:seed`. Run it before `test:auth`, which starts
a development server on port `3001` and replaces the artist account and profile. Use a disposable
database for these tests. To start from an empty database, run
`docker compose -f docker-compose.dev.yml down --volumes` and repeat steps 3-5.

> **Windows:** `format:check` needs a POSIX shell and fails on CRLF line endings, so run it as:
>
> ```bash
> npm run format:check --script-shell="C:\Program Files\Git\bin\bash.exe" -- --end-of-line auto
> ```

## Contributing

- Branch from `main` and open a pull request back into `main`.
- Commits and PR titles follow [Conventional Commits](https://www.conventionalcommits.org), e.g.
  `fix(header): align nav items`.
- CI checks commit messages, the PR title, formatting, lint, types and tests, so run those locally
  before pushing.

## Production deployment

Production uses Docker Compose for three containers: Caddy, the app, and PostgreSQL. Caddy
obtains and renews HTTPS certificates automatically. Docker volumes hold the certificates and
database; the app has no persistent volume. You don't need a provider-specific load balancer
or a host installation of Caddy, Node.js, or PostgreSQL.

1. Point a domain (for example `art.example.com`) at the server's public IP address.
2. Allow inbound TCP ports 80 and 443 on the server and in the VPS firewall. Leave ports 3000
   and 5432 closed to the public.
3. Run one of the installers below. Enter the public URL when asked, then open the private
   first-login link it prints after the site is ready.

### From an existing checkout

```sh
bash scripts/setup.sh
```

To skip the prompt, pass `https://art.example.com` as the first argument. An optional second
argument sets the app's local port instead of `3000`. New installs default to managed Caddy;
use `--external-proxy` before any other arguments to keep an existing reverse proxy. With an
external proxy, forward the original host and HTTPS scheme to the app's local port and exclude
`/admin/first-login/` requests from access logs.

If Docker is missing, setup downloads and runs Docker's convenience installer from
`https://get.docker.com` with elevated privileges. If it doesn't support your distribution,
install Docker Engine, Compose and Buildx manually, then rerun setup. An existing Docker
installation is not replaced. The first build downloads npm packages and Google Fonts for Next.js.

Managed Caddy needs ports 80 and 443 to be free. If an existing reverse proxy uses them, run
setup in external-proxy mode instead. Setup won't stop existing services.

### From GitHub

With `curl` and Git installed on your Linux server, run:

```sh
curl -fsSL https://raw.githubusercontent.com/artsea-project/artsea-webapp/main/scripts/install.sh | sh
```

The bootstrap shallow-clones `main` into `${XDG_DATA_HOME:-$HOME/.local/share}/artsea` and runs
setup, which prompts for your public HTTPS URL. Rerunning the command reuses that checkout; it
does not pull updates. For unattended setup or an external proxy, use the existing-checkout
command above.

### Change the domain

Point the new domain at the same server, edit `ARTSEA_PUBLIC_URL` in `.env.deploy`, and rerun
`bash scripts/setup.sh`. With managed Caddy, the installer checks that trusted HTTPS works on the
new domain before replacing the app container. If the check fails, the old domain continues to
serve and you can rerun after fixing DNS or the firewall. With an external proxy, set up HTTPS
for the new domain yourself before rerunning. Existing artist accounts and portfolio content are
unchanged; sign in again on the new domain. The installer does not redirect the old domain.

### First login and maintenance

The app applies `npm run db:migrate` before starting. After Compose reports the app and database healthy,
setup prints the private first-login link, or reports that the artist account already exists. If
the app container is replaced before registration, rerun setup for a usable link.

Run maintenance commands from the deployment directory (use `sudo docker` if required).
Omit `-f docker-compose.caddy.yml` in external-proxy mode:

```sh
docker compose --env-file .env.deploy -f docker-compose.prod.yml -f docker-compose.caddy.yml ps
docker compose --env-file .env.deploy -f docker-compose.prod.yml -f docker-compose.caddy.yml logs
docker compose --env-file .env.deploy -f docker-compose.prod.yml -f docker-compose.caddy.yml exec app npm run auth:reset-password
```

Keep `.env.deploy` private and backed up: it includes the database credentials and identifies the
Compose project and its volume. Back up PostgreSQL separately; it contains the portfolio, media,
and artist account. Do not use `down --volumes` on a real installation.
