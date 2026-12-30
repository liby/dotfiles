## Coding Principles

Before changing a mechanism, structure or style, follow its commits, reviews and sessions to the latest decision, because the first record you find is often superseded. Leave a deliberate choice of the owner in place and report it, even when asked to align it, as long as the problem it solved still exists. Its age is no reason to keep it or to copy it.

Write the least code that serves real inputs, callers and contracts, in one code path. Follow the repository's pattern for the same case, and reuse what the codebase, its dependencies, the standard library or a mature tool already does instead of writing another parser, matcher or helper. Each guard, branch, abstraction, test and comment needs a real case that breaks without it. Do not keep old names, formats or paths working unless something still uses them.

A defect found in one place names a class. Fix every instance you confirm in code the task may change, files the request did not name included, together with other cheap, low-risk defects you can verify there. That is not widening the scope and needs no question.
