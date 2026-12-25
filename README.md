# afterthought

A quiet journal for your Mac, with Sage, a companion who reads a page when you ask and helps you reflect on it.

## Install

You need an Apple silicon Mac and [Node.js](https://nodejs.org). For Sage, also install [Claude Code](https://claude.com/claude-code) or Codex and sign in; Sage thinks with your own subscription.

1. Download `afterthought.dmg` from the [latest release](../../releases/latest).
2. Open it and drag afterthought to Applications.
3. The first time you open it, macOS says it can't verify the app. Go to System Settings, Privacy & Security, and choose **Open Anyway**. It asks once.

## Updates

When a newer version is out, an arrow appears in the sidebar. Press it, then **Update**, then **Restart to update**. Your pages aren't touched. To know, the app asks GitHub which release is the latest when it opens and every six hours; nothing about you or your pages is sent. The [releases page](../../releases) says what changed in each.

## Your pages

Pages are kept on your Mac, in `~/Library/Application Support/afterthought`. When Sage reads a page, its words go to Claude or ChatGPT. Pictures and videos never do.
