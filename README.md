<p align="center"><img src="docs/logo.png" alt="Nudge" width="420"></p>

<p align="center"><b>All your reminders and your school timetable in one place, right on your Mac desktop.</b></p>

<p align="center">
  <a href="https://github.com/IvanHlazkov/Nudge/releases/latest"><b>⬇️ Download Nudge for Mac</b></a>
</p>

---

Nudge is a small glass panel that pops up with ⌥Space. Type a reminder, press Enter, done. Switch to **Timetable** and it tells you what lesson is next, where it is and what to bring.

Requires macOS 14 Sonoma or later. Free.

## New in 2.1: Timetable mode 🎒

Set up your school timetable once and Nudge reminds you before every lesson, puts your lessons in the Calendar app and greets you with a motivational quote every morning. See the [release notes](docs/release-notes-2.1.md).

## Reminders

- **Type naturally:** "Upload homework tomorrow at 10 pm", "gym at 18:30" or "call back in 20 minutes". The date lights up as you type.
- **Repeating reminders:** "water the plants every day at 8", "team call every monday at 10", "pay rent monthly". Tick one off and the next one appears.
- **General and Planned:** reminders without a time go to General (one simple list), ones with a time go to Planned (day by day).
- **Edit anything:** double-click a reminder (or use the pencil) to change its text, date, time and repeat.
- **Quick notes:** press **⌃N** to jot down a note instead of a reminder. Notes sit next to General (switch with the pop-down), and you can pin, copy, edit them or turn one into a reminder.
- **Two-way sync with Apple Reminders** (optional): your reminders show up on your iPhone, Apple Watch and Siri, and anything you change or tick off there comes back to Nudge.

## Timetable

- **Now and next:** switch to **Timetable** at the top of Nudge to see the lesson you're in, the next one with a countdown, and the whole day. Flip through other days with the arrows. Your next lesson also shows in the menu bar bell menu.
- **Your school, your way:** pick your school days, your bell times (periods, breaks, lunch, registration) and how your timetable repeats: every week, Week A/B, or a day rotation of 2 to 20 days that skips weekends and holidays.
- **Subjects** with a colour, room and teacher, plus per-lesson notes like "bring a calculator".
- **Holidays:** no alerts on days off.
- **Lesson alerts:** a reminder before each lesson (you choose how many minutes) with the room, teacher and what to bring. Optional alerts when a lesson starts, before a break ends, every morning and the evening before.
- **Mute a subject:** click the bell next to any subject to stop its lesson alerts.
- **Online lessons:** turn on **I study online** in Setup, add a Zoom, Teams or Meet link to each subject (or to a single lesson), and a **Join** button appears 10 minutes before the lesson and stays until it ends.
- **Motivational quotes:** a fresh quote 10 minutes before your first lesson every school morning, a "week done" quote after your last lesson on Fridays, and a special one before the holidays. Over 300 quotes, and you can turn each kind off.
- **Calendar sync:** your lessons (and, if you want, breaks and planned reminders) appear in a "Nudge" calendar in the Calendar app, and on your iPhone if your calendar is in iCloud.
- **Back up or share:** export your timetable to a file and import it on another Mac, or give it to a classmate.

## Alerts

- **Notifications** with Mark done and Snooze (10 min, 1 hour or tomorrow) buttons, plus a 9:00 morning summary of your General reminders.
- **Sounds:** the new **Sunrise** sound, plus Nudge Chime, School Bell and Soft Pop, or any sound file of your own. Pick one for reminders and one for the timetable.
- **Alerts arrive on time:** when an alert is due within the hour, Nudge stops your Mac dozing off and turns the screen on when it arrives.
- **Send test alert** (Settings › Timetable › Alerts) checks that notifications and sound are working.

## Everything else

- **⌥Space** opens and closes Nudge from any app. Click anywhere outside it and it gets out of the way.
- **Menu bar** shows today's next reminder, right next to the bell.
- **On the desktop or on top:** choose where Nudge sits and how see-through the glass is.
- **Tells you about updates** so you never miss a new version.
- **Opens at login** automatically.

## Install

