# CLAUDE.md

Static site generator for https://abhchand.me/calendar/. Extracts events from an ICS export to `events.json`, which the user edits by hand, then renders year calendar pages to `docs/`.

## Commands

```shell
rvm use                 # Ruby version is in .ruby-version
bundle install
ruby extract.rb         # rna.ics -> events.json; refuses to overwrite without --force
ruby build.rb           # events.json -> docs/*.html
python3 -m http.server --directory ./docs/ 9000   # preview at localhost:9000
```

- Never run `extract.rb --force` or edit `events.json` without asking: it holds manual edits that aren't in git.
- There are no tests or linter. To verify a change, run the scripts in a scratch copy of the repo and inspect the output there.

## Files

- `config.rb`: settings shared by both scripts (date range, first day of the week, paths). Update `START_DATE` and `END_DATE` each year.
- `extract.rb`: writes the events that start within the date range to `events.json`.
- `calendar.rb`: `ICSParser`, a small hand-written ICS parser that returns `Event(summary, start, end, rrule)` structs with `Date` values.
- `build.rb`: validates `events.json`, groups weeks into months, and renders the template once per page.
- `index.html.erb`: the template for every page, with inline CSS and JS. Receives `year`, `months` (each with `first_day` and `weeks`, a week being 7 dates or `nil` for blank cells), `day_names`, `event_dates` (set of dates to highlight), `busy_dates` (the subset with a hidden event) and `labels` (`Date` => array of names to show, or `:busy`). Today's date is highlighted client-side.
- `ics2tsv.sh`: standalone helper that dumps every event in an ICS file as TSV. Not part of the build, and it does not filter by date.

## Visibility

Events in `events.json` have `name`, `start_date`, `end_date` (inclusive) and an optional `visibility` list of page names.

- `index.html` names every event.
- Each name used in `visibility` gets a page, e.g. `foo.html`. Events that don't list that page, including those with no `visibility`, are shown as "Busy", with a gray label and reddish days. A day with both a named and a hidden event is shown as busy.
- `build.rb` deletes any `docs/*.html` it didn't just generate, so removed pages don't linger.

## Privacy

`rna.ics`, `events.json` and the pages in `docs/` contain private events. All are gitignored; never commit them, and don't copy event details into code, docs or commit messages. Hidden names must never reach a page's HTML: `labels_for` in `build.rb` replaces them before rendering, so don't pass raw events to the template.

## Behavior to know before changing things

- **Layout:** one block per month in a 3-column grid, reading left to right, with 2 columns or 1 on narrower screens.
- **Weeks:** a week spanning two months is split between them, so each date appears exactly once. Days outside `START_DATE..END_DATE` are blank, so the first or last month may be partial.
- **Event labels:** an event is labelled only in the week and month it starts (or on `START_DATE`, if it began earlier), though all its days are highlighted.
- **Displayed year:** the page heading is the year of `START_DATE`. Months in any other year have the year in their own heading.
- **End dates:** ICS end times are exclusive, `Event#end` is inclusive. `ICSParser` moves events ending at midnight, including all-day events, back a day.
- **Time zones:** UTC times are converted to `America/New_York`. Other times are assumed to be in that zone already; `TZID` is ignored.
- **Recurring events:** `RRULE` is not expanded. Only the original occurrence is considered, and `extract.rb` prints how many recurring events it skipped.
- **`[public]` tag:** no longer filters events; it is only stripped from names.
