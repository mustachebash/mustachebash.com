![](https://github.com/mustachebash/mustachebash.com/workflows/Continuous%20Integration/badge.svg) ![](https://github.com/mustachebash/mustachebash.com/workflows/Deployment/badge.svg)

# mustachebash.com Public Site Source

Standalone development environment for the static site files for https://mustachebash.com

## Getting Started

### Dev Environment setup:

In order to do any meaningful development, you'll need to get the API up and running as well. Refer to https://github.com/mustachebash/dev for directions. Do not clone this repo directly

## Deploy staging

The **DigitalOcean staging** workflow builds the selected branch and deploys a separate
App Platform app at `https://stage.mustachebash.com`. It uses the live API for ticket
data and disables purchase submission, including Apple Pay, in the preview.

The workflow shares the `DIGITALOCEAN_PAT` secret used by production and uses
the built-in `GITHUB_TOKEN` to push the image. Make these secrets available to
the staging job.

| Secret | Value |
| --- | --- |
| `DIGITALOCEAN_PAT` | The existing App Platform token. It needs permission to create the staging app on the first run and update it on later runs. |
| `GHCR_CREDENTIALS` | Reuse a shared registry pull secret if it has access to the private `mustachebash/public-staging` package. Otherwise, set `username:token` in the `staging` environment using a GitHub personal access token (classic) with `read:packages`. DigitalOcean uses it to pull the image even after the Actions job ends. |
| `STAGE_HTPASSWD_B64` | Base64-encoded bcrypt htpasswd entries for the `staging` environment. |

To enter a password interactively and upload the encoded entry without printing it, run
`htpasswd -nB preview | base64 | tr -d '\n' | gh secret set STAGE_HTPASSWD_B64 --env staging`.

Once the workflow is on `main`, choose **Actions → DigitalOcean staging → Run workflow**
and select the branch to preview. The first run creates `mustachebash-stage`.
Use the DNS target shown in its App Platform settings to add the `stage` record, then
wait for its TLS certificate. Confirm an unauthenticated request returns
`401` and `X-Robots-Tag: noindex` on both the custom and DigitalOcean hostnames.
After signing in on the custom hostname, check that the ticket selector loads live data.
