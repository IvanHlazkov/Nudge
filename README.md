<p align="center"><img src="docs/logo.png" alt="Nudge" width="420"></p>

<p align="center"><b>All your reminders and your school timetable in one place, right on your Mac desktop.</b></p>

<p align="center">
  <a href="https://github.com/IvanHlazkov/Nudge/releases/latest"><b>⬇️ Download Nudge for Mac</b></a>
</p>

---

Nudge is a small glass panel that pops up with ⌥Space. Type a reminder, press Enter, done.

- **Type naturally:** "Upload homework tomorrow at 10 pm", "gym at 18:30" or "call back in 20 minutes". The date lights up as you type.
- **Repeating reminders:** "water the plants every day at 8", "team call every monday at 10", "pay rent monthly". Tick one off and the next one appears.
- **Two-way sync with Apple Reminders** (optional): your reminders show up on your iPhone, Apple Watch and Siri, and anything you change or tick off there comes back to Nudge.
- **Quick notes:** press **⌃N** to jot down a note instead of a reminder. Notes sit next to General (switch with the pop-down), and you can pin, copy, edit them or turn one into a reminder.
- **General and Planned:** reminders without a time go to General (one simple list), ones with a time go to Planned (day by day).
- **Edit anything:** double-click a reminder (or use the pencil) to change its text, date, time and repeat.
- **Notifications** with Mark done and Snooze (10 min, 1 hour or tomorrow) buttons, plus a 9:00 morning summary.
- **⌥Space** opens and closes Nudge from any app. Click anywhere outside it and it gets out of the way.
- **Menu bar** shows today's next reminder, right next to the bell.
- **Timetable mode:** switch between Reminders and Timetable at the top. Set up your own periods, breaks and lunch, school days, Week A/B or day rotations, subjects (with room, teacher and colour) and holidays. Nudge shows what's on now and next, and shows your next lesson in the menu bar bell menu.
- **Lesson alerts:** a reminder before each lesson (you choose how many minutes) with the room, teacher and what to bring. Optional alerts when a lesson starts, before a break ends, every morning and the evening before.
- **Mute a subject:** click the bell next to any subject to stop its lesson alerts.
- **Motivational quotes:** a fresh quote 10 minutes before your first lesson every morning, a "week done" quote after your last lesson on Fridays, and a special one before the holidays. Over 300 quotes, and you can turn each kind off.
- **Calendar sync:** your lessons (and, if you want, breaks and planned reminders) appear in a "Nudge" calendar in the Calendar app, and on your iPhone if your calendar is in iCloud.
- **Alert sounds:** the new **Sunrise** sound, plus Nudge Chime, School Bell and Soft Pop, or any sound file of your own. One sound for reminders and one for the timetable.
- **Alerts arrive on time:** when an alert is due within the hour, Nudge stops your Mac dozing off and turns the screen on when it arrives. (A Mac with its lid closed is fully asleep, so it can't show alerts.)
- **Tells you about updates** so you never miss a new version.
- **Opens at login** automatically.

Requires macOS 14 Sonoma or later.

## Install

1. Download **Nudge-mac.zip** from the [latest release](https://github.com/IvanHlazkov/Nudge/releases/latest) and unzip it.
2. Drag **Nudge.app** into your **Applications** folder.
3. Open it. The first time, macOS says *"Nudge" Not Opened* because Nudge isn't notarized by Apple yet. This is expected. **Don't click Move to Trash.** Click **Done**, then:
   1. Open **System Settings › Privacy & Security**.
   2. Scroll down to **Security**. You'll see *"Nudge" was blocked to protect your Mac*. Click **Open Anyway**.
   3. Enter your password and click **Open Anyway** again.

   You only need to do this once.
4. When Nudge asks, allow **Notifications** (for alerts) and **Calendars** (for Calendar sync). If you turn on Apple Reminders sync, it asks for **Reminders** too. You can change these any time in **System Settings › Privacy & Security**.

   **Quicker option:** open Terminal, paste this and press Enter, then open Nudge normally:
   ```
   xattr -dr com.apple.quarantine /Applications/Nudge.app
   ```

## Uninstall

1. Click the **power button** in Nudge (or **Quit Nudge** in the menu bar bell or in Settings).
2. Drag **Nudge.app** from **Applications** to the **Trash**.

## Build it yourself

1. Open `Nudge.xcodeproj` in Xcode 16 or newer.
2. Click the Nudge target › **Signing & Capabilities** and pick your Team (a free Apple ID works).
3. Press **⌘R**.

## Support Nudge

Nudge is free. If you like it, you can support its development with the **Sponsor** button at the top of this page.

## Contributing

Bug reports and ideas are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Found a security problem? See [SECURITY.md](SECURITY.md).

## License

© 2026 Ivan Hlazkov (Glaz Labs). All rights reserved. Nudge is free to download and use, but the code isn't open source. See [LICENSE](LICENSE).

---

Made by Glaz Labs.
