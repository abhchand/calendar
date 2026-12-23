#!/usr/bin/env ruby

# Step 2: reads the (manually edited) JSON file of events and builds the HTML pages

require 'erb'
require 'json'
require 'set'

require_relative 'config'

MAIN_PAGE = 'index'
PAGE_NAME = /\A[a-z0-9_-]+\z/

#
# Load events
#

def parse_event(data, position)
  label = "Event #{position}"
  abort "#{label}: must be an object" unless data.is_a?(Hash)

  name = data['name']
  abort "#{label}: missing `name`" unless name.is_a?(String) && !name.strip.empty?
  label = "#{label} (#{name})"

  start_date, end_date = %w[start_date end_date].map do |key|
    Date.strptime(data[key].to_s, '%Y-%m-%d')
  rescue Date::Error
    abort "#{label}: `#{key}` must be a date like 2027-01-31"
  end
  abort "#{label}: `end_date` is before `start_date`" if end_date < start_date

  visibility = data.fetch('visibility', [])
  unless visibility.is_a?(Array) &&
      visibility.all? { |v| v.is_a?(String) && v.match?(PAGE_NAME) && v != MAIN_PAGE }
    abort "#{label}: `visibility` must be a list of names using only a-z, 0-9, " \
      "- and _, and can't include \"#{MAIN_PAGE}\""
  end

  { name: name, start: start_date, end: end_date, visibility: visibility }
end

unless File.exist?(EVENTS_FILE)
  abort "#{File.basename(EVENTS_FILE)} not found. Run extract.rb first."
end

begin
  json = JSON.parse(File.read(EVENTS_FILE, encoding: 'UTF-8'))
rescue JSON::ParserError => e
  abort "#{File.basename(EVENTS_FILE)} is not valid JSON: #{e.message}"
end
abort "#{File.basename(EVENTS_FILE)} must contain a list of events" unless json.is_a?(Array)

events = json.each_with_index.map { |data, idx| parse_event(data, idx + 1) }

#
# Build calendar structure
#

week_starts_on_idx = Date::ABBR_DAYNAMES.index(WEEK_STARTS_ON)

# Adjust start date so that the calendar begins on the desired "start of week"
first_day = START_DATE
first_day -= 1 until first_day.wday == week_starts_on_idx

# Maps the first day of each month to its weeks. Keyed by year and month, so that
# a trailing January is kept separate from the first one.
calendar = {}

first_day.step(END_DATE, 7) do |date|
  week = (date..(date + 6)).to_a

  # If a week spans across a new month, we want to include this week in the
  # NEW month, so we look at the last day
  month = Date.new(week.last.year, week.last.month, 1)
  calendar[month] ||= []
  calendar[month] << week
end

# Split the months into two columns, at the start of the month that is closest to
# the midpoint of the date range (e.g. July 1 for a standard year)
midpoint = START_DATE + (END_DATE - START_DATE).to_i / 2
month_start = Date.new(midpoint.year, midpoint.month, 1)
split_date = [month_start, month_start.next_month].min_by { |d| (d - midpoint).abs }

columns = calendar.partition { |month, _| month < split_date }.reject(&:empty?)

#
# Render pages
#

# Dates to highlight, which are the same on every page
event_dates = events.flat_map { |e| (e[:start]..e[:end]).to_a }.to_set

# Maps dates to the event labels shown on the given page. An event is labelled only
# on its first day, so that the label appears once even if it spans several weeks.
# Events already under way when the calendar begins are labelled on `first_day`.
#
# The main page shows all names. Other pages only show names of events that list
# the page.
def labels_for(page, events, first_day)
  events.each_with_object({}) do |event, labels|
    next if event[:end] < first_day

    visible = page == MAIN_PAGE || event[:visibility].include?(page)
    date = [event[:start], first_day].max

    labels[date] ||= []
    labels[date] << (visible ? event[:name] : 'Busy')
  end
end

template = ERB.new(File.read(TEMPLATE_FILE, encoding: 'UTF-8'))
pages = [MAIN_PAGE, *events.flat_map { |e| e[:visibility] }.uniq.sort]

# Render everything before touching the output folder
output = pages.to_h do |page|
  html = template.result_with_hash(
    year: START_DATE.year,
    columns: columns,
    event_dates: event_dates,
    labels: labels_for(page, events, first_day)
  )
  [File.join(OUTPUT_DIR, "#{page}.html"), html]
end

# Remove pages from earlier builds that no longer apply
(Dir.glob(File.join(OUTPUT_DIR, '*.html')) - output.keys).each do |path|
  File.delete(path)
  puts "Deleted #{File.basename(path)}"
end

output.each do |path, html|
  File.write(path, html)
  puts "Wrote #{File.basename(path)}"
end
