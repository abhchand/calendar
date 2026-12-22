# CLAUDE.md

Static site generator for https://abhchand.me/calendar/. Reads an ICS export, keeps the events tagged `[public]`, and renders a single-page year calendar to `docs/index.html`.

## Commands

```shell
rvm use                 # Ruby version is in .ruby-version
bundle install
ruby build.rb           # writes docs/index.html; run from the repo root
python3 -m http.server --directory ./docs/ 9000   # preview at localhost:9000
```

- There are no tests or linter. To verify a change, run the build and inspect `docs/index.html`.

## Files

- `build.rb`: entry point. Holds the config (`week_starts_on`, `ics_file`, `start_date`, `end_date`), maps dates to event names, groups weeks into months, and renders the template.
- `calendar.rb`: `ICSParser`, a small hand-written ICS parser that returns `Event(summary, start, end)` structs with `Date` values.
- `index.html.erb`: the whole page, with inline CSS and JS. Receives `year` (page heading), `calendar` (first day of each month => array of 7-day weeks) and `event_map` (`Date` => array of names). Today's date is highlighted client-side.
- `ics2tsv.sh`: standalone helper that dumps every event in an ICS file as TSV. Not part of the build, and it does not filter by `[public]`.

## Privacy

`rna.ics` is a personal calendar export containing private events. It and everything in `docs/` except `.keep` are gitignored; never commit them. Only `[public]` events may reach the generated page, so don't loosen the `TAG` filter in `calendar.rb`. Don't copy event details into code, docs or commit messages.

## Behavior to know before changing things

- **Month grouping:** a week belongs to the month of its *last* day, so a week spanning two months appears under the later one.
- **Trailing months:** `calendar` is keyed by year and month, so if `end_date` runs into the following January, it gets its own row after December.
- **Displayed year:** the page heading is the year of the configured `start_date`, before it is moved back to the start of the week.
- **End dates:** `Event#end` is inclusive. ICS all-day `DTEND` is exclusive, so `ICSParser` subtracts a day for all-day events.
- **Parser limits:** `ICSParser` does not expand `RRULE` (only the first occurrence appears), unfold continuation lines (long summaries are truncated), apply `TZID`, or convert UTC times to local (late-evening events can land on the next day). It unescapes only `\,`.
- **No HTML escaping:** event names are written into the template as is.
