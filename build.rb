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

# Each month is a list of weeks, and each week is a list of 7 days. Days that belong
# to another month or are outside of the date range are `nil`, and shown as blanks.
months = (START_DATE..END_DATE).group_by { |date| [date.year, date.month] }.map do |(year, month), dates|
  weeks = dates
    .group_by { |date| date - (date.wday - week_starts_on_idx) % 7 }
    .map { |week_start, days| Array.new(7) { |i| days.find { |day| day == week_start + i } } }

  { first_day: Date.new(year, month, 1), weeks: weeks }
end

# Single letter names, in the order they're shown
day_names = Date::ABBR_DAYNAMES.rotate(week_starts_on_idx).map { |name| name[0] }

#
# Render pages
#

# The main page shows all event names. Other pages only show names of events that
# list the page, and the rest are shown as busy.
def visible?(event, page)
  page == MAIN_PAGE || event[:visibility].include?(page)
end

# All dates covered by the given events
def dates_for(events)
  events.flat_map { |e| (e[:start]..e[:end]).to_a }.to_set
end

# Maps dates to the event labels shown on the given page, using `:busy` in place of
# names that are hidden there. An event is labelled only on its first day, so that
# the label appears once even if it spans several weeks. Events already under way
# when the calendar begins are labelled on `START_DATE`.
def labels_for(page, events)
  events.each_with_object({}) do |event, labels|
    next if event[:end] < START_DATE

    date = [event[:start], START_DATE].max

    labels[date] ||= []
    labels[date] << (visible?(event, page) ? event[:name] : :busy)
  end
end

template = ERB.new(File.read(TEMPLATE_FILE, encoding: 'UTF-8'))
pages = [MAIN_PAGE, *events.flat_map { |e| e[:visibility] }.uniq.sort]

# Render everything before touching the output folder
output = pages.to_h do |page|
  html = template.result_with_hash(
    year: START_DATE.year,
    months: months,
    day_names: day_names,
    event_dates: dates_for(events),
    busy_dates: dates_for(events.reject { |e| visible?(e, page) }),
    labels: labels_for(page, events)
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
