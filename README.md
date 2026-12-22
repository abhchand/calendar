# Calendar

Source for https://abhchand.me/calendar/

### Setup

Download ics calendar file and place in folder. Must be named `rna.ics`.

```shell
rvm use
bundle install
```

The date range is set in `config.rb`.

### Build

**1. Extract events** from `rna.ics` to `events.json`

```shell
ruby extract.rb
```

**2. Edit `events.json`**

Remove any events that shouldn't be shown, and optionally add `visibility`:

```json
[
  {
    "name": "Trip",
    "start_date": "2027-02-13",
    "end_date": "2027-02-16",
    "visibility": ["foo", "bar"]
  }
]
```

**3. Build pages** from `events.json` to `docs/`

```shell
ruby build.rb
```

* `index.html` shows the names of **all** events
* Each name used in `visibility` gets its own page (e.g. `foo.html`). Events that don't list that page are shown as "Busy"
* Any other `.html` files in `docs/` are deleted

### Run

```shell
python3 -m http.server --directory ./docs/ 9000
```

Open [http://localhost:9000/](http://localhost:9000/).
