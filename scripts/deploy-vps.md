# Weekly VPS deploy

GitHub Actions checks pull requests targeting `main`. On GitHub, protect
`main` by requiring pull requests and the `build` status check, with no
bypass for routine pushes. The VPS trusts the history on `main`. It does not
query GitHub Actions for run results.

Use the existing production checkout and the same user and Docker context
that currently deploy the site. The Hub container must already be running.
The VPS needs outbound HTTPS, Bash, Git, Docker Compose, Python 3 and
`flock`. No inbound SSH changes, deploy secrets in GitHub or new runner are
needed. Keep local files such as a Compose `.env` out of Git.

After merging this setup, update the production checkout manually and run
`bash scripts/deploy-vps.sh` from that checkout once over the VPN. This is a
real deploy, not a dry run. Verify the output before scheduling it. Add an
entry like this to the deployment user's crontab, replacing both paths:

```cron
PATH=/usr/local/bin:/usr/bin:/bin
0 4 * * 0 cd /absolute/path/to/Cluyverth-Hub && /bin/bash scripts/deploy-vps.sh >> /absolute/writable/path/hub-deploy.log 2>&1
```

This runs Sundays at 04:00 in the VPS's cron timezone. Keep or rotate the
log and inspect it if a release does not appear. The first run deploys even
if the checkout is current. Later runs skip a commit already verified.
The checkout is left detached at the selected commit. Use the same script
for an immediate update instead of pulling into that checkout.

A failed build or a changed inline CSP bootstrap stops before replacing the
container. Handle bootstrap changes manually using the production CSP
instructions in the README. If the public homepage or RSS check fails, the
script logs the failure and leaves the release unverified. It does not
roll back the running container automatically. If you need to roll back manually, disable the
schedule first so it does not redeploy the failed revision.
