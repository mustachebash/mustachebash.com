# AGENTS.md — mustachebash.com

Guidance for AI coding agents (and humans) working in this repo. This file is
provider-agnostic; tool-specific files such as `CLAUDE.md` point here.

## What this repo is

The public website for The Mustache Bash: https://mustachebash.com. It is a
fully static Astro site. There is no server-side rendering and no backend in
this repo. Pages are built to plain HTML, CSS and JS and served by nginx.

Everything dynamic (ticket prices, checkout, "my tickets", newsletter signup,
error logging) happens in the browser against the separate Mustache Bash API
(`mustachebash/api`). Payments run through Braintree in the browser; this site
never sees raw card data.

## Where this repo lives

This repo is a git submodule of `mustachebash/development`, which runs it
alongside the API and admin with Docker Compose. The README's advice still
stands: for local development, clone `development`, not this repo on its own.

- Features and fixes land as PRs **on this repo**, against `main`.
- Never bump this repo's submodule pointer in `development` as part of a
  feature. Pointers there are allowed to be stale and get bumped later in their
  own PR, only when someone asks for it.

## Running it

- **Parent checkout with Compose available:** Follow the `development` repo's
  `AGENTS.md` for setup and integration testing, including in cloud sessions.
  Run `docker compose up` from `development`. The `web` service runs `npm start`
  (`astro dev`) on port 4321 behind the dev nginx proxy at
  `https://mustachebash.local.mrstache.io` or `https://mustachebash.localhost`.
- **Standalone checkout or no Compose:** Run `npm ci`, then `npm test` and
  `npm run build` natively.
- **Browser testing:** If the development API is unavailable, mock API requests
  before loading the page. Never substitute the production API.
- **Parity:** CI builds the Alpine Docker image. If native and Docker disagree,
  Docker wins.

Commands (`package.json`):

```bash
npm start / npm run dev   # astro dev
npm run build             # astro check && astro build -> dist/
npm run preview           # serve dist/
npm test                  # astro check && tsc --noEmit (what CI runs)
npm run lint              # prettier --check + eslint
npm run format            # prettier --write (see "Formatting" before using)
```

