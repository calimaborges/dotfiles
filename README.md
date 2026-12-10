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

2. **Restore GPG keys from backup.** Do this before `chezmoi apply`: `pass` and the Git config need your key. The packages from step 1 include GnuPG. Mount or copy your backup. `keys.asc.gpg` is the exported key, encrypted with a passphrase, because your own key cannot decrypt it before it exists. Decrypt it straight into the import, so the plain text never reaches the disk. GnuPG asks for the backup passphrase first, then for each key's own passphrase:

   ```sh
   gpg --decrypt /path/to/backup/keys.asc.gpg > keys.asc
   gpg --import keys.asc
   ```

   Restore the trust level, or GnuPG warns on every use. If the backup has an ownertrust file, import it. Otherwise run `gpg --edit-key <KEYID>`, then `trust`, choose `5` (ultimate), and `save`:

   ```sh
   gpg --import-ownertrust /path/to/backup/ownertrust.txt
   ```

   Check that the secret key is there, then that it can sign and decrypt:

   ```sh
   gpg --list-secret-keys --keyid-format long
   echo test | gpg --clearsign
   ```

   Delete the copy of the backup on this computer when you are done. The pass store and the SSH keys come next.

3. **Restore the pass store.** The store is a git repository, separate from this one, on a private remote. The SSH keys are not on this computer yet, so authenticate with GPG instead: `gpg-agent` can act as the SSH agent, using an authentication subkey (capability `[A]`) of the key you restored in step 2. Check that the key has one:

   ```sh
   gpg --list-secret-keys --keyid-format long --with-keygrip
   ```

   Look for a subkey marked `[A]` and note its keygrip. Without one, authenticate by another route: an HTTPS clone with an access token, or an SSH key from your backup.

   Link only the managed GnuPG config, which enables the SSH agent, then list the subkey in `sshcontrol` and start the agent. Replace `<KEYGRIP>` with the `[A]` subkey's keygrip:

   ```sh
   chezmoi apply ~/.gnupg
   echo "<KEYGRIP>" >> ~/.gnupg/sshcontrol
   gpgconf --kill gpg-agent
   gpgconf --launch gpg-agent
   export GPG_TTY="$(tty)"
   export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"
   ssh-add -L
   ```

   `ssh-add -L` must print the key. If it says `Error connecting to agent`, the agent is not running or `~/.gnupg/gpg-agent.conf` lacks `enable-ssh-support`. Check that `chezmoi apply ~/.gnupg` finished without an error, then run the `gpgconf` and `export` lines again. If it prints `The agent has no identities`, the keygrip in `~/.gnupg/sshcontrol` is wrong or is not the `[A]` subkey's. The remote must already have that public key, as a GitHub authentication key for example. On macOS the managed config also sets `pinentry-mac`, so the passphrase prompt is a dialog. Check the connection first. The first time, GitHub's host key needs a `yes`, and the greeting names your account:

   ```sh
   ssh -T git@github.com
   ```

   Then clone the store and decrypt an entry, which tests the SSH and GPG halves together:

   ```sh
   git clone git@github.com:calimaborges/password-store.git ~/.password-store
   pass personal/config
   ```

   Later steps read the Git config, the VPN, and the credential helpers from this store. Edit it only with `pass`, which commits each change; push with `pass git push`. The `export` lasts for this shell only. After `chezmoi apply`, the managed `~/.gnupg/gpg-agent.conf` keeps `enable-ssh-support`, but `sshcontrol` stays yours.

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

`config` sets the global ignore file, the default branch, Git LFS, and your name. The name, the emails, and the project directory names come from `pass` (`personal/config`). `includeIf` blocks load an identity by directory: `c1.inc` for this repository and one `~/projects` directory, `c2.inc` and `c3.inc` for two others. `c1.inc` and `c2.inc` also set an SSH key and a GitHub credential helper that reads from `pass`.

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

## Ardia

Files: `~/.config/ardia/config.json`, `~/.config/ardia/profiles.json`, `~/.local/bin/sync-ardia-profiles`, and `~/.local/bin/sync-ardia-extensions`.

`config.json` holds the settings that differ from Ardia's defaults. Ardia reads it at launch and whenever it changes, and never writes it. `ardia config init` writes schema files beside it without overwriting it. Keep those schema files, and the Chromium profile in `~/Library/Application Support/com.ardia.browser`, out of this repository.

Settings that grant control (`cliControl`, custom search URLs, page engines) cannot go in `config.json`. Set them in Ardia's Settings on each computer.

`sync-ardia-profiles` makes a running Ardia match `profiles.json`, never the other way around. It creates each listed profile that is missing, applies the listed fields, puts the profiles in the file's order, and sets the default profile. It matches profiles by name and leaves unlisted profiles alone, after the listed ones. `shareDataWith` is applied only when a profile is created. `sync-ardia-profiles --dry-run` prints the plan. Profile colours are `plum`, `blue`, `purple`, `pink`, `red`, `orange`, `yellow`, `green`, and `neutral`.

Each profile's password manager is set by hand in Settings > Profiles > Passwords. Choose None, so Ardia does not offer to save or suggest passwords. Neither `config.json` nor `sync-ardia-profiles` can set it.

`sync-ardia-extensions` installs [Floccus](https://chromewebstore.google.com/detail/floccus-bookmarks-sync/fnaicdffflnofjppbagibeoednhnbjhg) for every profile. Ardia does not load Chromium platform policies (`ExtensionInstallForcelist` and a macOS configuration profile are ignored), so this script writes Chromium External Extensions JSON under `~/Library/Application Support/Chromium/External Extensions` and under Ardia's Chromium data dir. Quit and reopen Ardia after it runs. If Floccus is still missing, `sync-ardia-extensions --web-store` opens the Chrome Web Store page in each profile that lacks it so you can click Add. Floccus sync accounts still need configuring in each profile.
