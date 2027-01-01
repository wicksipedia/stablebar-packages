# StableBar packages by wicksipedia

Widgets for [StableBar](https://github.com/stablebox/StableBar). Each folder in `packages/` is one
package, and this repository publishes them all as one StableBar source.

| Package | What it does |
| --- | --- |
| [Keep awake](packages/keep-awake/README.md) | Keeps your Mac awake for a set time or until you stop it, with no other app. It can keep the Mac awake with the lid closed and the display dimmed, stop at a battery level, and keep the screen from locking. |
| [GitHub pull requests](packages/github-prs/README.md) | Counts the pull requests you opened by stage, lists them by repository with stacks in order, and lets you mark one read until it changes. It reads GitHub through [`gh`](https://cli.github.com). |
| [AirPods](packages/airpods/README.md) | Shows the battery of your AirPods Pro or AirPods Max in the bar, with a bar for each earbud and the case, and switches noise control from the popup. |
| [PowerPoint Presenter](packages/powerpoint-presenter) | Hides StableBar on all displays during a full-screen Microsoft PowerPoint slide show and shows it again when the show ends. |
| [ChatGPT Dot](packages/chatgpt-dot/README.md) | Click your Dot’s avatar to open the conversation panel. |

## Install

Run this in Terminal on your Mac:

```sh
open 'stablebar://add-source?name=wicksipedia&url=https://raw.githubusercontent.com/wicksipedia/stablebar-packages/store/index.json&id=wicksipedia'
```

StableBar opens **Settings → Store → Sources…** with the source filled in. Choose **Add source**,
then find the packages in the Store and choose **Get**. To add the source by hand, use this index
URL:

```text
https://raw.githubusercontent.com/wicksipedia/stablebar-packages/store/index.json
```

To try a change before you publish it, choose **Settings → Store → Open a folder…** and pick the
package's folder.

## Publishing

Raise `version` in the package's `package.json` and push to `main`. The Publish workflow builds
every package with `StableBar --build-source`, adds the Store category and symbol from
`listing.json`, and commits the archives and `index.json` to the `store` branch. StableBar never
replaces a version it has published, so every change needs a new version.
