#!/usr/bin/env ruby

require 'active_support'
require 'active_support/time'

# Parses an ICS file and extracts all events with their start and end dates.
# Both dates are inclusive.

class ICSParser
  Event = Struct.new(:summary, :start, :end, :rrule) do
    # Whether this is a recurring event that may still occur on or after `date`
    def recurs_from?(date)
      return false unless rrule

      ends_on = rrule[/UNTIL=(\d{8})/, 1]
      ends_on.nil? || Date.strptime(ends_on, '%Y%m%d') >= date
    end
  end

  TAG = /\[public\]/
  TIME_ZONE = ActiveSupport::TimeZone['America/New_York']
  ESCAPES = { '\\n' => ' ', '\\N' => ' ' }

  def initialize(file_path)
    @file_path = file_path
  end

  def parse_events
    events = []
    current_event = nil
    in_alarm = false

    unfolded_lines.each do |line|
      case line
      when 'BEGIN:VEVENT' then current_event = {}
      when 'END:VEVENT'
        events << build_event(current_event)
        current_event = nil
      # Alarms are nested in events and can have their own summary
      when 'BEGIN:VALARM' then in_alarm = true
      when 'END:VALARM' then in_alarm = false
      else
        next if current_event.nil? || in_alarm

        # Handle both formats:
        # DTSTART:20221026T190000Z
        # DTSTART;VALUE=DATE:20230715
        key, value = line.split(':', 2)
        current_event[key.split(';').first] = value if value
      end
    end

    events
  end

  private

  # Long lines are split, with each continuation line starting with a space or tab
  def unfolded_lines
    File.read(@file_path, encoding: 'UTF-8').gsub(/\r?\n[ \t]/, '').split(/\r?\n/)
  end

  def build_event(fields)
    start_date = parse_datetime(fields['DTSTART']).to_date

    Event.new(
      parse_summary(fields['SUMMARY']),
      start_date,
      [parse_end_date(fields['DTEND']) || start_date, start_date].max,
      fields['RRULE']
    )
  end

  def parse_summary(value)
    summary = value.to_s
      .gsub(/\\(.)/) { |escaped| ESCAPES.fetch(escaped, $1) }
      .gsub(TAG, '')
      .strip

    summary.empty? ? '(no title)' : summary
  end

  # The end of an event is exclusive, so an event ending at midnight (which
  # includes all-day events) has its last day on the day before
  def parse_end_date(value)
    return nil unless value

    time = parse_datetime(value)
    time == time.beginning_of_day ? time.to_date - 1 : time.to_date
  end

  # Handles 20230715 (all-day), 20221026T190000Z (UTC) and 20221026T190000 (local)
  def parse_datetime(value)
    parts = value.scan(/\A(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2}))?/).first
    parts = parts.compact.map(&:to_i)

    if value.end_with?('Z')
      Time.utc(*parts).in_time_zone(TIME_ZONE)
    else
      TIME_ZONE.local(*parts)
    end
  end
end
