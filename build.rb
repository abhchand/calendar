#!/usr/bin/env ruby

require 'active_support'
require 'active_support/core_ext/numeric/time'
require 'date'
require 'erb'
require 'ostruct'

require_relative 'calendar'

week_starts_on = 'Wed'
ics_file = "rna.ics"

start_date = Date.new(Date.today.year + 1, 1, 1) # Jan 2027
end_date = Date.new(Date.today.year + 2, 1, 9) # Jan 2028

# Capture this before `start_date` is adjusted below
year = start_date.year

week_starts_on_idx = Date::ABBR_DAYNAMES.index(week_starts_on)
start_date_idx = start_date.wday


# Adjust start date so that the calendar begins on the desired "start of week"
while(true) do
  break if start_date.wday == week_starts_on_idx
  start_date = start_date - 1
end

#
# Parse ICS events
#

parser = ICSParser.new(ics_file)
events = parser.parse_events

event_map = {}
events.each do |e|
  (e.start..e.end).each do |dt|
    event_map[dt] ||= []
    event_map[dt] << e.summary
  end
end

#
# Build calendar structure
#

# Maps the first day of each month to its weeks. Keyed by year and month, so that
# a trailing January is kept separate from the first one.
calendar = {}

# Initialize calendar with months and days
(start_date..end_date).each do |date|
  # We only care about days that are the start of the week
  next unless date.wday == week_starts_on_idx

  # Build week
  week = []
  (date..(date + 6)).to_a.each { |day| week << day }

  # Add week to the relevant month
  # If a week spans across a new month, we want to include this week in the
  # NEW month, so we look at the last day
  last_day = date + 6
  month = Date.new(last_day.year, last_day.month, 1)
  calendar[month] ||= []
  calendar[month] << week
end

#
# Render Template
#

template = File.read('index.html.erb')
vars = { year: year, calendar: calendar, event_map: event_map }

output = ERB.new(template).result(OpenStruct.new(vars).instance_eval { binding })
File.open(__dir__ + '/docs/index.html', 'w') { |file| file.write(output) }
