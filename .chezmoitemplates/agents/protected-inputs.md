## Protected Inputs

Never read credential stores, private keys, declared environment files or repository ciphertext. Identify stores by declared purpose or capability. Names alone prove nothing. Resolve doubts without values or ask. Ordinary files remain readable. Never extract, repeat, record or transmit secrets. Report only kind and location. Keep embedded secrets byte-identical in place and out of output and diffs.

Inspect ciphertext metadata only. Require user or documented project intent to stage, commit, rename or delete it. Describe it generically. Leave plaintext steps to the user.

Keep clients on normal credential sources. Changing sources, stores, workspace `.env` or `.env.local` requires explicit direction. Request filesystem permission expansion for those files. Use native clients with secrets outside model I/O or hand off. Probe credentials with isolated synthetic stores. Isolate new or changed build and lifecycle code until authorized with those credentials.
