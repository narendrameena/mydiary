# My Diary

A quiet, private journal for the Mac. One page, your words, nothing else on screen.
Entries are encrypted on disk, unlock with Touch ID, and can sync to your own Google Drive.

My Diary is a personal project shared as-is. It is not signed or notarized by Apple and
comes with no warranty. Keep your own backups.

## Features

- **A calm page.** Serif type, a line length that is comfortable to read, and controls that
  fade while you type.
- **Two journals.** Switch between *Personal* and *Research* with one click. Each has its own
  entries, calendar and streak.
- **Lock and encryption.** Touch ID (or your Mac password) opens the diary. Every entry, photo
  and backup is encrypted with AES-256. A passphrase you choose opens the diary on another Mac.
- **Auto-lock.** Locks after a period without typing, when the screen sleeps or locks, and
  with Cmd + L.
- **Google Drive sync (optional).** Encrypted files are copied to a folder in your own Google
  Drive through the Google Drive desktop app. The app never asks for your Google password.
- **Writing help.** Spelling and grammar checking as you type, a *Check* button with one-click
  fixes, and *Reword*, which suggests better wording for a line or paragraph using the
  language model built into the Mac. Suggestions use refined, polite British English by
  default; British plain and American English can be chosen in Settings.
- **Page style.** Justified or left-aligned text, first-line indent, paragraph spacing.
- **Colour themes.** Five light, five dark, or follow the system. Liquid Glass surfaces on
  macOS 26 and newer.
- **Calendar, search, tags, mood and photos.**
- **Careful with your words.** Saves automatically while you type, keeps earlier versions of
  entries for 90 days, and never deletes anything through sync.

## Requirements

- macOS 13 (Ventura) or newer. The app was built and used on macOS 26 on Apple silicon;
  other versions are untested.
- The download is a universal app for both Apple silicon and Intel Macs. It has only been
  run on Apple silicon; the Intel version is untested.
- *Reword* needs Apple Intelligence (macOS 26 or newer, turned on in System Settings).
  Everything else works without it.
