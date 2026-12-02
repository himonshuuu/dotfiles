#!/usr/bin/env python3
"""Fetch Google Calendar ICS feeds and print a small JSON agenda.

Google exposes a read-only "Secret address in iCal format" for every calendar,
plus public ICS feeds for holiday calendars. This script deliberately stays
read-only: no OAuth client, no tokens, no Google API project.

Config lives in quickshell/config/calendar.json (ignored by git):

    {
      "feeds": [
        {"name": "Personal", "url": "https://calendar.google.com/.../basic.ics"},
        {"name": "Holidays", "url": "https://calendar.google.com/.../public/basic.ics"}
      ]
    }

Output is one JSON object on stdout. The QML side never sees the feed URLs.
"""

import json
import os
import re
import sys
import urllib.request
from datetime import date, datetime, time, timedelta, timezone
from pathlib import Path

try:
    from zoneinfo import ZoneInfo
except ImportError:  # pragma: no cover
    ZoneInfo = None

CONFIG = Path(__file__).resolve().parent.parent / "config" / "calendar.json"
DEFAULT_COLOR = "#d09a95"
WEEKDAYS = {"MO": 0, "TU": 1, "WE": 2, "TH": 3, "FR": 4, "SA": 5, "SU": 6}


def emit(payload):
    json.dump(payload, sys.stdout, ensure_ascii=False, separators=(",", ":"))
    sys.stdout.write("\n")
    sys.stdout.flush()


def fail(message):
    emit({"ok": False, "error": message, "events": [], "errors": [message]})


def load_config():
    try:
        with CONFIG.open(encoding="utf-8") as handle:
            data = json.load(handle)
    except FileNotFoundError:
        fail("Calendar is not connected. Copy config/calendar.example.json "
             "to config/calendar.json and add your Google Calendar ICS URL.")
        return None
    except (OSError, ValueError) as error:
        fail("Could not read calendar config: " + str(error))
        return None
    if not isinstance(data, dict):
        fail("Calendar config must be a JSON object")
        return None
    return data


def read_feed(url):
    if url.startswith("file://"):
        with open(url[7:], encoding="utf-8") as handle:
            return handle.read()
    if url.startswith("/") or url.startswith("~"):
        with open(os.path.expanduser(url), encoding="utf-8") as handle:
            return handle.read()

    request = urllib.request.Request(
        url, headers={"User-Agent": "quickshell-calendar/1.0"})
    with urllib.request.urlopen(request, timeout=25) as response:
        return response.read().decode("utf-8", "replace")


def unfold(text):
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    lines = []
    for line in text.split("\n"):
        if line.startswith((" ", "\t")) and lines:
            lines[-1] += line[1:]
        else:
            lines.append(line)
    return lines


def unescape(value):
    return (value.replace("\\n", "\n").replace("\\N", "\n")
            .replace("\\,", ",").replace("\\;", ";")
            .replace("\\\\", "\\"))


def parse_ics(text):
    """Return a list of VEVENT property maps; VTIMEZONE/VTODO are ignored."""
    events = []
    current = None
    for line in unfold(text):
        if line == "BEGIN:VEVENT":
            current = {}
        elif line == "END:VEVENT":
            if current is not None:
                events.append(current)
            current = None
        elif current is not None and ":" in line:
            head, value = line.split(":", 1)
            parts = head.split(";")
            name = parts[0].upper()
            params = {}
            for part in parts[1:]:
                if "=" in part:
                    key, val = part.split("=", 1)
                    params[key.upper()] = val.strip('"')
            current.setdefault(name, []).append((params, value))
    return events


def prop(event, name):
    values = event.get(name)
    return values[0] if values else (None, None)


def parse_date_value(params, value):
    value = value.strip()
    if params.get("VALUE", "").upper() == "DATE" or re.fullmatch(r"\d{8}", value):
        return date(int(value[0:4]), int(value[4:6]), int(value[6:8])), True

    if value.endswith("Z"):
        stamp = datetime.strptime(value[:-1], "%Y%m%dT%H%M%S")
        return stamp.replace(tzinfo=timezone.utc), False

    if "T" in value:
        stamp = datetime.strptime(value, "%Y%m%dT%H%M%S")
    else:
        stamp = datetime.strptime(value, "%Y%m%d")

    tzid = params.get("TZID")
    if tzid and ZoneInfo:
        try:
            stamp = stamp.replace(tzinfo=ZoneInfo(tzid))
        except Exception:
            pass
    return stamp, False


def parse_rule(value):
    rule = {}
    for part in value.split(";"):
        if "=" in part:
            key, val = part.split("=", 1)
            rule[key.upper()] = val
    return rule


