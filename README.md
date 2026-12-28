# afterthought

A quiet journal for your Mac, with Sage, a companion who reads a page when you ask and helps you reflect on it.

**[Download for Mac](../../releases/latest/download/afterthought.dmg)** · Apple silicon (M1 or newer) · [How to install](#install)

<p align="center">
  <img src="docs/journal.webp" alt="Writing a new page in afterthought: a few lines typed on the page, then in focus mode, then a short conversation with Sage about it, and the page saved to the wall with a ribbon in the colour of its mood" width="860">
</p>

## What it does

- **A page to write on.** Pages save themselves as you write. Add pictures and videos and place them where you like, or press the mic and speak.
- **Focus mode.** Everything but your words steps away. Press the ring at the top, or ⌘⇧F.
- **Sage.** Each page has a Reflection side. Sage reads the page, says what it notices and asks a question, and you can write back.
- **Ribbons for moods.** Sage gives each page a ribbon for how it feels, from happy to low, and the light at the top of the page takes on its colours. Filter your pages by ribbon, or sort them into categories of your own.
- **The memory tree.** In Looking back, every page is a ribbon on a tree. Turn it, zoom in, and click a ribbon to remember that day.
- **Dark and warm.** A very dark brown, easy on the eyes at night. Light mode is coming soon.

<p align="center">
  <img src="docs/memory-tree.webp" alt="The memory tree in afterthought: a bare tree hung with coloured ribbons turns slowly, and clicking a golden ribbon opens a short summary of a birthday dinner" width="860">
</p>

Download the full-quality videos: [writing and reflecting](docs/journal.mp4?raw=true) (50 seconds), [the memory tree](docs/memory-tree.mp4?raw=true) (36 seconds). The pages in both are made up, and so are Sage's replies.

## Install

You need a Mac with Apple silicon.

1. **Get Node.js**, which afterthought runs on. Download it from [nodejs.org](https://nodejs.org) and install it.
2. **Get afterthought.** [Download `afterthought.dmg`](../../releases/latest/download/afterthought.dmg), open it, and drag afterthought to Applications.
3. **Open it.** The first time, macOS says it can't verify the app, because it isn't notarized by Apple. Go to System Settings, Privacy & Security, scroll to Security and choose **Open Anyway** beside afterthought. It asks once.

You can start writing now. Sage is optional.

## Connect Sage

Sage thinks with a Claude or ChatGPT subscription you already have. afterthought never sees your password. Set up one of these, then choose it in Settings:

- **Claude.** Install [Claude Code](https://claude.com/claude-code), then run this in Terminal and sign in:

  ```sh
  claude auth login
  ```

- **ChatGPT.** Install [Codex](https://developers.openai.com/codex/cli), then run this in Terminal and sign in:

  ```sh
  codex login
  ```

## Updates

When a newer version is out, an arrow appears in the sidebar. Press it, then **Update**, then **Restart to update**. Your pages aren't touched. To know, the app asks GitHub which release is the latest when it opens and every six hours; nothing about you or your pages is sent. The [releases page](../../releases) says what changed in each.

## Privacy

Your journal lives on your Mac, in `~/Library/Application Support/afterthought`. There is no account, no tracking, and no afterthought server.

- **Sage** is Claude or ChatGPT, through your own account. The words of a page go to the one you chose when you reflect on it, and after you write, to file it under a feeling or a category of yours (Sage is told their names). When you click a ribbon on the memory tree, its page is sent once, to be summed up in a sentence. If you let Sage look back, it also reads your recent pages and some older ones together, once a day at most, when you open Looking back. Pictures and videos are never sent. Set Sage to Off in Settings and nothing you write leaves your Mac.
- **Dictation** may send your voice to Apple to be turned into text.
- **Updates** ask GitHub for the newest version and send nothing about you or your pages.

The app doesn't encrypt your pages, so keep a password on your Mac. The full page is in Settings, Privacy.

## Run from source

Needs [Node.js](https://nodejs.org). There is nothing else to install.

```sh
git clone https://github.com/shrutiier/afterthought.git
cd afterthought
node server.js
```

Then open http://localhost:4321. Pages you write this way are kept in `entries.json` in that folder, apart from the app's, and git ignores them.

To build the Mac app you also need Apple's command line tools (`xcode-select --install`). This puts it in the Applications folder inside your home folder, replacing a copy already there:

```sh
sh mac/build.sh
```

To run the tests, on a Mac:

```sh
node test.js
```

They use a throwaway journal and stand-ins for Claude and GitHub, so no account is touched.

## Where things are

| Path | What it is |
| --- | --- |
| `index.html` | Everything you see: the pages, Sage, the memory tree, settings |
| `server.js` | Keeps your pages on your Mac and passes them to Claude or ChatGPT when Sage is asked |
| `update.js` | Checks for a new version and installs it |
| `mac/` | The Mac app around it, its icon, and the build and release scripts |
| `test.js` | The tests |
| `fonts/` | Instrument Serif and Inter, under their [open licence](fonts/LICENSE.txt) |
| `docs/` | The videos on this page |
