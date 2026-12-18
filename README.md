# Calendar MW

An iOS Home Screen widget that lists upcoming events like the Calendar app's List view, and hides events whose title contains text you choose.

![Medium widget on the Home Screen](docs/widget.png)

## Features

- Events for the next 30 days, grouped by day, in each calendar's color.
- Hide events by title: any title containing the text is left out. Defaults to `Busy`, case-sensitive.
- Choose which calendars to show, grouped by account.
- Page buttons to move to later dates. The widget returns to today after 15 minutes.
- Tap an event to open that day in Calendar.
- Small, medium and large sizes.

Events are read on the device with EventKit. Nothing leaves the device.

## Build

Requires Xcode and iOS 17 or later.

1. Open `CalendarList.xcodeproj`.
2. For both targets (`CalendarList` and `CalendarListWidget`), set your own Team and bundle identifier under Signing & Capabilities. The widget's identifier must start with the app's.
3. Select your iPhone and press Run.
4. Open the app once and allow calendar access.
5. Add the Calendar MW widget to the Home Screen.

The app also builds for Mac Catalyst.

## Configure

Touch and hold the widget, then choose Edit Widget.

| Option | Meaning |
| --- | --- |
| Calendars | Calendars to include. None selected means all. |
| Hide titles containing | Events whose title contains this text are hidden. Empty hides nothing. |
| Match case | When on, the text must match the title's capitalization. |

## Layout

- `App/`: the app, which requests calendar access and previews the list.
- `Widget/`: the widget, its timeline and page buttons.
- `Shared/`: event loading, the list view and the widget's options, used by both.