`sharp` (Astro's image optimizer) is a native binary. It only matters at build
time; there is nothing native in what ships to the browser.

## Layout

```
src/
├── layouts/Layout.astro      # the one layout: <head>, analytics tags, header/nav, footer
├── components/               # shared Astro components + tickets.ts (checkout client)
│   └── img/                  # images used by shared components
├── img/                      # shared icons/svgs
├── styles/global.css         # site-wide element and utility styles
└── pages/                    # file-based routes, one folder per route
    ├── index.astro           # /
    ├── san-diego/            # /san-diego (current event + tickets)
    ├── san-francisco/        # /san-francisco (past event, kept live)
    ├── tradition/            # /tradition ("The Bash" history)
    ├── gallery/  info/  privacy-policy/
    └── my-tickets/           # /my-tickets (React island, ticket lookup/transfer)
public/                       # copied as-is (favicons)
types.d.ts                    # global types (Band)
.do/                          # DigitalOcean staging: app spec, nginx, auth, smoke test
mustachebash.conf             # production nginx config
apple-developer-merchantid-domain-association   # Apple Pay domain file, served by nginx
```

## Architecture and patterns in use

### Pages are self-contained folders

- Each route is `src/pages/<route>/index.astro`.
- Anything that belongs only to that page sits beside it with a leading
  underscore, so Astro doesn't route it: `_img/`, `_components/`,
  `_bands.ts` (lineup data), `_copy.ts` (long-form copy), `_jsonLD.json`
  (structured data).
- Copy and lineup data live in typed TS modules next to the page, not in a CMS
  or content collection. Keep doing that unless there's a reason to change.
- Every page wraps itself in `Layout` and passes `title`, Open Graph fields, an
  `openGraphImage` imported from its own `_img/`, and optionally `jsonLD`,
  `robots` and `bodyClass`.
- Reused pieces go in `src/components/`: `PageContainer` (1230px centered
  container), `HeroBanner` (art-directed hero), `ResponsiveImage`,
  `NewsletterSignup`, `Tickets`, `GalleryPreview`, `PresaleTicker`, `Bands`.

### Images go through the build

- Import images from `src/` (never hot-link or drop them in `public/`) so Astro
  hashes and optimizes them. Use `astro:assets` `<Image>` or `ResponsiveImage`
  for normal images, and `HeroBanner` for heroes (desktop, optional AVIF, and a
  mobile crop switched at `width < 680px`).
- Prefer `.webp` (and `.avif` for heroes). Keep page images under about
  150 KB; supply a separate mobile crop where the design changes.
- Give informative images meaningful `alt` text. Use `alt=""` for decorative images.

### Interactivity: vanilla first, React only when state demands it

- The default is a plain `<script>` block inside the `.astro` file (Astro
  bundles and types it). Scripts find their elements by id or `data-*`
  attributes, and pages pass data to them through `data-*` attributes (for
  example, `Tickets` serializes `eventIds` into `data-event-ids`).
- React 19 is used for exactly one island today: `my-tickets`, mounted with
  `client:only="react"` and styled with a CSS module. Reach for React only for
  similarly state-heavy UI.
- `is:inline` scripts are only for third-party tags (gtag, Meta pixel, TikTok
  pixel) and JSON-LD. Don't use them for site logic.

### Talking to the API

- The API base URL comes only from `API_HOST` via `astro:env/client`. Build URLs
  as `${API_HOST}/v1/...`; never hard-code a host.
- Endpoints the site uses today: `GET /v1/event-settings/:eventId`,
  `GET /v1/promos/:id`, `POST /v1/orders`, `GET /v1/mytickets?t=`,
  `POST /v1/mytickets/transfers`, `POST /v1/sites/mustachebash.com/mailing-list`,
  `POST /v1/errors`.
- The API contract lives in `mustachebash/api`. If a change here needs an API
  change, that's a separate PR on the API repo.
- Which event is on sale is set by the event ID(s) passed to `<Tickets>` on
  the San Diego page.
- `tickets.ts` installs a global `error` listener that posts browser errors to
  `/v1/errors`. Keep that working.

### Checkout

- `src/components/tickets.ts` drives the whole purchase flow: loading event
  settings and products, the cart, promo links, Braintree Hosted Fields, the
  device data collector, Apple Pay, order submission and purchase analytics.
- Card data only ever goes into Braintree-hosted iframes. Never add a form
  field that collects card numbers, and never log payment payloads.
- `STAGE_PREVIEW` disables order submission and Apple Pay. Any new code path
  that creates an order, charges, transfers or emails must check it too.
- Purchase analytics (gtag, Meta, TikTok) fire after a successful order. Keep
  event names and payloads stable; marketing reports depend on them.

### Styling

- `normalize.css` plus `src/styles/global.css` for element styles and shared
  helpers (`.flex-row`, `.img-wrap`). Everything else is
  a scoped `<style>` in the component or page; React uses CSS modules.
- Sizes are `em`/`rem` with the pixel math in a comment (`/* 30/16 */`).
- Breakpoints in use: 600px (mobile), 680px (hero art direction) and 769px.
  Reuse these rather than adding new ones.
- Fonts come from Adobe Typekit (`proxima-nova`, `brandon-grotesque`,
  `league-gothic`) loaded in `Layout`.
- Respect `prefers-reduced-motion` for anything animated (see
  `PresaleTicker`) and keep `aria-*` on interactive controls.

## Environment and config

`astro.config.mjs` defines a typed env schema. All three values are
`context: 'client'`, so **they ship to the browser**:

| Var               | Purpose                                       |
| ----------------- | --------------------------------------------- |
| `API_HOST`        | API base URL                                  |
| `BRAINTREE_TOKEN` | Braintree tokenization key (public by design) |
| `STAGE_PREVIEW`   | `true` only in the staging build              |

`.env.development` (dev) and `.env.production` (Docker build) are committed
because these values are public. Never put a server secret in them or add a
non-public value to the client schema. Other config: `site` is
`https://mustachebash.com`, `trailingSlash: 'never'`, assets build to
`/assets/`, and production source maps point at
`https://mustachebash.com/assets/`.

Production builds default to the production API, even when served locally
with `npm run preview`. `STAGE_PREVIEW` disables purchases and Apple Pay,
but newsletter signups, ticket transfers and browser error reports can still
reach production. Route these requests to the development API or mock them
before testing.

## Build, CI, staging and releases

- **Dockerfile** is multi-stage on `node:24.12-alpine3.23`: `base` →
  `build-deps` (`npm ci`) → `build` (bind-mounts `src`, config and
  `.env.production`, runs `npm run build`) → `release` on `nginx:1.27.3-alpine`
  with `mustachebash.conf` and the Apple Pay file. The `staging` target is the
  same build with `STAGE_PREVIEW=true`, behind basic auth. The commented-out
  block at the top is the old single-stage file.
- Add new build inputs outside existing bind mounts to both `build` and
  `staging-build`. Both stages already mount all of `src/`.
- **CI** (`continuous-integration.yml`, on PRs): `npm cit` (install +
  `npm test`), then builds and pushes the image to `ghcr.io/mustachebash/public`
  and runs `nginx -t` in it. CI does not run `npm run lint`.
- **Staging** (`staging.yml`): manual "Run workflow" on a branch deploys to
  `https://stage.mustachebash.com` (password-protected, `noindex`, live API,
  purchases disabled). PRs touching `.do/`, the Dockerfile or the workflow run
  the staging smoke test.
- **Production** (`deployment.yml`): publishing a GitHub release builds the
  image and deploys it to DigitalOcean App Platform (`mustachebash-public`).
  Releases are tagged `vYYYY.N` (for example `v2026.17`). Never create a tag or
  release unless asked; publishing one deploys to production.

## Seasonal updates

Event-specific values are hard-coded. When rolling to a new Bash, check:

- `Layout.astro`: `upcomingBashDate`, header/menu date callouts and the
  footer copyright year.
- `san-diego/index.astro`: the event ID(s) passed to `<Tickets>`, hero, lineup
  and Open Graph text.
- `san-diego/_jsonLD.json`: event structured data.
- `PresaleTicker.astro`: the ticker message for the current tier.
- Presale-era styling flags such as `NewsletterSignup`'s `design2027` prop.

## Standards going forward

- Keep the site static. No SSR adapter, server endpoints or new runtime
  services without an explicit decision.
- Prefer vanilla TS in Astro scripts; add React only for state-heavy islands.
  Don't add a new framework, CSS system or state library.
- Add a dependency only when it clearly earns it, and commit the updated
  `package-lock.json`. Install with `npm ci`, not `npm install`, unless you are
  intentionally changing dependencies.
- TypeScript runs on Astro's `strictest` config. New code should not use
  `any`; type API responses. Import with the `@/` alias (`@/components/...`).
- New pages follow the folder pattern above, set real Open Graph data and an
  OG image, and use `robots="noindex, nofollow"` for private pages like
  `my-tickets`.
- Node is pinned in one place. Today that's the Dockerfile (24.12), while CI
  still uses 20.10; the target is a single `.nvmrc` that the Dockerfile and CI
  both follow. Don't add another place that pins a version.
- Dockerfiles stay multi-stage, with `npm ci` inside the image.
- Before pushing: `npm test` and `npm run build` must pass. Run
  `npx prettier --check` and `npx eslint` on the files you changed.

## Visual validation

- For visual changes, capture before and after screenshots at representative
  mobile (≤600px) and desktop widths. Check for horizontal overflow,
  unintended wrapping, incorrect image cropping and layout shifts.
- Test interactive changes with both keyboard and pointer input.
- Verify animations with reduced motion enabled.
- Report any visual or functional checks you couldn't complete.

## Formatting

Prettier (`prettier.config.mts`): tabs (width 4), single quotes, no trailing
commas, `arrowParens: avoid`, print width 200, 2-space YAML. `.editorconfig`
matches: tabs by default, 2 spaces for YAML and `package.json`, LF endings,
final newline.

`npm run lint` doesn't pass on `main` today: many existing files aren't
Prettier-formatted, and ESLint flags global types like `ImageMetadata` as
undefined. So:

- New files must pass Prettier and ESLint.
- In existing files, format only what you change. Don't run `npm run format`
  across the repo in a feature PR.
- Repo-wide formatting or lint config fixes go in their own PR.

## Git and PRs

- Default branch is `main`. Branch with a short prefix: `feature/…`, `fix/…`,
  `update/…`.
- One concern per PR. Describe what changes for a visitor (before/after), and
  include the before and after screenshots for visual changes.
- Don't merge your own PR, and don't publish releases or tags.

## Don't

- Don't submit real orders, transfers or newsletter signups against the
  production API, including from a cloud session or staging workaround.
- Don't edit `dist/` or `.astro/`; they're generated.
- Don't remove or move `apple-developer-merchantid-domain-association` or its
  nginx location; Apple Pay depends on it.
- Don't change analytics IDs, pixel IDs or the Braintree key without being
  asked.
- Don't bump this repo's pointer in `development`.
