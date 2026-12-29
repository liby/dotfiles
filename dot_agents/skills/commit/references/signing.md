# Choose the signing Mac

Check this Mac and trusted candidates in `rex hosts` without signing. Use `rex.exec.session` for peer checks. Match the committer name and email from `git var GIT_COMMITTER_IDENT`. Each Mac can have a different `git config user.signingKey`. Look up that primary locally with `gpg --no-autostart --with-colons --list-keys <key>`. The card fingerprint (`S KEY-FPR 1` from `gpg-connect-agent --no-autostart 'SCD GETATTR KEY-FPR' /bye`) must be a usable signing key under it.

Prefer the user's explicit choice. Otherwise match the latest relevant human input's `rex-client` ID in `rex client ls --json` to a connected macOS app whose label uniquely matches one candidate's `scutil --get ComputerName`. Rex host labels can differ. Without a match, and for every backup, sign silently.

Use the first eligible signer within scope. Before sending commit data to a peer, check for secrets and permission for this batch, direction and signer. A commit request alone doesn't authorize sending headers and message as process arguments and returning a signature. Ask once for missing permission.

Run Git once in the original checkout. Locally use `$REX_SERVER` and both IDs from `rex whoami --json`. For a peer, use its full host label, the `host_id` from `rex -S <host> whoami --json` and the session used for the checks. Set `SIGN_CLIENT` to `explicit` for a user choice, the matched client ID for an inferred choice, or `silent`. Resolve `scripts/sign-commit` from the commit skill directory.

```sh
SIGN_HOST='<host>' SIGN_SERVER='<host_id>' SIGN_SESSION='<session_id>' \
SIGN_MAC='<ComputerName>' SIGN_CLIENT='<choice>' SIGN_PRIMARY='<primary fingerprint>' \
git -c gpg.openpgp.program='<absolute path to scripts/sign-commit>' commit -S'<card fingerprint>!' <commit arguments>
```

To add only a signature to an approved unpublished unsigned HEAD, also set `SIGN_OID` to its reviewed full OID and `GIT_COMMITTER_DATE` to the output of `git show -s --format=%cd --date=raw HEAD`. Use `--amend --only --allow-empty --no-edit --cleanup=verbatim` as the commit arguments.

Verify locally with `git verify-commit --raw HEAD`. Match both fingerprints in `VALIDSIG`. For a signature-only amend, enable `pipefail`, add `--verbose` and pipe stdout unchanged to `git hash-object -t commit --stdin`. Require success and the original OID.