def parse_int_list(value):
    out = []
    for part in value.split(","):
        try:
            out.append(int(part.strip()))
        except ValueError:
            pass
    return out


def parse_byday(value):
    out = []
    for part in value.split(","):
        match = re.fullmatch(r"([+-]?\d+)?(MO|TU|WE|TH|FR|SA|SU)",
                             part.strip().upper())
        if match:
            ordinal = int(match.group(1)) if match.group(1) else None
            out.append((ordinal, WEEKDAYS[match.group(2)]))
    return out


def parse_duration(value):
    match = re.fullmatch(
        r"P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?",
        value.strip().upper())
    if not match:
        return timedelta(0)
    weeks, days, hours, minutes, seconds = [
        int(part) if part else 0 for part in match.groups()]
    return timedelta(weeks=weeks, days=days, hours=hours,
                     minutes=minutes, seconds=seconds)


def normalize_key(stamp, all_day):
    if all_day:
        return stamp.isoformat() if isinstance(stamp, date) else stamp.date().isoformat()
    if stamp.tzinfo is None:
        stamp = stamp.astimezone()
    return stamp.astimezone(timezone.utc).isoformat()


def parse_event_stamp(event, name, all_day):
    params, value = prop(event, name)
    if value is None:
        return None, all_day
    return parse_date_value(params, value)


def month_days(month_start):
    day = month_start.replace(day=1)
    out = []
    while day.month == month_start.month:
        out.append(day)
        day += timedelta(days=1)
    return out


def daily_candidates(start, rule, window_end):
    step = timedelta(days=int(rule.get("INTERVAL", "1")))
    bymonth = set(parse_int_list(rule.get("BYMONTH", "")))
    bymonthday = set(parse_int_list(rule.get("BYMONTHDAY", "")))
    byday = {weekday for _, weekday in parse_byday(rule.get("BYDAY", ""))}

    current = start
    guard = 0
    while current <= window_end and guard < 20000:
        guard += 1
        if ((not bymonth or current.month in bymonth)
                and (not bymonthday or current.day in bymonthday)
                and (not byday or current.weekday() in byday)):
            yield current
        current += step


def weekly_candidates(start, rule, window_end):
    interval = int(rule.get("INTERVAL", "1"))
    wkst = WEEKDAYS.get(rule.get("WKST", "MO").upper(), 0)
    byday = parse_byday(rule.get("BYDAY", ""))
    weekdays = sorted({weekday for _, weekday in byday},
                      key=lambda weekday: (weekday - wkst) % 7)
    if not weekdays:
        weekdays = [start.weekday()]

    week_start = start - timedelta(days=(start.weekday() - wkst) % 7)
    guard = 0
    while week_start <= window_end + timedelta(days=7) and guard < 20000:
        guard += 1
        for weekday in weekdays:
            candidate = week_start + timedelta(days=(weekday - wkst) % 7)
            if start <= candidate <= window_end:
                yield candidate
        week_start += timedelta(weeks=interval)


def monthly_candidates(start, rule, window_end):
    interval = int(rule.get("INTERVAL", "1"))
    byday = parse_byday(rule.get("BYDAY", ""))
    bymonthday = parse_int_list(rule.get("BYMONTHDAY", ""))
    bysetpos = parse_int_list(rule.get("BYSETPOS", ""))
    bymonth = set(parse_int_list(rule.get("BYMONTH", "")))
    current = start.replace(day=1)

    guard = 0
    while current <= window_end and guard < 2000:
        guard += 1
        candidates = []
        days = month_days(current)

        if bymonthday:
            for value in bymonthday:
                index = value - 1 if value > 0 else value
                if -len(days) <= index < len(days):
                    candidates.append(days[index])
        elif byday:
            for ordinal, weekday in byday:
                matches = [day for day in days if day.weekday() == weekday]
                if ordinal is None:
                    candidates.extend(matches)
                else:
                    index = ordinal - 1 if ordinal > 0 else ordinal
                    if -len(matches) <= index < len(matches):
                        candidates.append(matches[index])
        else:
            if start.day <= len(days):
                candidates.append(current.replace(day=start.day))

        candidates = sorted({candidate for candidate in candidates
                             if start <= candidate <= window_end
                             and (not bymonth or candidate.month in bymonth)})
        if bysetpos:
            selected = []
            for position in bysetpos:
                index = position - 1 if position > 0 else position
                if -len(candidates) <= index < len(candidates):
                    selected.append(candidates[index])
            candidates = sorted(set(selected))
        for candidate in candidates:
            yield candidate

        current = (current + timedelta(days=32)).replace(day=1,
                                                         hour=start.hour,
                                                         minute=start.minute,
                                                         second=start.second)


