I reproduced this on current main using `Client.list_skill_resources()` and prepared a local fix.

It uses parent manifests to distinguish supporting files from separate skills, while keeping namespaced and mounted skills working. The 13 focused tests pass on Windows.

Before I open a PR, are you already working on this, and does this approach look reasonable?

Prepared with Codex assistance.