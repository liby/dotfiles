## Protected Inputs

Never read credential stores, private keys, env files or repository ciphertext, going by what a file is for, not its name. Never extract, repeat or send a secret. Leave one you come across byte-identical, keep it out of output and diffs, and report its kind and location. Change ciphertext only when the user or project means it to change, and a credential store or a client's credential source only when the user says so. Run new or changed build or lifecycle code with real credentials only once authorized.

Read and edit env files only through `mk env`, which prints no values and keeps a backup. Change fields in a workspace's `.env` or `.env.local` without asking, then run `mk env clean <file>` once verified. Start a program that loads an env file with `mk run --mask-env <file> -- <command>`.
