# dotfiles

My dotfiles for macOS and Linux, managed with [chezmoi](https://www.chezmoi.io) in symlink mode: each managed file in `$HOME` is a symlink into this repository, so editing either path edits the same file. A leading `dot_` here is a leading `.` in `$HOME`: `dot_config/zsh/dot_zshrc` is `~/.config/zsh/.zshrc`.

This repository is public. Never add files that contain secrets, keys, or tokens.

## New computer

1. Install the packages. WezTerm must be there before step 4, which copies its terminfo on macOS. Ardia is not in these lists; install it separately.

   On macOS, first install the Xcode Command Line Tools, which provide `git` and the compilers Homebrew needs. A dialog opens; click Install and wait. You need an administrator account.

   ```sh
   xcode-select --install
   ```

   Then install [Homebrew](https://brew.sh) and add it to your `PATH`. On Apple Silicon it lives in `/opt/homebrew`; on Intel, in `/usr/local`, and the `PATH` lines are not needed.

   ```sh
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile
   eval "$(/opt/homebrew/bin/brew shellenv)"
   ```

   Then fetch this repository without applying it, which needs no key because the repository is public, and install everything in the `Brewfile`:

   ```sh
   # macOS
   brew install chezmoi
   chezmoi init calimaborges
   brew bundle --file "$(chezmoi source-path)/Brewfile"
   ```

   ```sh
   # Arch Linux
   sudo pacman -S chezmoi wezterm mcfly mise neovim tree-sitter-cli gnupg base-devel ttf-fantasque-nerd pass
   chezmoi init calimaborges
   yay -S vicinae-bin
   yay -S snx-rs-headless
   sudo systemctl enable --now snx-rs.service
   ```

   Other Linux distributions: follow the install pages for [chezmoi](https://www.chezmoi.io/install/), [WezTerm](https://wezterm.org/install/linux.html), and [mise](https://mise.jdx.dev/installing-mise.html), then install FantasqueSansM from [Nerd Fonts](https://www.nerdfonts.com/font-downloads).

2. **Restore GPG keys from backup.** Do this before `chezmoi apply`: `pass` and the Git config need your key. The packages from step 1 include GnuPG. Mount or copy your backup. Restore `keys.asc.gpg`, not `master-key.asc.gpg`: it has the subkeys and no primary key, so the computer ends up with `sec#`, like the others. See [Backups](#backups). The file is encrypted with its own passphrase, because your own key cannot decrypt it before it exists. Decrypt it straight into the import, so the plain text never reaches the disk. GnuPG asks for the backup passphrase first, then for each key's own passphrase:

   ```sh
   gpg --decrypt /path/to/backup/keys.asc.gpg | gpg --import
   ```

   Restore the trust level, or GnuPG warns on every use. If the backup has an ownertrust file, import it. Otherwise run `gpg --edit-key <KEYID>`, then `trust`, choose `5` (ultimate), and `save`:

   ```sh
   gpg --import-ownertrust /path/to/backup/ownertrust.txt
   ```

   Check that the subkeys are there (the primary shows as `sec#`), then that it can sign and decrypt:

   ```sh
   gpg --list-secret-keys --keyid-format long
   echo test | gpg --clearsign
   ```

   Delete the copy of the backup on this computer when you are done. The pass store comes next, authenticated by the SSH subkeys that came back with the key.

3. **Restore the pass store.** The store is a git repository, separate from this one, on a private remote. The SSH keys never touch disk: each GitHub account has its own authentication subkey (`[A]`) inside your GPG key, and `gpg-agent` acts as the SSH agent. The subkeys came back with the key in step 2. Check that they are there:

   ```sh
   gpg --list-secret-keys --keyid-format long --with-keygrip
   ```

   You should see one `[A]` subkey per account. Their keygrips are already listed in the managed `~/.gnupg/sshcontrol`, so link only the managed GnuPG config, then restart the agent so it reads `gpg-agent.conf` and `sshcontrol`:

   ```sh
   chezmoi apply ~/.gnupg
   gpgconf --kill gpg-agent
   gpgconf --launch gpg-agent
   export GPG_TTY="$(tty)"
   export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"
   ssh-add -L
   ```

   `ssh-add -L` must print one key per account. If it says `Error connecting to agent`, the agent is not running or `~/.gnupg/gpg-agent.conf` lacks `enable-ssh-support`. Check that `chezmoi apply ~/.gnupg` finished without an error, then run the `gpgconf` and `export` lines again. If it prints `The agent has no identities`, the keygrips in `~/.gnupg/sshcontrol` do not match the subkeys of the key you restored; see [SSH and signing keys](#ssh-and-signing-keys). On macOS the managed config also sets `pinentry-mac`, so the passphrase prompt is a dialog. Check the connection. The first time, GitHub's host key needs a `yes`, and the greeting names the account that owns the key the agent offered first:

   ```sh
   ssh -T git@github.com
   ```

   Then clone the store and decrypt an entry, which tests the SSH and GPG halves together:

   ```sh
   git clone git@github.com:calimaborges/password-store.git ~/.password-store
   pass personal/config
   ```

   Later steps read the Git config, the VPN, and the credential helpers from this store. Edit it only with `pass`, which commits each change; push with `pass git push`. The `export` lasts for this shell only; after step 4, the managed `~/.config/zsh/gpg.zsh` sets `SSH_AUTH_SOCK` and `GPG_TTY` in every new shell, once `gpg-agent.conf` has `enable-ssh-support`. Without it, WezTerm's own agent is used, which has none of these keys. On macOS, the LaunchAgent `~/Library/LaunchAgents/local.gpg-agent-ssh-auth-sock.plist` does the same for GUI apps such as Vicinae at login; restart an app that was already open. Do not run `ssh-add`: `gpg-agent` appends the keys it adds to `sshcontrol`, which this repository manages.

4. **Link the files.** The repository was fetched in step 1, and `pass` now works, so the Git config can be written. Review first, because `chezmoi apply` replaces existing files without asking and without a backup:

   ```sh
   chezmoi diff
   chezmoi apply
   ```

   The clone from step 1 uses HTTPS and can only pull. To push, switch its remote to SSH, which works through the `gpg-agent` key from step 3:

   ```sh
   chezmoi git -- remote set-url origin git@github.com:calimaborges/dotfiles.git
   ```

5. **Zsh and mise.** Install the tools from the managed mise config, then start a new shell:

   ```sh
   mise install
   exec zsh
   ```

6. **Neovim.** Run `nvim` once. It installs the plugins at the revisions in `nvim-pack-lock.json` and builds the Tree-sitter parsers.

7. **Vicinae, Amethyst, and Thaw** (macOS). Allow Vicinae and Amethyst under System Settings > Privacy & Security > Accessibility. Open Thaw and grant Accessibility, then Menu Bar Layout Access when it asks; Screen Recording is optional. Quit and reopen Amethyst, which manages no windows until it restarts with the permission. Add Amethyst and Thaw under System Settings > General > Login Items. Vicinae registers itself. Then turn off [natural scrolling](#scrolling).

8. **Ardia.** Open Ardia, then write the schema files and create the profiles. Afterwards, set the password managers and the control settings by hand, as [Ardia](#ardia) explains. Install Floccus for every profile:

   ```sh
   ardia config init
   sync-ardia-profiles
   sync-ardia-extensions
   ```

   Quit and reopen Ardia after `sync-ardia-extensions`. If Floccus is still missing, run `sync-ardia-extensions --web-store` and click Add on each Web Store tab.

9. **Journal.** Clone the journal repository into `~/projects/personal/journal`.

10. **Git.** On the `personal` profile, chezmoi writes `~/.config/git` from `pass`, so `pass` must work first. On `monitored`, chezmoi leaves `~/.config/git` alone; set it up by hand.

## SSH and signing keys

There are no SSH private keys on disk. Each GitHub account has its own authentication subkey (`[A]`) inside your GPG key. `gpg-agent` signs with it, and `~/.ssh/id_ed25519_<identity>.pub` only tells `ssh` which key to ask for. Git uses the same key to sign commits and tags. GPG subkeys cannot be named, so the identity is recorded in three places: the `.pub` file name, a comment above the keygrip in `private_dot_gnupg/sshcontrol`, and the comment at the end of the public key, which GitHub shows as the key's title.

The primary key (`[C]`) is kept offline: `gpg -K` shows `sec#` on the daily computer. Adding a subkey needs the primary, so it happens in a temporary keyring, and only the subkeys come back.

### Backups

Subkeys can always be made again from the primary key, but the primary cannot be replaced, so the two are backed up separately:

| File | Contents | Used for | Keep it |
|---|---|---|---|
| `master-key.asc.gpg` | Primary and all subkeys | Adding or replacing subkeys; disaster recovery | Offline, in two places, with a long passphrase of its own |
| `keys.asc.gpg` | Subkeys only | Setting up a computer (step 2 of [New computer](#new-computer)) | Anywhere convenient, such as a USB stick |
| `revoke.asc` | Revocation certificate for the key | Revoking the key if the master backup is lost or stolen | With the master backup |

Give each file a different passphrase. A leaked `keys.asc.gpg` lets someone use your subkeys until you revoke them, but not make new ones or extend the key. A leaked `master-key.asc.gpg` means replacing the whole key. [Add or replace a key](#add-or-replace-a-key) refreshes both files. To check a backup without touching your keyring, import it into a throwaway one and look at `gpg -K --with-keygrip`: the master backup shows `sec` and every `ssb`, the subkeys backup shows `sec#` and every `ssb`:

```sh
export GNUPGHOME=$(mktemp -d)
gpg --decrypt /path/to/backup/master-key.asc.gpg | gpg --import
gpg -K --with-keygrip
rm -rf "$GNUPGHOME"; unset GNUPGHOME
```

Never keep a backup inside this repository, which is public.

### Add or replace a key

1. **Restore the master backup into a temporary keyring.** Do every step down to the cleanup in this one terminal, because `GNUPGHOME` only applies to the shell that sets it. `FPR` is the primary key's fingerprint, from `gpg --list-secret-keys --keyid-format long`:

   ```sh
   export GNUPGHOME=$(mktemp -d)
   gpg --decrypt /path/to/backup/master-key.asc.gpg | gpg --import
   FPR=<fingerprint of the primary key>
   gpg -K    # the primary must say "sec", not "sec#"
   ```

2. **Create the subkey**, one identity at a time, so the newest `[A]` subkey is always the one you just made. Use the expiry of the other subkeys (`gpg -K` shows it):

   ```sh
   gpg --quick-add-key "$FPR" ed25519 auth 2027-07-29
   ```

3. **Read off its ID and keygrip**, then export the public key as `id_ed25519_<identity>.pub` and add the label (use the real identity, for example `c1`):

   ```sh
   gpg --list-secret-keys --keyid-format LONG --with-keygrip
   gpg --export-ssh-key $SUBKEY_ID! > id_ed25519_c1.pub
   cat id_ed25519_c1.pub
   ```

   The file must be one line: `ssh-ed25519 AAAA...`. Keep the `!` after the subkey ID; it exports exactly that subkey.

   Repeat steps 2 and 3 for each identity you are adding, one at a time.

4. **Back up again.** The existing backups do not have the new subkeys, and this terminal is the only place with the primary and the new subkeys together. Replace both files, check that they decrypt, and make the revocation certificate if you do not have one yet (see [Backups](#backups)):

   ```sh
   gpg --export-secret-keys --armor "$FPR" | gpg --symmetric --output master-key.asc.gpg
   gpg --export-secret-subkeys --armor "$FPR" | gpg --symmetric --output keys.asc.gpg
   gpg --decrypt master-key.asc.gpg | head -1
   gpg --decrypt keys.asc.gpg | head -1
   gpg --gen-revoke "$FPR" > revoke.asc
   ```

   Move the files out of this directory to their places. Never leave them in the repository.

5. **Bring the subkeys to the normal keyring.** This exports the subkeys without the primary secret, so the daily computer keeps `sec#`:

   ```sh
   gpg --export-secret-subkeys --armor "$FPR" > ~/subkeys.asc
   ```

   In a **new terminal**, where `GNUPGHOME` is not set:

   ```sh
   gpg --import ~/subkeys.asc
   gpg -K --with-keygrip    # the new [A] subkeys are listed; the primary stays sec#
   ```

6. **Register each key in the repository**, in the new terminal:
   - Copy `id_ed25519_<identity>.pub` over `private_dot_ssh/id_ed25519_<identity>.pub`.
   - In `private_dot_gnupg/sshcontrol`, put the keygrip under a comment that names the account:

     ```
     # c1
     <KEYGRIP>
     ```

   - Add a new identity to its `dot_config/git/<identity>.inc.tmpl` the way `c1.inc.tmpl` does: `signingkey`, `commit.gpgsign`, `tag.gpgsign`, and `sshCommand = ssh -o IdentitiesOnly=yes -i ~/.ssh/id_ed25519_<identity>.pub`.

7. **Upload each public key to its GitHub account twice**, under Settings > SSH and GPG keys: once as an *Authentication key* and once as a *Signing key*. GitHub keeps them separate. Commits show as Verified only with the signing key.

8. **Test it.** `chezmoi apply ~/.gnupg` links `sshcontrol` without needing `pass`:

   ```sh
   chezmoi apply ~/.gnupg
   gpgconf --kill gpg-agent
   gpgconf --launch gpg-agent
   export GPG_TTY="$(tty)"
   export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"
   ssh-add -L
   ssh -o IdentitiesOnly=yes -i ~/.ssh/id_ed25519_c1.pub -T git@github.com
   ```

   `ssh-add -L` lists the key, and GitHub's greeting names the account that owns it. Then commit in one of that identity's projects and run `git log --show-signature -1`. Do not run a full `chezmoi apply` until every identity that signs has its key, because commits fail in the projects of an identity whose key is missing.

9. **Clean up the temporary keyring.** In the terminal from step 1:

   ```sh
   gpgconf --kill gpg-agent
   rm -rf "$GNUPGHOME" ~/subkeys.asc
   ```

   The temporary keyring and `~/subkeys.asc` are on disk, not in memory. The keys in them keep their own passphrase, so this is acceptable for now; moving the temporary keyring to RAM (`mktemp -d /dev/shm/gnupg.XXXXXX`) is a later hardening step. Delete both when you are done.

### Remove an old key

Add the replacement and confirm it works first, then remove the old key from GitHub. Delete the old subkey from the normal keyring (the primary is not needed for this). In `gpg --edit-key`, subkeys are numbered in listing order, so check that the `*` is on the `[A]` line before `delkey`; deleting the `[E]` subkey would make the pass store unreadable:

```sh
gpg --edit-key <FPR>
gpg> key 3
gpg> delkey
gpg> save
```

Deleting an `[A]` subkey does not touch `pass`: the entries are encrypted to the `[E]` subkey. It does end SSH access wherever that key was registered, including the account that hosts the password store, until the new key is uploaded.

## Sync

### Pull

```sh
chezmoi update
```

This pulls the repository and applies it. WezTerm, Vicinae, and Ardia's `config.json` reload on their own. The other apps need one more step when their files changed:

| App | After the pull |
| --- | --- |
| Zsh | `exec zsh` |
| Homebrew | If the `Brewfile` changed, run `brew bundle --file "$(chezmoi source-path)/Brewfile"` |
| mise | If `config.toml` changed, run `mise install` |
| Neovim | Restart it. If `nvim-pack-lock.json` changed, run `:lua vim.pack.update(nil, { target = "lockfile" })` and confirm with `:write` |
| Ardia | If `profiles.json` changed, run `sync-ardia-profiles` while Ardia is running. For Floccus on new machines or profiles, run `sync-ardia-extensions`, then quit and reopen Ardia |
| Amethyst | Relaunch it |

### Push

Edits to managed files are already in the repository, because the files in `$HOME` are symlinks. These changes need a step before the commit:

| Change | Before the commit |
| --- | --- |
| A file chezmoi does not manage yet | `chezmoi add ~/.config/example/example.conf`, then `chezmoi apply` to replace the original with a symlink |
| Homebrew package | Install it with `brew install` or `brew install --cask`, then add a matching `brew "name"` or `cask "name"` line to the `Brewfile` |
| mise tools or settings | `mise use -g …` or `mise settings set …`, which rewrite `config.toml` |
| Neovim plugin versions | `:lua vim.pack.update()` and `:write`, which rewrite `nvim-pack-lock.json` |
| Ardia setting | `ardia config set KEY VALUE`, then `ardia config check` |
| Ardia profile | Edit `profiles.json`, then run `sync-ardia-profiles` |
| Ardia Floccus | Run `sync-ardia-extensions`, then quit and reopen Ardia |
| Vicinae setting | Put it in `shared.json`. A setting changed in the Vicinae window stays on that computer |

```sh
chezmoi git add .
chezmoi git -- commit -m "Describe the change"
chezmoi git push
```

## Chromium

Linux only. `~/.config/chromium-flags.conf` holds the launch flags. `~/.config/chromium-policies/` holds the managed policy JSON, including the force-installed Floccus extension. Chromium reads policies from `/etc/chromium/policies/managed`, so `chezmoi apply` runs a script that points that path at `~/.config/chromium-policies` with `sudo`. Restart Chromium and check `chrome://policy` after changing a policy.

### Floccus

The policy force-installs [Floccus](https://chromewebstore.google.com/detail/floccus-bookmarks-sync/fnaicdffflnofjppbagibeoednhnbjhg), but Floccus cannot be configured from dotfiles: it has no managed-storage schema, and it keeps its profiles in the Chromium profile. Setup is by hand in each profile.

## Homebrew

Files: `Brewfile`, in the repository only. It is not linked into `$HOME`, and Linux does not use it.

[Homebrew](https://brew.sh) installs the macOS packages. The `Brewfile` lists them: `brew` lines for command-line tools and `cask` lines for apps and fonts. Packages installed by hand are not recorded, so add each one to the `Brewfile` or it is missing on the next computer.

```sh
brew bundle --file "$(chezmoi source-path)/Brewfile"          # install what is listed
brew bundle cleanup --file "$(chezmoi source-path)/Brewfile"  # list installed packages that are not in the file
brew upgrade                                                  # update everything
```

Add `--force` to `brew bundle cleanup` to uninstall the packages it lists. Review the list first.

## Zsh

Files: `~/.zshenv` and, in `~/.config/zsh`, `.zprofile`, `.zshrc`, `history.zsh`, `shell.zsh`, `aliases.zsh`, `git.zsh`, `journal.zsh`, `prompt.zsh`, and `tools.zsh`.

`~/.zshenv` sets `ZDOTDIR`, so every other zsh file lives in `~/.config/zsh`. `.zprofile` puts Homebrew and `~/.local/bin` on `PATH`. `.zshrc` only sources the other files, in this order: `history`, `shell` (completion and key bindings), `aliases`, `git`, `journal`, `prompt`, `tools` (mise and McFly, when installed), and `local`. A file that does not exist is skipped.

For machine-specific settings, create `~/.config/zsh/local.zsh`. It is not managed, and it loads last, so it can override anything above. History is large, shared across sessions, and deduplicated. Up arrow stays on normal zsh history; Ctrl-R opens McFly, which ranks by directory, recency, and exit status.

On a computer that had the old setup, after the first apply remove any leftover `~/.zshrc` and the old `~/.config/zsh` → neoarch symlink if they still exist. If Atuin was installed before, uninstall it (`brew uninstall atuin` or the distro equivalent) and remove `~/.local/share/atuin` if you no longer want its database.

## McFly

No managed config file. McFly imports `~/.zsh_history` on first run and keeps its SQLite database under `~/Library/Application Support/McFly` on macOS or `~/.local/share/mcfly` on Linux. It still writes normal zsh history, so you can stop using it without losing the file.

## mise

Files: `~/.config/mise/config.toml`.

Global tools and settings live here. Project tools stay in each project's `mise.toml`. Keep machine-only overrides in an unmanaged `config.local.toml` beside it. Installs, plugins, and shims stay in `~/.local/share/mise` and are not managed.

`mise use -g` and `mise settings` write through the symlink. After a pull that changes tools, run `mise install`.

## WezTerm

Files: `~/.config/wezterm/wezterm.lua`. WezTerm reloads it on save.

The config sets `TERM` to `wezterm`. On macOS, every `chezmoi apply` copies WezTerm's terminfo into `~/.terminfo`. On Linux, check that `infocmp wezterm` finds it.

WezTerm does the job tmux used to do. Each project in `~/projects/<context>/<project>` gets its own session, a workspace named `<context>/<project>`, whose new tabs open in the project's directory. The tab bar appears with a second tab and shows the session's name on the right, or `default` outside a project session.

| Shortcut | Action |
| --- | --- |
| Cmd+O (Super+O on Linux) | Fuzzy-find a project and switch to its session, creating it if it is not open |
| Cmd+J (Super+J on Linux) | Pick among the open sessions |
| Ctrl+1 .. Ctrl+9 | Switch to an open session by number, in the order they were opened. `default` is 1, and Cmd+J shows each number |
| Cmd+T or Ctrl+Shift+T | Open a tab in the session's project directory |

## Neovim

Files in `~/.config/nvim`: `init.lua`, `plugin/gpg.lua`, `after/ftplugin/markdown.lua`, and `nvim-pack-lock.json`.

The built-in `vim.pack` installs the plugins and pins their revisions in `nvim-pack-lock.json`. A plugin removed from `init.lua` on one computer stays installed on the others until you run `:lua vim.pack.del({ "name" })` there.

`plugin/gpg.lua` decrypts any `*.gpg` file into memory when it opens and encrypts it again on save, to the recipients the file already had or to your default key. These buffers get no swap, undo, or ShaDa file, so the plain text never reaches the disk. A file that cannot be decrypted opens empty and cannot be saved over.

## Git

Files: `~/.config/git/config` and `c1.inc`, `c2.inc`, `c3.inc`. Only the `personal` profile gets them. On `monitored`, `.chezmoiignore` skips the whole `~/.config/git` directory.

`config` sets the global ignore file, the default branch, Git LFS, and your name. The name, the emails, and the project directory names come from `pass` (`personal/config`). `includeIf` blocks load an identity by directory: `c1.inc` for this repository and one `~/projects` directory, `c2.inc` and `c3.inc` for two others. `c1.inc` and `c2.inc` also pin one SSH key (a `.pub` file in `~/.ssh`, signed for by `gpg-agent`) and a GitHub credential helper that reads from `pass`. Commits and tags are signed with that same SSH key (`gpg.format = ssh`), so upload each public key to its GitHub account twice, as an authentication key and as a signing key.

## Journal

Files: `~/.config/zsh/journal.zsh`. It needs GnuPG and the Neovim config. Only the `personal` profile gets it; `.zshrc` sources it only if the file exists.

The journal is one GPG-encrypted Markdown file per day, `YYYY-MM-DD.md.gpg`, in the git repository at `~/projects/personal/journal`. `journal-edit` pulls that repository, creates today's entry encrypted to your default key, decrypts it once so the passphrase prompt comes before Neovim, and opens it beside the most recent earlier entry. If the pull fails, it asks before opening, because an entry written on another computer may be missing.

`journal-edit` does not commit. Commit and push from Neovim with `<leader>gs` and `<leader>gp`.

## VPN

File: `~/.local/bin/vpn`. It needs `pass`, GnuPG, and [snx-rs](https://github.com/ancwrd1/snx-rs) (`snxctl` on `PATH`).

This replaces the Emacs VPN command. The server, login type, username, and password live only in the pass entry `vpn` (override the name with `VPN_PASS_ENTRY`). The first line is the password. Leave it empty when the login type does not use one. Further lines are `key: value`:

```
server-name: vpn.example.com
user-name: optional
login-type: vpn_Example
ike-version: 1
```

`server-name` and `login-type` are required. Other snx-rs options can be added the same way. `log-level`, `keychain`, and `mfa-code` are refused: logging stays off, the password is not copied into the OS keychain, and a one-time code is not stored. Create or change the entry with `pass edit vpn`. The password store is separate from this repository.

`vpn connect` drops a tunnel that is already up, then connects. For an identity-provider login, snx-rs opens the browser itself. The command does not print the address, username, password, login type, or that URL. A password or MFA prompt is still shown. The tunnel stays up after the command returns.

```sh
vpn connect
vpn status
vpn disconnect
```

While `snxctl` is running, the command writes a mode `0600` config under the private temporary directory and overwrites that file before deleting it.

## Vicinae

Files: `~/.config/vicinae/shared.json`, which Vicinae reloads on save, and `~/.config/vicinae/settings.json`.

Vicinae owns the launcher and the app shortcuts, on macOS only so far. To give another app a shortcut, add its entry to `shared.json`. List the app IDs with `vicinae cmd ls | grep applications`.

| Shortcut | Action |
| --- | --- |
| Alt+1 | Focus WezTerm, launching it if it is not running |
| Alt+2 | Focus Zen Browser, launching it if it is not running |
| Alt+3 | Focus Cursor, launching it if it is not running |
| Alt+Space | Open the Vicinae launcher |

Vicinae rewrites `settings.json` whenever a setting changes in its window, which would replace a symlink with a regular file. So chezmoi creates it once, as a regular file that imports `shared.json`, and never touches it again. If Vicinae ran before the first `chezmoi apply`, the file already exists without the import. Add it by hand:

```json
"imports": ["./shared.json"]
```

## Amethyst

Files: `~/.config/amethyst/amethyst.yml`, on macOS only.

[Amethyst](https://ianyh.com/amethyst/) keeps every window at full screen size with its `fullscreen` layout, so one window is visible at a time. Alt+Shift+J and Alt+Shift+K cycle through the windows on the screen.

## Thaw

No files. [Thaw](https://www.getthaw.app/) hides menu bar icons behind a click on macOS. Keep Wi‑Fi, battery, and the clock always visible and put the rest in the hidden section. For Bluetooth, AirDrop, and similar toggles, prefer moving them into Control Center in System Settings.

## Scrolling

No files. macOS turns natural scrolling on by default, and it applies to the trackpad and to mice. To turn it off from the terminal:

```sh
defaults write -g com.apple.swipescrolldirection -bool false
```

Log out and back in, because running apps and the system keep the old direction until then. To check, run `defaults read -g com.apple.swipescrolldirection`, which prints `0` when it is off. To turn it back on, use `-bool true`. The same switch is in System Settings > Trackpad > Scroll & Zoom (and > Mouse), which takes effect at once.

Hyprland on Linux already has it off: `hyprland.lua` sets `natural_scroll = false` under `input.touchpad`.

## Keyboard (AltGr)

Files: `~/.config/hypr/hyprland.lua`, on Linux only.

The layout is US International with AltGr dead keys, so `Right Alt` + a letter types accents and symbols (for example `ç`, `á`, `€`) while the plain keys stay US.

- **Linux:** Hyprland sets `kb_layout = "us"` and `kb_variant = "altgr-intl"` under `input`, along with `kb_options = "caps:hyper"`, which turns Caps Lock into Hyper. For a Brazilian ABNT2 keyboard, use `kb_layout = "br"` and `kb_variant = "abnt2"` instead.
- **macOS:** no files here. Install the [osx-us-altgr-intl](https://github.com/xv0x7c0/osx-us-altgr-intl) keyboard layout, then add it in System Settings > Keyboard > Input Sources. Right Option acts as AltGr.
- **Windows:** [win-us-intl-altgr](https://github.com/thomasfaingnaert/win-us-intl-altgr/releases).

## Ardia

Files: `~/.config/ardia/config.json`, `~/.config/ardia/profiles.json`, `~/.local/bin/sync-ardia-profiles`, and `~/.local/bin/sync-ardia-extensions`.

`config.json` holds the settings that differ from Ardia's defaults. Ardia reads it at launch and whenever it changes, and never writes it. `ardia config init` writes schema files beside it without overwriting it. Keep those schema files, and the Chromium profile in `~/Library/Application Support/com.ardia.browser`, out of this repository.

Settings that grant control (`cliControl`, custom search URLs, page engines) cannot go in `config.json`. Set them in Ardia's Settings on each computer.

`sync-ardia-profiles` makes a running Ardia match `profiles.json`, never the other way around. It creates each listed profile that is missing, applies the listed fields, puts the profiles in the file's order, and sets the default profile. It matches profiles by name and leaves unlisted profiles alone, after the listed ones. `shareDataWith` is applied only when a profile is created. `sync-ardia-profiles --dry-run` prints the plan. Profile colours are `plum`, `blue`, `purple`, `pink`, `red`, `orange`, `yellow`, `green`, and `neutral`.

Each profile's password manager is set by hand in Settings > Profiles > Passwords. Choose None, so Ardia does not offer to save or suggest passwords. Neither `config.json` nor `sync-ardia-profiles` can set it.

`sync-ardia-extensions` installs [Floccus](https://chromewebstore.google.com/detail/floccus-bookmarks-sync/fnaicdffflnofjppbagibeoednhnbjhg) for every profile. Ardia does not load Chromium platform policies (`ExtensionInstallForcelist` and a macOS configuration profile are ignored), so this script writes Chromium External Extensions JSON under `~/Library/Application Support/Chromium/External Extensions` and under Ardia's Chromium data dir. Quit and reopen Ardia after it runs. If Floccus is still missing, `sync-ardia-extensions --web-store` opens the Chrome Web Store page in each profile that lacks it so you can click Add. Floccus sync accounts still need configuring in each profile.
