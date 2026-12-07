# Stone Reminders for Daylight

Keep a warlock’s preparation reminders together in a Daylight-styled companion for WoW Forever.

![Appearance preview of stone and pet reminders](https://media.forgecdn.net/attachments/2316/20/stone-reminders-preview-png.png)

- Clickable healthstone, soulstone, and spellstone reminders.
- A missing-pet summon picker using the spells your character actually knows.
- Compact controls styled for DaylightUI.

## Setup

Requires [DaylightUI](https://www.curseforge.com/wow/addons/daylightui). Enable the companion on your warlock and use the Daylight plugin settings.

[Source code](https://github.com/bhuddleston42/StoneReminders) · [Report an issue](https://github.com/bhuddleston42/StoneReminders/issues)

## Publishing

Push a stable annotated version tag matching the TOC, such as `v1.2.1`, to publish. GitHub Actions validates the source and packages a GitHub release; the connected CurseForge native packager handles the CurseForge Release file through its push webhook. No CurseForge publishing token belongs in this repository or its Actions secrets.

## Feedback

[Report an issue](https://github.com/bhuddleston42/StoneReminders/issues) with the addon version, expected behavior and Lua error if available.

## Testing

Release packaging and Lua syntax are checked automatically. Included regression tests use simulated game APIs. Real gameplay and combinations of third-party addons can expose additional issues; please report them.
