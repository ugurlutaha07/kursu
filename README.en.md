<div align="center">

<img src="build/icon.png" alt="Kürsü" width="128">

# Kürsü

**The side of YouTube that teaches.**

A Mac app for browsing educational YouTube videos by topic, with the rest filtered out.

[Türkçe](README.md) · [English](README.en.md)

<img src="docs/kesfet.png" alt="Explore screen" width="860">

</div>

*Kürsü* is Turkish for lectern. The interface is available in Turkish and English.

## Why

You open YouTube to learn baking, guitar or Python, something unrelated shows up in the sidebar, and an hour is gone. Kürsü sends your search to YouTube and shows you only the results that teach something.

## Features

- **Topics.** 15 branches and 115 topics, from languages to home repair and from code to documentaries. Each has its most watched videos, playlists made by others, and videos from this year. Some topics differ between languages.
- **Education filter.** Results are filtered by YouTube's own category and by title. Categories do not depend on language, so it works in every language.
- **Calm watching.** No recommendations, comments, Shorts or autoplay. Move to another page and the video continues in a small player in the sidebar.
- **Library.** Likes, watch later, playlists, followed channels and your own collections. Drag videos in and rearrange them.
- **Timed notes.** Press `N` and write. Click the time to jump back. Notes export as Markdown.
- **Review.** Videos you want to remember come back after 1, 7 and 30 days.
- **Pick up where you left off.** Unfinished videos wait on the first screen, and playlists show what you have finished.
- **You decide.** Put back a wrongly filtered video, always allow a channel, or hide it.

<img src="docs/dal.png" alt="The Code branch" width="860">

<img src="docs/liste.png" alt="A playlist" width="860">

## How the filter decides

Each circle above the search results is one result: filled means passed, small means filtered out.

1. Your own choices (allowed videos, allowed or hidden channels) come first.
2. Playlists that YouTube labels as courses pass.
3. Titles that are clearly educational pass.
4. For the rest, the category is read from YouTube. Education passes; music, gaming and entertainment are filtered out; for those in between, the title decides.

Filtered results stay below the list with the reason. The filter is not perfect, since uploaders choose the category themselves.

## Relationship with YouTube

- Videos play on YouTube's own watch page, in its own player. Nothing is downloaded, copied or republished.
- **Video ads are never blocked or skipped.** They play as they do on YouTube. You can sign in if you have Premium.
- Sponsored cards in search results and the sidebar of the watch page are not shown.
- There is no server in between. Requests go straight from your computer to YouTube. Your library, notes and settings stay on your computer, and likes are not sent to your YouTube account.
- Google may refuse sign-in inside app browsers. The app works without signing in.

Kürsü is an independent project, not affiliated with or endorsed by YouTube or Google. YouTube is a trademark of Google LLC. The [YouTube Terms of Service](https://www.youtube.com/t/terms) apply. Because the app reads YouTube's page layout, it may need an update when YouTube changes it.

## Install

Requires macOS 14 or later. Get the package from [Releases](https://github.com/ugurlutaha07/kursu/releases/latest). It is not notarized by Apple; if macOS warns you, choose "Open Anyway" in System Settings › Privacy & Security.

Building from source requires Xcode 26 or later:

```bash
git clone https://github.com/ugurlutaha07/kursu.git
cd kursu
./scripts/paketle.sh
open "dist/Kürsü.app"
```

`swift test` runs the tests. The first Electron version, which ran on Windows and Linux, is at the `electron-1.0` tag and is no longer developed.

## Shortcuts

| Key | Action |
| --- | --- |
| `⌘K` | Search |
| `Space` | Play, pause |
| `←` `→` | Back or forward 10 seconds |
| `N` | Write a note at this moment |
| `⌘L` | Like |
| `⌘N` | New collection |
| `⇧⌘→` | Next video |
| `⌘[` | Go back |

## Structure

| Folder | Purpose |
| --- | --- |
| `Sources/KursuCore` | Filter, reading YouTube, topic tree and library |
| `Sources/Kursu` | SwiftUI interface and player |
| `Tests/KursuCoreTests` | Core tests |

To add a topic, add a line to [`Topics.swift`](Sources/KursuCore/Topics.swift). To add filter words for your language, see [`EducationFilter.swift`](Sources/KursuCore/EducationFilter.swift).

## License

[MIT](LICENSE) © 2026 Taha Uğurlu