def yearly_candidates(start, rule, window_end):
    interval = int(rule.get("INTERVAL", "1"))
    bymonth = parse_int_list(rule.get("BYMONTH", "")) or [start.month]
    bymonthday = parse_int_list(rule.get("BYMONTHDAY", "")) or [start.day]
    byday = parse_byday(rule.get("BYDAY", ""))
    bysetpos = parse_int_list(rule.get("BYSETPOS", ""))
    year = start.year

    guard = 0
    while year <= window_end.year + 1 and guard < 500:
        guard += 1
        candidates = []
        for month in bymonth:
            base = start.replace(year=year, month=month, day=1)
            days = month_days(base)
            if byday:
                for ordinal, weekday in byday:
                    matches = [day for day in days if day.weekday() == weekday]
                    if ordinal is None:
                        candidates.extend(matches)
                    else:
                        index = ordinal - 1 if ordinal > 0 else ordinal
                        if -len(matches) <= index < len(matches):
                            candidates.append(matches[index])
            else:
                for day in bymonthday:
                    if 1 <= day <= len(days):
                        candidates.append(base.replace(day=day))

        candidates = sorted({candidate for candidate in candidates
                             if start <= candidate <= window_end})
        if bysetpos:
            selected = []
            for position in bysetpos:
                index = position - 1 if position > 0 else position
                if -len(candidates) <= index < len(candidates):
                    selected.append(candidates[index])
            candidates = sorted(set(selected))
        for candidate in candidates:
            yield candidate
        year += interval


def iter_occurrences(start, rule, window_end):
    frequency = rule.get("FREQ", "").upper()
    if frequency == "DAILY":
        generator = daily_candidates(start, rule, window_end)
    elif frequency == "WEEKLY":
        generator = weekly_candidates(start, rule, window_end)
    elif frequency == "MONTHLY":
        generator = monthly_candidates(start, rule, window_end)
    elif frequency == "YEARLY":
        generator = yearly_candidates(start, rule, window_end)
    else:
        generator = iter(())

    until_value = rule.get("UNTIL")
    until = None
    if until_value:
        until, _ = parse_date_value({}, until_value)
        if isinstance(until, date) and not isinstance(until, datetime):
            until = datetime.combine(until, time(23, 59, 59))
        if isinstance(until, datetime):
            if isinstance(start, datetime) and start.tzinfo is not None:
                if until.tzinfo is None:
                    until = until.replace(tzinfo=start.tzinfo)
                else:
                    until = until.astimezone(start.tzinfo)
            elif until.tzinfo is not None:
                until = until.astimezone().replace(tzinfo=None)

    count = None
    if rule.get("COUNT"):
        try:
            count = int(rule["COUNT"])
        except ValueError:
            count = None

    yielded = 0
    for occurrence in generator:
        if until is not None and occurrence > until:
            break
        yielded += 1
        if count is not None and yielded > count:
            break
        yield occurrence


def rows_for(start, end, all_day, title, location, feed):
    """Turn one occurrence into display-day rows."""
    calendar = feed.get("name", "Calendar")
    color = feed.get("color") or DEFAULT_COLOR

    # All-day events use exclusive DTEND. Timed events render on their start
    # day; multi-day timed events are intentionally not duplicated.
    if all_day:
        start_date = (start if isinstance(start, date)
                      and not isinstance(start, datetime) else start.date())
        end_date = (end if isinstance(end, date)
                    and not isinstance(end, datetime) else end.date())
        days = max(1, (end_date - start_date).days)
        return [{
            "date": (start_date + timedelta(days=offset)).isoformat(),
            "start": "",
            "end": "",
            "allDay": True,
            "title": title,
            "location": location,
            "calendar": calendar,
            "color": color,
        } for offset in range(days)]

    local_start = start.astimezone() if start.tzinfo is not None else start
    local_end = end.astimezone() if end.tzinfo is not None else end
    return [{
        "date": local_start.date().isoformat(),
        "start": local_start.strftime("%H:%M"),
        "end": local_end.strftime("%H:%M"),
        "allDay": False,
        "title": title,
        "location": location,
        "calendar": calendar,
        "color": color,
    }]


