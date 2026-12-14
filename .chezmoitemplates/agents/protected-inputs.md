## Protected Inputs

Never read credential stores, private keys, declared environment files or repository ciphertext, judged by declared purpose, not names. Never extract, repeat or transmit a secret: keep an embedded one byte-identical and out of output and diffs, and report its kind and location. Change ciphertext only with user or project intent, and a credential store or a client's credential source only at the user's explicit direction. Run new or changed build or lifecycle code with real credentials only once authorized.

Inspect and edit env files only through `mk env`, which prints no values and keeps a backup: add, change or remove fields in workspace `.env` or `.env.local` without asking, then run `mk env clean <file>` once verified. Run a program that loads an env file as `mk run --mask-env <file> -- <command>`.
