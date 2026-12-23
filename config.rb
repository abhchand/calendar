require 'date'

# Settings shared by `extract.rb` and `build.rb`

WEEK_STARTS_ON = 'Sun'

# Only events starting within this range (inclusive) are extracted, and the
# calendar pages cover this range. These are fixed dates, not relative to today,
# so that both scripts agree no matter when each one is run.
START_DATE = Date.new(2027, 1, 1)
END_DATE = Date.new(2028, 1, 9)

ICS_FILE = File.join(__dir__, 'rna.ics')
EVENTS_FILE = File.join(__dir__, 'events.json')
TEMPLATE_FILE = File.join(__dir__, 'index.html.erb')
OUTPUT_DIR = File.join(__dir__, 'docs')