1. Download **Nudge-mac.zip** from the [latest release](https://github.com/IvanHlazkov/Nudge/releases/latest) and unzip it.
2. Drag **Nudge.app** into your **Applications** folder.
3. Open it. The first time, macOS says *"Nudge" Not Opened* because Nudge isn't notarized by Apple yet. This is expected. **Don't click Move to Trash.** Click **Done**, then:
   1. Open **System Settings › Privacy & Security**.
   2. Scroll down to **Security**. You'll see *"Nudge" was blocked to protect your Mac*. Click **Open Anyway**.
   3. Enter your password and click **Open Anyway** again.

   You only need to do this once.

   **Quicker option:** open Terminal, paste this and press Enter, then open Nudge normally:
   ```
   xattr -dr com.apple.quarantine /Applications/Nudge.app
   ```
4. When Nudge asks, allow **Notifications** (for alerts) and **Calendars** (for Calendar sync). If you turn on Apple Reminders sync, it asks for **Reminders** too. You can change these any time in **System Settings › Privacy & Security**.

Updating? Drag the new **Nudge.app** into Applications and replace the old one. Your reminders, notes and timetable stay where they are.

## Set up your timetable

1. Open Nudge (**⌥Space**), click **Settings**, then **Timetable**.
2. **Setup:** turn the timetable on, tick your school days and choose how it repeats. For Week A/B, say which week this is. For a rotation, say which day today is.
3. **Bell times:** add your periods, breaks and lunch with their start and end times. Different days can use different bell times (for example a short Wednesday).
4. **Subjects:** add your subjects with a colour, room and teacher. If you study online, add each subject's lesson link here too.
5. **Lessons:** pick a day and choose the subject for each period. Leave a period empty for a free period.
6. **Holidays:** add your holidays so you get no alerts on those days.
7. **Alerts:** choose how many minutes before each lesson you want a reminder, what the alert shows, the quotes and the sound. Press **Send test alert** to check it works.
8. **Calendar:** choose what goes into the Nudge calendar.

## Keyboard shortcuts

| Keys | What it does |
| --- | --- |
| ⌥Space | Open or close Nudge from any app |
| Enter | Save what you typed |
| ⌃N | Switch between writing a reminder and a note |
| Double-click | Edit a reminder |

## Troubleshooting

**No alerts at all.** Open **System Settings › Notifications › Nudge** and turn on **Allow notifications**, with the alert style set to **Banners** or **Alerts**. Then press **Send test alert** in Settings › Timetable › Alerts.

**Alerts are silent.** In **System Settings › Notifications › Nudge**, turn on **Play sound for notifications**, and check that the sound in Nudge isn't set to None. Focus modes can also hold alerts back.

**Alerts arrive late.** A Mac with its lid closed is fully asleep and can't show anything. With the lid open, Nudge keeps the Mac awake when an alert is due within the hour.

**Nothing in the Calendar app.** Allow Nudge in **System Settings › Privacy & Security › Calendars**, make sure the timetable is on and your lessons have subjects, and tick the **Nudge** calendar in the Calendar app's sidebar.

**Reminders sync isn't working.** Allow Nudge in **System Settings › Privacy & Security › Reminders**, then turn sync off and on again in Settings.

## Privacy

Everything you type stays on your Mac. Nudge has no account, no tracking and no ads. It only goes online to check GitHub for a new version. If you turn on Apple Reminders sync or Calendar sync, macOS syncs those through your own iCloud account. Nudge only changes reminders in the list you pick and events in its own "Nudge" calendar.

## Uninstall

1. Click the **power button** in Nudge (or **Quit Nudge** in the menu bar bell or in Settings).
2. Drag **Nudge.app** from **Applications** to the **Trash**.
3. Optional: delete the **Nudge** calendar in the Calendar app (right-click it › Delete).

## Build it yourself

1. Open `Nudge.xcodeproj` in Xcode 16 or newer.
2. Click the Nudge target › **Signing & Capabilities** and pick your Team (a free Apple ID works).
3. Press **⌘R**.

## Support Nudge

Nudge is free. If you like it, you can support its development with the **Sponsor** button at the top of this page, or by giving the repo a ⭐.

## Contributing

Bug reports and ideas are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Found a security problem? See [SECURITY.md](SECURITY.md).

## License

© 2026 Ivan Hlazkov (Glaz Labs). All rights reserved. Nudge is free to download and use, but the code isn't open source. See [LICENSE](LICENSE).

---

Made by Glaz Labs.
