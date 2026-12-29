# maicenta.com

Static marketing and documentation site for MAICENTA, built with
[Astro](https://astro.build). No backend, no cookies, no third-party scripts.

## Structure

```text
src/
  config.ts              Site URLs, contact address, launch state of MAICENTA Sync
  i18n/en.ts, de.ts      All UI copy, typed so both languages stay in sync
  data/supporters.ts     Patreon supporters shown on /support (add with consent)
  layouts/Base.astro     Head, hreflang alternates, header and footer
  pages/index.astro      Root: picks the browser language, falls back to /en/
  pages/[lang]/          One template per page, rendered for every locale
  content/docs/<lang>/   Documentation articles (Markdown)
  content/legal/<lang>/  Imprint and privacy policy (Markdown)
public/
  branding/              Copies of assets/branding used by the site
  _headers               Security headers for the static assets
```

Routes are `/en/...` and `/de/...`. Keep documentation slugs identical in both
language folders so the language switcher can swap the prefix.

## Development

```sh
npm install
npm run dev      # http://localhost:4321
npm run check    # type-check and validate content frontmatter
npm run build    # writes dist/
```

Requires Node 22 or newer.

## Adding a language

1. Add the locale to `locales` in `src/config.ts` and `astro.config.mjs`.
2. Create `src/i18n/<lang>.ts` typed as `Translations` and register it in
   `src/i18n/index.ts`.
3. Add `src/content/docs/<lang>/` and `src/content/legal/<lang>/` with the same
   file names as the English folder.

## Turning on MAICENTA Sync

Set `available`, prices and the checkout and customer-portal URLs in `sync` in
`src/config.ts`. The pricing page switches from "planned" to live buttons.

## Deployment

The site is deployed by Cloudflare's Git integration as a Worker with static
assets (project `maicenta`, config in `wrangler.jsonc`). Cloudflare builds
every push and publishes `main` to maicenta.com; other branches get preview
URLs. Settings in the Cloudflare project:

- Root directory: `website`
- Build command: `npm run build`
- Deploy command: `npx wrangler deploy`

`.github/workflows/website.yml` only verifies that the site type-checks and
builds; it does not deploy. Point the `maicenta.com` custom domain at the
Worker in the Cloudflare dashboard.

### Rebuild after a release

The download page reads the newest GitHub release at build time. After
publishing a release, `.github/workflows/release.yml` therefore calls a
Cloudflare deploy hook that rebuilds and deploys `main`. One-time setup:

1. In the Cloudflare dashboard, open Workers & Pages → `maicenta` → Settings →
   Builds → Deploy Hooks. Create a hook, for example `github-release`, for the
   branch `main` and copy its URL.
2. In the GitHub repository, open Settings → Secrets and variables → Actions
   and save the URL as the repository secret `CLOUDFLARE_DEPLOY_HOOK_URL`, or
   run `gh secret set CLOUDFLARE_DEPLOY_HOOK_URL` and paste it.

No other secret is needed: no Cloudflare API token and no account ID. Treat the
URL like a password, because anyone who has it can start builds. If it leaks,
delete the hook, create a new one and update the secret.

Without the secret the step is skipped silently. If the call fails, the release
stays published and the workflow run shows a warning. To test the hook without
a release, run `curl -X POST "<hook URL>"`; a new build should appear in the
Cloudflare dashboard.

## License

Code in this directory is MPL 2.0 like the rest of the repository. Texts,
documentation and brand assets are reserved, see [LICENSE.md](LICENSE.md).
