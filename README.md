# afterthought

A quiet journal for your Mac, with Sage, a companion who reads a page when you ask and helps you reflect on it.

## Install

You need an Apple silicon Mac and [Node.js](https://nodejs.org). For Sage, also install [Claude Code](https://claude.com/claude-code) or Codex and sign in; Sage thinks with your own subscription.

1. Download `afterthought.dmg` from the [latest release](../../releases/latest).
2. Open it and drag afterthought to Applications.
3. The first time you open it, macOS says it can't verify the app. Go to System Settings, Privacy & Security, and choose **Open Anyway**. It asks once.

## Updates

When a newer version is out, an arrow appears in the sidebar. Press it, then **Update**, then **Restart to update**. Your pages aren't touched. To know, the app asks GitHub which release is the latest when it opens and every six hours; nothing about you or your pages is sent. The [releases page](../../releases) says what changed in each.

## Privacy

Your journal lives on your Mac, in `~/Library/Application Support/afterthought`. There is no account, no tracking, and no afterthought server.

- **Sage** is Claude or ChatGPT, through your own account. The words of a page go to the one you chose when you reflect on it, and after you write, to file it under a feeling or a category of yours (Sage is told their names). When you click a ribbon on the memory tree, its page is sent once, to be summed up in a sentence. If you let Sage look back, it also reads your recent pages and some older ones together, once a day at most, when you open Looking back. Pictures and videos are never sent. Set Sage to Off in Settings and nothing you write leaves your Mac.
- **Dictation** may send your voice to Apple to be turned into text.
- **Updates** ask GitHub for the newest version and send nothing about you or your pages.

The app doesn't encrypt your pages, so keep a password on your Mac. The full page is in Settings, Privacy.
