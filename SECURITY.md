# Security

## Report a problem

Report a security problem privately. On this repository's page on GitHub, open the Security tab and click "Report a vulnerability". Do not open a public issue for it.

Say what you did, what happened and what you expected, and give the Mac model and macOS version. A way to reproduce it helps most.

One person looks after this app, so a reply can take some days.

## Which version is covered

Only the newest code on the `main` branch. There are no older releases to patch.

## What the app does on your Mac

Knowing this helps you judge whether something is a problem.

- It makes no network connections and contains no networking code.
- It asks for no administrator password and no privacy permissions.
- It is not sandboxed. It reads sensors through macOS, some of them through Apple interfaces that are not public, and it runs `/bin/ps` to list running apps while its panel is open.
- It writes only its own settings, under `com.cayman.machinedata`, and a few lines to the macOS log.
- You build it yourself. `scripts/build-app.sh` signs it for your Mac only, with the hardened runtime switched on.

## Problems worth reporting

- A sensor value, an app name or a saved setting that makes the app crash, hang or show something false.
- A way for another program on the Mac to make the app run, write or delete something it should not.
- A way for `scripts/build-app.sh --install` to replace or delete anything other than a copy of this app.
- Anything in this repository that could harm someone who clones it and builds it.

A problem that needs an administrator password, or someone at the keyboard of a Mac that is already logged in, is outside what this app can defend against.
