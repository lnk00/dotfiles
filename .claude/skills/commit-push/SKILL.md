---
name: commit-push
description: Commit this session's changes to the NixOS dotfiles repo (/etc/nixos) and push them. Use when the user says "commit", "commit and push", "push it" or similar in this repo.
---

# Commit and push

"commit" alone: stop before the push. "push" alone, with nothing to commit: only push.

Plain git, so that it works in Claude Code and in omp.

## 1. Look

```bash
cd /etc/nixos && git status -sb && git diff HEAD && git log -5 --format='%h %s%n%b'
```

`git diff HEAD` leaves out untracked files: read those too.

- Commit only what this session changed. Any other change, or one you can't place, is
  the user's: leave it out and name it in the reply.
- Unrelated changes: one commit each.
- A secret in the diff (token, key, password, `.env`): stop and tell the user.
- Edited since the last check? Run the cheapest check that covers the edit first. A
  flake doesn't see untracked files: `git add -N <file>` before evaluating.
- Nothing to commit and nothing to push: say so and stop.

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

Name the files; never `git add -A`, `git add .` or `git commit -a`.

```bash
cd /etc/nixos && git add <files> && git diff --cached --stat && git commit -F - <<'MSG'
<subject>

<body>

<trailer>
MSG
```

- The index may already hold changes that don't belong in this commit: check the
  `--cached` stat, and `git restore --staged <file>` takes one out.
- Only some lines of a file: `git add -p` needs a terminal, so write a patch with just
  those hunks to a temporary file and `git apply --cached` it. Then read
  `git diff --cached` before committing. The working tree stays as it is.
- Commits are signed. If gpg fails or waits for a passphrase, stop and tell the user;
  never turn signing off.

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