def feed_events(text, feed, window_start, window_end):
    events = parse_ics(text)

    overrides = {}
    for event in events:
        recurrence_id, _ = parse_event_stamp(event, "RECURRENCE-ID", False)
        if recurrence_id is None:
            continue
        uid = prop(event, "UID")[1] or ""
        overrides.setdefault(uid, set()).add(
            normalize_key(recurrence_id, isinstance(recurrence_id, date)
                          and not isinstance(recurrence_id, datetime)))

    rows = []
    for event in events:
        status = prop(event, "STATUS")[1]
        if status and status.upper() == "CANCELLED":
            continue

        uid = prop(event, "UID")[1] or ""
        start, all_day = parse_event_stamp(event, "DTSTART", False)
        if start is None:
            continue
        end, _ = parse_event_stamp(event, "DTEND", all_day)
        if end is not None:
            duration = end - start
        else:
            duration_value = prop(event, "DURATION")[1]
            if duration_value:
                duration = parse_duration(duration_value)
            else:
                duration = (timedelta(days=1) if all_day
                            else timedelta(hours=1))

        title = unescape(prop(event, "SUMMARY")[1] or "Untitled event").strip()
        location = unescape(prop(event, "LOCATION")[1] or "").strip()

        exdates = set()
        for params, value in event.get("EXDATE", []):
            for part in value.split(","):
                stamp, stamp_all_day = parse_date_value(params, part)
                exdates.add(normalize_key(stamp, stamp_all_day))

        if all_day:
            gen_start = datetime.combine(start, time.min)
            gen_end = datetime.combine(window_end, time.max)
        else:
            gen_start = start
            if start.tzinfo is not None:
                gen_end = datetime.combine(
                    window_end, time(23, 59, 59),
                    tzinfo=start.tzinfo)
            else:
                gen_end = datetime.combine(window_end, time(23, 59, 59))

        rule_value = prop(event, "RRULE")[1]
        rule = parse_rule(rule_value) if rule_value else None
        occurrences = (iter_occurrences(gen_start, rule, gen_end)
                       if rule else iter([gen_start]))

        for occurrence in occurrences:
            if all_day:
                occurrence_date = occurrence.date()
                occurrence_key = occurrence_date.isoformat()
                if occurrence_key in exdates:
                    continue
                if uid and occurrence_key in overrides.get(uid, set()):
                    continue
                display_start = occurrence_date
                display_end = occurrence_date + duration
            else:
                occurrence_key = normalize_key(occurrence, False)
                if occurrence_key in exdates:
                    continue
                if uid and occurrence_key in overrides.get(uid, set()):
                    continue
                display_start = (occurrence.astimezone()
                                 if occurrence.tzinfo else occurrence)
                display_end = display_start + duration

            display_date = (display_start if isinstance(display_start, date)
                            and not isinstance(display_start, datetime)
                            else display_start.date())
            if display_date < window_start or display_date > window_end:
                continue

            rows.extend(rows_for(display_start, display_end, all_day,
                                 title, location, feed))
    return rows


def main():
    config = load_config()
    if config is None:
        return

    feeds = config.get("feeds") or []
    if not isinstance(feeds, list) or not feeds:
        fail("No calendar feeds configured")
        return

    today = date.today()
    behind = int(config.get("daysBehind", 7))
    ahead = int(config.get("daysAhead", 120))
    window_start = today - timedelta(days=behind)
    window_end = today + timedelta(days=ahead)

    all_rows = []
    errors = []
    feed_status = []
    succeeded = 0

    for feed in feeds:
        if not isinstance(feed, dict):
            continue
        name = str(feed.get("name") or "Calendar")
        url = str(feed.get("url") or "").strip()
        if not url or "REPLACE" in url:
            # A placeholder feed is intentional while the user is setting up;
            # only real fetch/parse failures should surface in the UI.
            feed_status.append({"name": name, "ok": False})
            continue

        try:
            text = read_feed(url)
            if "BEGIN:VCALENDAR" not in text:
                raise ValueError("not an iCalendar feed")
            rows = feed_events(text, feed, window_start, window_end)
            all_rows.extend(rows)
            succeeded += 1
            feed_status.append({"name": name, "ok": True, "count": len(rows)})
        except Exception as error:
            # Never leak the secret URL into the UI or logs.
            message = str(error)
            if len(message) > 160:
                message = message[:157] + "..."
            errors.append(name + ": " + message)
            feed_status.append({"name": name, "ok": False})

    all_rows.sort(key=lambda row: (
        row["date"], 0 if row["allDay"] else 1,
        row["start"], row["title"].lower()))

    if succeeded == 0:
        emit({
            "ok": False,
            "error": (errors[0] if errors else
                      "No calendar feeds configured. Add your Google "
                      "Calendar ICS URL to config/calendar.json."),
            "errors": errors,
            "feeds": feed_status,
            "events": [],
            "updated": datetime.now().astimezone().isoformat(timespec="seconds"),
        })
        return

    emit({
        "ok": True,
        "error": "",
        "errors": errors,
        "feeds": feed_status,
        "events": all_rows,
        "updated": datetime.now().astimezone().isoformat(timespec="seconds"),
    })


if __name__ == "__main__":
    main()
