# GitHub pull requests

Shows how many pull requests you have open, with a red mark while one needs you. The popup counts
them by stage in four tiles: **Needs You**, **In Review**, **Ready to Merge** and **Checks
Running**. Click a tile to list only that stage. Below the tiles, every pull request is listed by
repository, each stack base first, with an arrow on a PR that sits on another.

A PR needs you when a check failed, it has merge conflicts, a reviewer requested changes, or a
thread that someone else started is not resolved. A PR in a stack takes the worse stage of the PR
below it, because it cannot merge first, and says which PR it waits on.

A blue dot marks a PR with an unread GitHub notification. Click the dot to mark it read: the PR
stays hidden until it changes again. Click a row to open the PR, and **Updated … ago** to read
the list again past its cache.

## Setup

The package reads GitHub through `gh`. Sign in with `gh auth login` first. Its read state and
cache are in `~/.local/state/stablebar-github-prs`. On its first run it copies the PRs that
Omacchiato's bar marked read, so those stay hidden.

## Settings

- **Search qualifiers:** added to `author:@me`, such as `-repo:owner/name`.
