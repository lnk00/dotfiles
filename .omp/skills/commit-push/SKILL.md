---
name: commit-push
description: Commit this session's changes to the NixOS dotfiles repo (/etc/nixos) and push them. Use when the user says "commit", "commit and push", "push it" or similar in this repo.
---

# Commit and push

"commit" alone: stop before the push. "push" alone, with nothing to commit: only push.

## 1. Draft

In one eval cell (JavaScript: this machine has no Python on PATH):

```js
globalThis.d = await commit.draft();
print(await sh("cd /etc/nixos && git status -sb && git log -5 --format='%h %s%n%b'"));
```

- Commit only what this session changed. Changes the draft lists as unrecorded or
  someone else's are the user's: leave them out and name them in the reply.
- Items under Review: `await d.show()`, then take only this session's lines.
- Unrelated changes: one commit each, with `await d.only("<glob>")` before each.
- A secret in the diff (token, key, password, `.env`): stop and tell the user.
- Edited since the last check? Run the cheapest check that covers the edit first.
- Nothing selected and nothing to push: say so and stop.

## 2. Message

- Subject: `<area>: <what changes for the user>`, lower case after the colon, no
  final period. The area is the program or module: `tern`, `git`, `niri`, `shell`,
  `ardia modal`; two are joined as `niri, alacritty`.
  - `git: gwt opens a tab when run in Tern`
  - `tern: unbind Ctrl+Shift+W`
- Body: why, and what isn't obvious from the diff, in short plain sentences
  wrapped at about 75 columns. Leave it out when the subject says it all.
- End with a blank line and the `Co-Authored-By:` trailer for the model in use, in
  the form recent commits have.

## 3. Commit and push

```js
await d.commit("<subject>", { body: ["<body>\n\n<trailer>"] });
print(await sh("cd /etc/nixos && git show --stat --format='%h %s%n%b' HEAD && git push 2>&1; git status -sb"));
```

- Push the current branch to its upstream. NEVER force, amend a pushed commit or
  skip hooks unless the user asks.
- Push rejected because the remote moved: `git fetch`, show the incoming commits
  and ask before rebasing or merging.

## 4. Reply

The short hash, subject, files and branch pushed to, then whether the tree is
clean (`git status -sb` shows no files and no `ahead`) or what is left in it. Say
which checks ran, or that none did.
