#!/usr/bin/env ruby

# Step 1: reads the ICS file and writes the events in range to a JSON file, which
# can then be edited by hand before running `build.rb`

require 'json'

require_relative 'config'
require_relative 'calendar'

events_filename = File.basename(EVENTS_FILE)

if File.exist?(EVENTS_FILE) && !ARGV.include?('--force')
  abort "#{events_filename} already exists and may contain manual edits. " \
    'Use --force to overwrite it.'
end

all_events = ICSParser.new(ICS_FILE).parse_events
events = all_events
  .select { |e| e.start.between?(START_DATE, END_DATE) }
  .sort_by { |e| [e.start, e.summary] }

json = events.map do |e|
  { name: e.summary, start_date: e.start.iso8601, end_date: e.end.iso8601 }
end

File.write(EVENTS_FILE, JSON.pretty_generate(json) + "\n")
puts "Wrote #{events.size} events to #{events_filename}"

# Recurring events are not expanded, so any that began before the range are missing
skipped = all_events.count { |e| e.start < START_DATE && e.recurs_from?(START_DATE) }
if skipped > 0
  puts "Skipped #{skipped} recurring events that began before #{START_DATE}. " \
    'Add them by hand if needed.'
end
