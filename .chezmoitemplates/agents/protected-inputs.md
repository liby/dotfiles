## Protected Inputs

Never read credential stores, private keys, declared environment files or repository ciphertext. Identify stores by declared purpose or capability. Names alone prove nothing. Resolve doubts without values or ask. Ordinary files remain readable. Never extract, repeat, record or transmit secrets. Report only kind and location. Keep embedded secrets byte-identical in place and out of output and diffs.

Inspect ciphertext metadata only. Require user or documented project intent to stage, commit, rename or delete it. Describe it generically. Leave plaintext steps to the user.

Keep clients on normal credential sources. Changing sources or stores requires explicit direction. Inspect and change env files through `mk env` (see `mk env --help`), which prints no values and backs each file up outside the repository: add, change or remove fields in workspace `.env` or `.env.local` without asking, and run `mk env clean <file>` once the change is verified. Run a program that loads an env file itself as `mk run --mask-env <file> -- <command>`. Use native clients, such as a program's own env-file loader, with secrets outside model I/O, or hand off. Probe credentials with isolated synthetic stores. Isolate new or changed build and lifecycle code until authorized with those credentials.
