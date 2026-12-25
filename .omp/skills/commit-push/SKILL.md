---
name: commit-push
description: Commit this session's changes to the NixOS dotfiles repo (/etc/nixos) and push them. Use when the user says "commit", "commit and push", "push it" or similar in this repo.
---

# Commit and push

"commit" alone: stop before the push. "push" alone, with nothing to commit: only push.

## 1. Draft

In one JavaScript eval cell (reference: `help://eval/commit`):

```js
globalThis.d = await commit.draft({ repo: "/etc/nixos" });
print(await sh("cd /etc/nixos && git status -sb && git log -5 --format='%h %s%n%b'"));
print(await d.diff({ silent: true }));
```

- Commit only what this session changed. Changes the draft lists as unrecorded or
  someone else's are the user's: leave them out and name them in the reply. The
  exception is what a program you ran wrote (`nix flake update`, a formatter):
  `await d.take("<path>")`.
- Items under Review: `await d.show()`, then take only this session's lines.
- Unrelated changes: one commit each, with `await d.only("<glob>")` before each.
- A secret in the diff (token, key, password, `.env`): stop and tell the user.
- Edited since the last check? Run the cheapest check that covers the edit first. A
  flake doesn't see untracked files: `git add -N <file>` before evaluating.
- Nothing selected and nothing to push: say so and stop.

## 2. Message

- Subject: `<area>: <what changes for the user>`, lower case after the colon, no
  final period. The area is the program or module: `tern`, `git`, `niri`, `shell`,
  `ardia modal`; two are joined as `niri, tern`.
  - `git: gwt opens a tab when run in Tern`
  - `tern: unbind Ctrl+Shift+W`
- Body: why, and what isn't obvious from the diff, in short plain sentences
  wrapped at about 75 columns. Leave it out when the subject says it all.
- End with a blank line and the `Co-Authored-By:` trailer for the model in use, in
  the form recent commits have.

## 3. Commit

```js
await d.commit("<subject>", { body: "<body>\n\n<trailer>" });
print(await sh("cd /etc/nixos && git show --stat --format='%h %G? %s%n%b' HEAD"));
```

- Never build the commit with `git add`, `git commit -a`, `git stash` or `git restore`:
  the draft leaves the index and the user's work as they are.
- HEAD moved under the draft: draft again.
- Commits are signed (`%G?` prints `N` for one that isn't). If gpg fails or waits for
  a passphrase, stop and tell the user; never turn signing off.

## 4. Push

```bash
cd /etc/nixos && git log --stat --format='%h %s' @{u}..HEAD && git push 2>&1; git status -sb
```

- Push the current branch to its upstream. NEVER force, amend a pushed commit or
  skip hooks unless the user asks.
- Push rejected because the remote moved: `git fetch`, show the incoming commits
  and ask before rebasing or merging.

## 5. Reply

The short hash, subject, files and branch pushed to, then whether the tree is
clean (`git status -sb` shows no files and no `ahead`) or what is left in it. Say
which checks ran, or that none did.
