<div align="center">

<img src="build/icon.png" alt="Kürsü" width="128">

# Kürsü

**Watch lessons on YouTube without the distractions.**

A desktop app that searches YouTube and shows only educational videos. macOS, Windows and Linux.

[Türkçe](README.md) · [English](README.en.md)

<img src="docs/arama.png" alt="Search results" width="860">

</div>

## Why

You open YouTube for a lesson, something unrelated shows up in the sidebar, and an hour is gone. Leaving YouTube is not an answer either, because the lessons are there. Kürsü (Turkish for "lectern") sits in between: searches go to YouTube, and you see only what teaches.

## Features

- **Education filter.** Results are filtered by YouTube's own category and by title. Categories do not depend on language, so it works in any of them.
- **Quiet player.** No recommendations, comments, Shorts, end cards or autoplay.
- **Courses and playlists.** Lessons stay in order and show what you have finished.
- **Timed notes.** Press `N` and write. Click a note to jump to that moment. Export as Markdown.
- **Resume.** Unfinished lessons wait on the start screen.
- **You have the last word.** Put back a video, always allow a channel, or hide one.
- **Text only.** Thumbnails can be turned off. Light and dark themes, Turkish and English interface.

<img src="docs/izleme.png" alt="Player" width="860">

## How the filter decides

Each circle above the results is one result: filled ones passed, small ones were filtered out.

1. Your own choices (allowed videos, allowed or hidden channels) come first.
2. Playlists that YouTube marks as courses pass.
3. Titles that are clearly lessons pass.
4. For the rest, the category is read from YouTube. Education passes; music, gaming and entertainment do not; for categories in between, the title decides.

Filtered results are listed below with the reason. The filter is not perfect, since uploaders choose the category. The rules are in [`src/filter.js`](src/filter.js); adding words for your language is enough to improve it.

## Relationship with YouTube

- Videos play on YouTube's own watch page, in its own player. Nothing is downloaded, copied or rebroadcast.
- **Video ads are not blocked or skipped.** They play as they do on YouTube. Premium members can sign in.
- Sponsored cards in search results and the watch page sidebar are not shown.
- There is no server in between. Requests go straight from your computer to YouTube. History, notes and settings stay on your computer.
- Google may refuse sign-in inside embedded browsers. The app works without signing in.

Kürsü is an independent project. It is not affiliated with or endorsed by YouTube or Google. YouTube is a trademark of Google LLC. The [YouTube Terms of Service](https://www.youtube.com/t/terms) apply when you use it. Because the app reads YouTube's page layout, it may need an update when that layout changes.

## Install

Packages are on the [Releases](https://github.com/ugurlutaha07/kursu/releases/latest) page. They are not signed. If macOS warns you on first launch, choose "Open Anyway" in System Settings › Privacy & Security.

To run from source you need Node.js 22 or later:

```bash
git clone https://github.com/ugurlutaha07/kursu.git
cd kursu
npm install
npm start
```

`npm test` runs the tests, `npm run package` builds a package for your system.

## Shortcuts

| Key | Action |
| --- | --- |
| `⌘K` / `Ctrl+K` | Search |
| `N` | Write a note at the current moment |
| `Space` | Play, pause |
| `←` `→` | Back, forward 10 seconds |
| `Esc` | Go back |

## License

[MIT](LICENSE) © 2026 Taha Uğurlu. The Archivo typeface is distributed under the [SIL Open Font License](app/fonts/OFL.txt).