- Touch ID is optional. On a Mac without it, you unlock with your Mac password.
- Google Drive sync needs [Google Drive for desktop](https://www.google.com/drive/download/).

## Install

1. Download **[My-Diary.zip](https://github.com/narendrameena/mydiary/raw/main/download/My-Diary.zip)**.
2. Double-click the zip to unpack it, then drag **My Diary** into your **Applications** folder.
3. Double-click **My Diary**. The first time, macOS blocks it, because the app is not signed
   with an Apple developer certificate. Click **Done** on that message.
4. Open **System Settings → Privacy & Security**, scroll down to the line about My Diary,
   and click **Open Anyway**. Confirm with your Mac password or Touch ID.
   On macOS 13 and 14 you can instead right-click the app, choose **Open**, then **Open** again.
5. My Diary opens. You only do steps 3 and 4 once.

If you would rather not run an unsigned download, build the app yourself (see *Build from
source*). It takes about a minute and needs no Xcode.

To remove the app, drag it from Applications to the Trash. Your entries stay in
`Documents/Diary` until you delete that folder yourself.

## How to use it

### First run

1. The app offers to turn on lock and encryption. Choose a passphrase of at least 8
   characters; four or more unrelated words is a good choice.
   **Write it down somewhere safe.** If you forget it and also lose the Mac, nobody can
   recover the diary.
   You can also choose **Not now** and use the diary without a lock; entries are then plain
   Markdown files.
2. The app opens on today's page. Start typing. There is nothing to save by hand.

### Writing

- **New entry:** Cmd + N, or the **+** at the top right. Click the date above the page to
  change an entry's date.
- **Find an entry:** click a day in the calendar (days with a dot have entries), type in
  Search, or click a tag.
- **Mood, tags, photos:** in the bar under the page. Tags are separated by commas.
- **Check:** lists spelling and grammar problems with one-click fixes.
- **Reword:** put the cursor in a paragraph (or select some text) and press Cmd + R. A card
  shows a suggestion; choose Replace, Another, or close it to keep your own words.
- **Page style and themes:** the **…** menu under the page, and the palette icon at the top
  right.
- **Switch journal:** the Personal / Research switch at the top of the sidebar.

### Locking

- Lock with Cmd + L or the small lock icon at the top right. The diary also locks by itself
  after 5 minutes without typing (change this in Settings) and when the screen sleeps.
- Unlock with your fingerprint. If that fails or you cancel it, the passphrase box appears.

### Google Drive

1. Install Google Drive for desktop and sign in.
2. In My Diary open Settings (Cmd + ,) and press **Detect Google Drive**.

Entries are then also copied to `My Drive/Diary`. On a new Mac, install the app, and on the
setup screen choose **I already have an encrypted diary in Google Drive**, then type your
passphrase.

### Keyboard

| Keys | Action |
| --- | --- |
| Cmd + N | New entry |
| Cmd + L | Lock |
| Cmd + R | Reword the selected text, or the current paragraph |
| Cmd + S | Save and sync now |
| Ctrl + Cmd + S | Show or hide the sidebar |
| Cmd + , | Settings |
| Tab / Shift + Tab | Indent or outdent the selected lines |

## Where your writing lives

By default in `Documents/Diary` (change it in Settings):

```
Diary/
  diary.key          the diary key, protected by your passphrase
  Entries/           Personal journal, one file per entry
  Photos/
  Research/Entries/  Research journal
  Research/Photos/
  Backups/           earlier versions of entries (kept 90 days, not synced)
```

With encryption on, the files are not readable in other apps. **Settings → Export as Plain
Text** writes readable Markdown copies to a folder you choose, so you are never locked in.

## How the lock and encryption work

- One random 256-bit key encrypts every file with AES-GCM. Each file is tied to its own
  name, so encrypted files cannot be swapped with one another.
- The key is stored twice: in `diary.key`, wrapped with a key derived from your passphrase
  (PBKDF2-SHA256, 600,000 rounds), and in the Mac's Keychain so Touch ID can open the diary.
- While the app is locked the key is not in memory.
- Sync only accepts files that decrypt with your diary's key, so files added or altered in
  Google Drive by someone else are refused.

### What it does not protect against

- Anyone who knows your Mac login password can open the diary, through the password
  fallback or the Keychain.
- `diary.key` is synced to Google Drive, so someone with access to your Google account can
  try to guess the passphrase offline. Use a long one.
- File names and sizes are visible. They show when an entry was written and roughly how long
  it is. The text, tags and mood are encrypted.
- Programs with Screen Recording permission can see the diary while it is unlocked.
- *Reword* runs on the Mac. The fallback, Apple's own Writing Tools, may send the selected
  text to Apple's servers.
- The app is unsigned. Malware already running under your account could replace it with a
  look-alike.

This is a careful personal project, not an audited security product.

## Build from source

You need Apple's command line developer tools (`xcode-select --install`); full Xcode is not
required.

```
git clone https://github.com/narendrameena/mydiary.git
cd mydiary
bash build.command
```

The script compiles the Swift sources, signs the app for local use, installs it in
Applications as **My Diary**, and opens it. After a rebuild, macOS may ask once for your Mac
password so the new build can read its key from the Keychain.

`bash package.command` builds the downloadable zip in `download/` without installing anything.

The project is four Swift files and no dependencies:

| File | Contents |
| --- | --- |
| `Sources/DiaryApp.swift` | App entry point and menu commands |
| `Sources/Store.swift` | Entries, saving, backups, Google Drive sync, lock state |
| `Sources/Vault.swift` | Encryption, key file, Keychain, Touch ID |
| `Sources/Views.swift` | The interface |

## Known limits

- Editing the same entry on two Macs before they sync keeps the newer version; the other
  goes to `Backups`.
- An entry deleted on one Mac can come back from another Mac on the next sync.
- Changing an entry file in another program while My Diary is open is overwritten by the
  app's next save.
- Spelling, grammar and *Reword* use the English chosen in Settings → Page style (British by
  default), not the Mac's own language settings.
