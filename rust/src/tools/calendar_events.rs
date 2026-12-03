//! Native Calendar Events Provider Backend (`bin/calendar_events`)
//! Fetches and parses iCalendar (.ics) feeds with multi-calendar support,
//! Google Meet / Zoom link extraction, offline cache, and zero CPU overhead.

use chrono::{DateTime, Datelike, Local, NaiveDate, NaiveDateTime, NaiveTime, TimeZone, Utc, Weekday};
use regex::Regex;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::HashSet;
use std::env;
use std::fs;
use std::path::Path;
use std::process::Command;
use std::time::{Duration, SystemTime};

const CACHE_FILE: &str = "/tmp/quickshell_calendar_cache.json";
const CACHE_TTL_SECS: u64 = 300; // 5 minutes cache

#[derive(Debug, Deserialize, Serialize, Clone)]
pub struct CalendarConfig {
    pub name: String,
    pub url: String,
    pub color: Option<String>,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct EventItem {
    pub id: String,
    pub title: String,
    pub description: String,
    pub location: String,
    pub calendar_name: String,
    pub calendar_color: String,
    pub is_all_day: bool,
    pub is_now: bool,
    pub is_today: bool,
    pub starts_in_mins: i64,
    pub time_str: String,
    pub date_str: String,
    pub start_epoch: i64,
    pub end_epoch: i64,
    pub meet_url: Option<String>,
}

fn is_system_online() -> bool {
    if let Ok(out) = Command::new("nmcli").args(["networking", "connectivity"]).output() {
        let text = String::from_utf8_lossy(&out.stdout).trim().to_lowercase();
        return text == "full";
    }
    if let Ok(out) = Command::new("ip").args(["-4", "route", "show", "default"]).output() {
        let text = String::from_utf8_lossy(&out.stdout);
        return text.contains("default via");
    }
    false
}

fn get_config_calendars() -> Vec<CalendarConfig> {
    let home = env::var("HOME").unwrap_or_else(|_| "/home/alvin".to_string());
    let config_path = format!("{}/.config/quickshell/calendars.json", home);

    if let Ok(data) = fs::read_to_string(&config_path) {
        if let Ok(cals) = serde_json::from_str::<Vec<CalendarConfig>>(&data) {
            if !cals.is_empty() {
                return cals;
            }
        }
    }

    // No hardcoded fallback URL - user must configure ~/.config/quickshell/calendars.json
    Vec::new()
}

fn unfold_ics_lines(raw: &str) -> Vec<String> {
    let mut lines = Vec::new();
    let mut current_line = String::new();

    for line in raw.lines() {
        if line.starts_with(' ') || line.starts_with('\t') {
            current_line.push_str(&line[1..]);
        } else {
            if !current_line.is_empty() {
                lines.push(current_line);
            }
            current_line = line.to_string();
        }
    }
    if !current_line.is_empty() {
        lines.push(current_line);
    }
    lines
}

fn extract_meeting_link(text: &str) -> Option<String> {
    // Google Meet
    let meet_re = Regex::new(r"https://meet\.google\.com/[a-z]{3}-[a-z]{4}-[a-z]{3}").ok()?;
    if let Some(m) = meet_re.find(text) {
        return Some(m.as_str().to_string());
    }

    // Zoom
    let zoom_re = Regex::new(r"https://[a-zA-Z0-9.-]*zoom\.us/j/[0-9]+(\?[^\s]*)?").ok()?;
    if let Some(m) = zoom_re.find(text) {
        return Some(m.as_str().to_string());
    }

    // Microsoft Teams
    let teams_re = Regex::new(r"https://teams\.microsoft\.com/l/meetup-join/[^\s]+").ok()?;
    if let Some(m) = teams_re.find(text) {
        return Some(m.as_str().to_string());
    }

    None
}

fn parse_ics_date_with_tz(
    s: &str,
    tzid: Option<&str>,
    now_local: &DateTime<Local>,
) -> Option<(DateTime<Local>, bool)> {
    let clean = s.trim();

    // VALUE=DATE:YYYYMMDD (All day)
    if clean.len() == 8 && clean.chars().all(|c| c.is_ascii_digit()) {
        let year: i32 = clean[0..4].parse().ok()?;
        let month: u32 = clean[4..6].parse().ok()?;
        let day: u32 = clean[6..8].parse().ok()?;
        let d = NaiveDate::from_ymd_opt(year, month, day)?;
        let naive = NaiveDateTime::new(d, NaiveTime::from_hms_opt(0, 0, 0)?);
        let dt = Local.from_local_datetime(&naive).earliest()?;
        return Some((dt, true));
    }

    let is_utc_tz = tzid.is_some_and(|tz| {
        let u = tz.trim().to_ascii_uppercase();
        matches!(u.as_str(), "UTC" | "ETC/UTC" | "GMT" | "ETC/GMT" | "Z")
    });

    // YYYYMMDDTHHMMSSZ or explicit UTC TZID
    if (clean.ends_with('Z') || is_utc_tz) && clean.len() >= 15 {
        let year: i32 = clean[0..4].parse().ok()?;
        let month: u32 = clean[4..6].parse().ok()?;
        let day: u32 = clean[6..8].parse().ok()?;
        let hour: u32 = clean[9..11].parse().ok()?;
        let min: u32 = clean[11..13].parse().ok()?;
        let sec: u32 = clean[13..15].parse().ok()?;

        let d = NaiveDate::from_ymd_opt(year, month, day)?;
        let t = NaiveTime::from_hms_opt(hour, min, sec)?;
        let utc_dt = DateTime::<Utc>::from_naive_utc_and_offset(NaiveDateTime::new(d, t), Utc);
        let local_dt = utc_dt.with_timezone(&Local);
        return Some((local_dt, false));
    }

    // Local naive YYYYMMDDTHHMMSS
    if clean.len() >= 15 && clean.contains('T') {
        let year: i32 = clean[0..4].parse().ok()?;
        let month: u32 = clean[4..6].parse().ok()?;
        let day: u32 = clean[6..8].parse().ok()?;
        let hour: u32 = clean[9..11].parse().ok()?;
        let min: u32 = clean[11..13].parse().ok()?;
        let sec: u32 = clean[13..15].parse().ok()?;

        let d = NaiveDate::from_ymd_opt(year, month, day)?;
        let t = NaiveTime::from_hms_opt(hour, min, sec)?;
        let naive = NaiveDateTime::new(d, t);
        let dt = Local.from_local_datetime(&naive).earliest().unwrap_or(*now_local);
        return Some((dt, false));
    }

    None
}

fn parse_ics_date(s: &str, now_local: &DateTime<Local>) -> Option<(DateTime<Local>, bool)> {
    parse_ics_date_with_tz(s, None, now_local)
}

fn extract_tzid(params: &str) -> Option<&str> {
    for part in params.split(';') {
        if let Some((k, v)) = part.split_once('=') {
            if k.trim().eq_ignore_ascii_case("TZID") {
                return Some(v.trim().trim_matches('"'));
            }
        }
    }
    None
}

fn parse_ics_prop_date(line: &str, now_local: &DateTime<Local>) -> Option<(DateTime<Local>, bool)> {
    if let Some((meta, val)) = line.split_once(':') {
        let tzid = extract_tzid(meta);
        parse_ics_date_with_tz(val, tzid, now_local)
    } else {
        parse_ics_date(line, now_local)
    }
}

fn unescape_ics_text(s: &str) -> String {
    s.replace(r"\,", ",")
        .replace(r"\;", ";")
        .replace(r"\n", " ")
        .replace(r"\N", " ")
        .replace(r"\\", r"\")
        .trim()
        .to_string()
}

#[derive(Debug, Clone)]
struct RawVEvent {
    uid: String,
    summary: String,
    description: String,
    location: String,
    start_dt: DateTime<Local>,
    end_dt: DateTime<Local>,
    is_all_day: bool,
    rrule: Option<String>,
    exdates: Vec<DateTime<Local>>,
    recurrence_id: Option<DateTime<Local>>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Freq {
    Daily,
    Weekly,
    Monthly,
    Yearly,
}

#[derive(Debug, Clone)]
struct RRule {
    freq: Freq,
    interval: i64,
    count: Option<usize>,
    until: Option<DateTime<Local>>,
    byday: Vec<(Option<i32>, Weekday)>,
    bymonthday: Vec<i32>,
    bymonth: Vec<u32>,
    wkst: Weekday,
}

fn parse_weekday(s: &str) -> Option<Weekday> {
    match s {
        "MO" => Some(Weekday::Mon),
        "TU" => Some(Weekday::Tue),
        "WE" => Some(Weekday::Wed),
        "TH" => Some(Weekday::Thu),
        "FR" => Some(Weekday::Fri),
        "SA" => Some(Weekday::Sat),
        "SU" => Some(Weekday::Sun),
        _ => None,
    }
}

fn parse_byday_token(tok: &str) -> Option<(Option<i32>, Weekday)> {
    let t = tok.trim();
    if t.len() < 2 {
        return None;
    }
    let (num_part, day_part) = t.split_at(t.len() - 2);
    let wd = parse_weekday(day_part)?;
    let nth = if num_part.is_empty() {
        None
    } else {
        num_part.parse::<i32>().ok()
    };
    Some((nth, wd))
}

fn parse_rrule(raw: &str, now: &DateTime<Local>) -> Option<RRule> {
    let mut freq: Option<Freq> = None;
    let mut interval: i64 = 1;
    let mut count: Option<usize> = None;
    let mut until: Option<DateTime<Local>> = None;
    let mut byday: Vec<(Option<i32>, Weekday)> = Vec::new();
    let mut bymonthday: Vec<i32> = Vec::new();
    let mut bymonth: Vec<u32> = Vec::new();
    let mut wkst: Weekday = Weekday::Mon;

    for part in raw.split(';') {
        if let Some((k, v)) = part.split_once('=') {
            let key = k.trim().to_uppercase();
            let val = v.trim();
            match key.as_str() {
                "FREQ" => {
                    freq = match val.to_uppercase().as_str() {
                        "DAILY" => Some(Freq::Daily),
                        "WEEKLY" => Some(Freq::Weekly),
                        "MONTHLY" => Some(Freq::Monthly),
                        "YEARLY" => Some(Freq::Yearly),
                        _ => None,
                    };
                }
                "INTERVAL" => {
                    if let Ok(i) = val.parse::<i64>() {
                        if i >= 1 {
                            interval = i;
                        }
                    }
                }
                "COUNT" => {
                    count = val.parse::<usize>().ok();
                }
                "UNTIL" => {
                    if let Some((mut dt, is_date_only)) = parse_ics_date(val, now) {
                        if is_date_only {
                            if let Some(end_of_day) = dt
                                .date_naive()
                                .and_hms_opt(23, 59, 59)
                                .and_then(|ndt| Local.from_local_datetime(&ndt).single())
                            {
                                dt = end_of_day;
                            }
                        }
                        until = Some(dt);
                    }
                }
                "BYDAY" => {
                    for tok in val.split(',') {
                        if let Some(bd) = parse_byday_token(tok) {
                            byday.push(bd);
                        }
                    }
                }
                "BYMONTHDAY" => {
                    for tok in val.split(',') {
                        if let Ok(d) = tok.trim().parse::<i32>() {
                            bymonthday.push(d);
                        }
                    }
                }
                "BYMONTH" => {
                    for tok in val.split(',') {
                        if let Ok(m) = tok.trim().parse::<u32>() {
                            if (1..=12).contains(&m) {
                                bymonth.push(m);
                            }
                        }
                    }
                }
                "WKST" => {
                    if let Some(w) = parse_weekday(&val.to_uppercase()) {
                        wkst = w;
                    }
                }
                _ => {}
            }
        }
    }

    freq.map(|f| RRule {
        freq: f,
        interval,
        count,
        until,
        byday,
        bymonthday,
        bymonth,
        wkst,
    })
}

fn days_in_month(year: i32, month: u32) -> u32 {
    let next = if month == 12 {
        NaiveDate::from_ymd_opt(year + 1, 1, 1)
    } else {
        NaiveDate::from_ymd_opt(year, month + 1, 1)
    };
    next.and_then(|d| d.pred_opt()).map(|d| d.day()).unwrap_or(28)
}

fn make_local_dt(date: NaiveDate, time: NaiveTime, fallback: &DateTime<Local>) -> DateTime<Local> {
    let naive = NaiveDateTime::new(date, time);
    Local
        .from_local_datetime(&naive)
        .earliest()
        .unwrap_or(*fallback)
}

fn is_excluded(
    ev: &RawVEvent,
    occ_start: &DateTime<Local>,
    overridden: &HashSet<(String, i64)>,
    overridden_dates: &HashSet<(String, NaiveDate)>,
) -> bool {
    let occ_ts = occ_start.timestamp();
    let occ_date = occ_start.date_naive();

    for ex in &ev.exdates {
        if ev.is_all_day {
            if ex.date_naive() == occ_date {
                return true;
            }
        } else if (ex.timestamp() - occ_ts).abs() <= 7200 {
            return true;
        }
    }

    if !ev.uid.is_empty() {
        if ev.is_all_day {
            if overridden_dates.contains(&(ev.uid.clone(), occ_date)) {
                return true;
            }
        } else if overridden.contains(&(ev.uid.clone(), occ_ts)) {
            return true;
        }
    }

    false
}

fn month_candidate_dates(
    year: i32,
    month: u32,
    default_day: u32,
    rrule: &RRule,
) -> Vec<NaiveDate> {
    let dim = days_in_month(year, month) as i32;
    let mut dates = Vec::new();

    if !rrule.bymonthday.is_empty() {
        for &md in &rrule.bymonthday {
            let target = if md > 0 { md } else { dim + 1 + md };
            if target >= 1 && target <= dim {
                if let Some(d) = NaiveDate::from_ymd_opt(year, month, target as u32) {
                    dates.push(d);
                }
            }
        }
    } else if !rrule.byday.is_empty() {
        for day in 1..=dim as u32 {
            if let Some(d) = NaiveDate::from_ymd_opt(year, month, day) {
                let wd = d.weekday();
                for &(nth_opt, target_wd) in &rrule.byday {
                    if wd == target_wd {
                        match nth_opt {
                            None => dates.push(d),
                            Some(n) if n > 0 => {
                                let occ = ((day as i32 - 1) / 7) + 1;
                                if occ == n {
                                    dates.push(d);
                                }
                            }
                            Some(n) if n < 0 => {
                                let rem = ((dim - day as i32) / 7) + 1;
                                if rem == -n {
                                    dates.push(d);
                                }
                            }
                            _ => {}
                        }
                    }
                }
            }
        }
    } else if default_day as i32 <= dim {
        if let Some(d) = NaiveDate::from_ymd_opt(year, month, default_day) {
            dates.push(d);
        }
    }

    dates.sort();
    dates.dedup();
    dates
}

fn expand_occurrences(
    ev: &RawVEvent,
    window_start: NaiveDate,
    window_end: NaiveDate,
    overridden: &HashSet<(String, i64)>,
    overridden_dates: &HashSet<(String, NaiveDate)>,
    now: &DateTime<Local>,
) -> Vec<(DateTime<Local>, DateTime<Local>)> {
    let duration = ev.end_dt.signed_duration_since(ev.start_dt);
    let duration_days = duration.num_days().max(0);
    // Catch multi-day occurrences that began before window_start and span into window_start
    let search_start = window_start - chrono::Duration::days(duration_days);

    let Some(rrule_str) = &ev.rrule else {
        return vec![(ev.start_dt, ev.end_dt)];
    };

    let Some(rrule) = parse_rrule(rrule_str, now) else {
        return vec![(ev.start_dt, ev.end_dt)];
    };

    let start_date = ev.start_dt.date_naive();
    let start_time = ev.start_dt.time();
    let mut results = Vec::new();
    let mut generated_count: usize = 0;

    // Emit helper; returns false if we hit COUNT or UNTIL or passed window_end
    let mut process_candidate = |cand_date: NaiveDate| -> bool {
        if cand_date < start_date {
            return true;
        }
        let occ_start = make_local_dt(cand_date, start_time, now);
        if let Some(until) = rrule.until {
            if occ_start > until {
                return false;
            }
        }
        generated_count += 1;
        if let Some(max_c) = rrule.count {
            if generated_count > max_c {
                return false;
            }
        }
        if cand_date > window_end {
            return false;
        }
        if cand_date >= search_start && !is_excluded(ev, &occ_start, overridden, overridden_dates) {
            let occ_end = occ_start + duration;
            results.push((occ_start, occ_end));
        }
        true
    };

    match rrule.freq {
        Freq::Daily => {
            let mut k = 0i64;
            if rrule.count.is_none() && search_start > start_date {
                let diff = (search_start - start_date).num_days();
                k = (diff / rrule.interval).max(0);
            }
            loop {
                let cand = start_date + chrono::Duration::days(k * rrule.interval);
                if !process_candidate(cand) {
                    break;
                }
                k += 1;
            }
        }
        Freq::Weekly => {
            let wkst_num = rrule.wkst.num_days_from_sunday() as i64;
            let start_wd_num = start_date.weekday().num_days_from_sunday() as i64;
            let offset_to_wkst = (start_wd_num - wkst_num).rem_euclid(7);
            let first_week_start = start_date - chrono::Duration::days(offset_to_wkst);

            let mut w = 0i64;
            if rrule.count.is_none() && search_start > first_week_start {
                let weeks_diff = (search_start - first_week_start).num_days() / 7;
                w = (weeks_diff / rrule.interval).max(0);
            }

            'week_loop: loop {
                let week_start = first_week_start + chrono::Duration::days(w * rrule.interval * 7);
                if week_start > window_end {
                    break;
                }
                for d_off in 0..7i64 {
                    let cand = week_start + chrono::Duration::days(d_off);
                    let matches_day = if rrule.byday.is_empty() {
                        cand.weekday() == start_date.weekday()
                    } else {
                        rrule.byday.iter().any(|(_, wd)| *wd == cand.weekday())
                    };
                    if matches_day && !process_candidate(cand) {
                        break 'week_loop;
                    }
                }
                w += 1;
            }
        }
        Freq::Monthly => {
            let start_total_months = start_date.year() * 12 + (start_date.month() as i32 - 1);
            let mut m = 0i64;
            if rrule.count.is_none() && search_start > start_date {
                let search_total_months =
                    search_start.year() * 12 + (search_start.month() as i32 - 1);
                let m_diff = (search_total_months - start_total_months) as i64;
                m = (m_diff / rrule.interval).max(0);
            }

            'month_loop: loop {
                let total_m = start_total_months + (m * rrule.interval) as i32;
                let year = total_m.div_euclid(12);
                let month = (total_m.rem_euclid(12) + 1) as u32;
                if let Some(first_of_m) = NaiveDate::from_ymd_opt(year, month, 1) {
                    if first_of_m > window_end {
                        break;
                    }
                }
                for cand in month_candidate_dates(year, month, start_date.day(), &rrule) {
                    if !process_candidate(cand) {
                        break 'month_loop;
                    }
                }
                m += 1;
            }
        }
        Freq::Yearly => {
            let mut y = 0i64;
            if rrule.count.is_none() && search_start.year() > start_date.year() {
                let y_diff = (search_start.year() - start_date.year()) as i64;
                y = (y_diff / rrule.interval).max(0);
            }

            'year_loop: loop {
                let year = start_date.year() + (y * rrule.interval) as i32;
                if let Some(jan1) = NaiveDate::from_ymd_opt(year, 1, 1) {
                    if jan1 > window_end {
                        break;
                    }
                }
                let mut months = if rrule.bymonth.is_empty() {
                    vec![start_date.month()]
                } else {
                    rrule.bymonth.clone()
                };
                months.sort();
                months.dedup();
                for month in months {
                    for cand in month_candidate_dates(year, month, start_date.day(), &rrule) {
                        if !process_candidate(cand) {
                            break 'year_loop;
                        }
                    }
                }
                y += 1;
            }
        }
    }

    results
}

fn parse_calendar_feed(raw_ics: &str, cal: &CalendarConfig, now: &DateTime<Local>) -> Vec<EventItem> {
    let lines = unfold_ics_lines(raw_ics);
    let mut raw_events: Vec<RawVEvent> = Vec::new();
    let mut in_event = false;

    let mut uid = String::new();
    let mut summary = String::new();
    let mut description = String::new();
    let mut location = String::new();
    let mut dtstart_str = String::new();
    let mut dtend_str = String::new();
    let mut rrule_opt: Option<String> = None;
    let mut exdates: Vec<DateTime<Local>> = Vec::new();
    let mut recurrence_id: Option<DateTime<Local>> = None;

    for line in lines {
        if line == "BEGIN:VEVENT" {
            in_event = true;
            uid.clear();
            summary.clear();
            description.clear();
            location.clear();
            dtstart_str.clear();
            dtend_str.clear();
            rrule_opt = None;
            exdates.clear();
            recurrence_id = None;
            continue;
        }

        if line == "END:VEVENT" {
            in_event = false;

            if summary.is_empty() {
                summary = "Untitled Event".to_string();
            }

            if let Some((start_dt, is_all_day)) = parse_ics_prop_date(&dtstart_str, now) {
                let end_dt = if !dtend_str.is_empty() {
                    parse_ics_prop_date(&dtend_str, now)
                        .map(|(d, _)| d)
                        .unwrap_or_else(|| start_dt + chrono::Duration::hours(1))
                } else if is_all_day {
                    start_dt + chrono::Duration::days(1)
                } else {
                    start_dt + chrono::Duration::hours(1)
                };

                raw_events.push(RawVEvent {
                    uid: uid.clone(),
                    summary: summary.clone(),
                    description: description.clone(),
                    location: location.clone(),
                    start_dt,
                    end_dt,
                    is_all_day,
                    rrule: rrule_opt.clone(),
                    exdates: exdates.clone(),
                    recurrence_id,
                });
            }
            continue;
        }

        if in_event {
            if line.starts_with("UID:") {
                uid = line[4..].to_string();
            } else if line.starts_with("SUMMARY:") || line.starts_with("SUMMARY;") {
                if let Some(idx) = line.find(':') {
                    summary = line[idx + 1..].to_string();
                }
            } else if line.starts_with("DESCRIPTION:") || line.starts_with("DESCRIPTION;") {
                if let Some(idx) = line.find(':') {
                    description = line[idx + 1..].to_string();
                }
            } else if line.starts_with("LOCATION:") || line.starts_with("LOCATION;") {
                if let Some(idx) = line.find(':') {
                    location = line[idx + 1..].to_string();
                }
            } else if line.starts_with("DTSTART") {
                dtstart_str = line.clone();
            } else if line.starts_with("DTEND") {
                dtend_str = line.clone();
            } else if line.starts_with("RRULE:") {
                rrule_opt = Some(line[6..].to_string());
            } else if line.starts_with("EXDATE") {
                if let Some((meta, vals)) = line.split_once(':') {
                    let tzid = extract_tzid(meta);
                    for part in vals.split(',') {
                        if let Some((dt, _)) = parse_ics_date_with_tz(part, tzid, now) {
                            exdates.push(dt);
                        }
                    }
                }
            } else if line.starts_with("RECURRENCE-ID") {
                if let Some((dt, _)) = parse_ics_prop_date(&line, now) {
                    recurrence_id = Some(dt);
                }
            }
        }
    }

    // Index RECURRENCE-ID overrides so original recurring slots are suppressed
    let mut overridden: HashSet<(String, i64)> = HashSet::new();
    let mut overridden_dates: HashSet<(String, NaiveDate)> = HashSet::new();
    for ev in &raw_events {
        if let Some(rid) = ev.recurrence_id {
            if !ev.uid.is_empty() {
                overridden.insert((ev.uid.clone(), rid.timestamp()));
                overridden_dates.insert((ev.uid.clone(), rid.date_naive()));
            }
        }
    }

    let today_date = now.date_naive();
    let max_upcoming = today_date + chrono::Duration::days(7);
    let mut events = Vec::new();

    for ev in &raw_events {
        let occurrences = expand_occurrences(
            ev,
            today_date,
            max_upcoming,
            &overridden,
            &overridden_dates,
            now,
        );

        let full_search_text = format!("{} {} {}", ev.summary, ev.description, ev.location);
        let meet_url = extract_meeting_link(&full_search_text);
        let clean_title = unescape_ics_text(&ev.summary);
        let clean_desc = unescape_ics_text(&ev.description);
        let clean_loc = unescape_ics_text(&ev.location);
        let cal_color = cal.color.clone().unwrap_or_else(|| "#f6c177".to_string());

        for (start_dt, end_dt) in occurrences {
            let event_start_date = start_dt.date_naive();
            let event_end_date = end_dt.date_naive();

            // Event occurs today if its start date is today, or multi-day spanning today
            // Note: for all-day events, DTEND is exclusive (midnight next day), so use > today_date
            let matches_today = if ev.is_all_day {
                event_start_date <= today_date && event_end_date > today_date
            } else {
                (event_start_date == today_date)
                    || (event_start_date < today_date && end_dt > *now && event_end_date >= today_date)
            };

            let is_upcoming = event_start_date > today_date && event_start_date <= max_upcoming;

            if matches_today || is_upcoming {
                let is_now = if ev.is_all_day {
                    matches_today
                } else {
                    *now >= start_dt && *now < end_dt
                };

                let diff_mins = (start_dt.timestamp() - now.timestamp()) / 60;

                let time_str = if ev.is_all_day {
                    "All day".to_string()
                } else {
                    format!(
                        "{} - {}",
                        start_dt.format("%I:%M %p").to_string().trim_start_matches('0'),
                        end_dt.format("%I:%M %p").to_string().trim_start_matches('0')
                    )
                };

                let date_str = if event_start_date == today_date {
                    "Today".to_string()
                } else if event_start_date == today_date + chrono::Duration::days(1) {
                    "Tomorrow".to_string()
                } else {
                    start_dt.format("%A, %b %d").to_string()
                };

                let base_id = if ev.uid.is_empty() {
                    format!("evt_{}", start_dt.timestamp())
                } else if ev.rrule.is_some() {
                    format!("{}_{}", ev.uid, start_dt.timestamp())
                } else {
                    ev.uid.clone()
                };

                events.push(EventItem {
                    id: base_id,
                    title: clean_title.clone(),
                    description: clean_desc.clone(),
                    location: clean_loc.clone(),
                    calendar_name: cal.name.clone(),
                    calendar_color: cal_color.clone(),
                    is_all_day: ev.is_all_day,
                    is_now,
                    is_today: matches_today,
                    starts_in_mins: diff_mins,
                    time_str,
                    date_str,
                    start_epoch: start_dt.timestamp(),
                    end_epoch: end_dt.timestamp(),
                    meet_url: meet_url.clone(),
                });
            }
        }
    }

    events
}

fn read_cached_data() -> Option<Value> {
    let p = Path::new(CACHE_FILE);
    if !p.exists() {
        return None;
    }
    let data = fs::read_to_string(p).ok()?;
    serde_json::from_str(&data).ok()
}

fn cache_is_fresh() -> bool {
    let p = Path::new(CACHE_FILE);
    if let Ok(meta) = p.metadata() {
        if let Ok(mtime) = meta.modified() {
            if let Ok(dur) = SystemTime::now().duration_since(mtime) {
                return dur.as_secs() < CACHE_TTL_SECS;
            }
        }
    }
    false
}

pub fn run(args: &[String]) {
    let force = args.iter().any(|a| a == "--force" || a == "-f");
    let now = Local::now();
    let online = is_system_online();

    // If offline or fresh cache (and not forcing), return cache
    if !online || (!force && cache_is_fresh()) {
        if let Some(mut cached) = read_cached_data() {
            if !online {
                if let Some(obj) = cached.as_object_mut() {
                    obj.insert("offline".to_string(), json!(true));
                }
            }
            println!("{}", cached);
            return;
        }
    }

    if !online {
        println!("{}", json!({
            "status": "offline",
            "offline": true,
            "count": 0,
            "next_event": null,
            "today_events": [],
            "upcoming_events": [],
            "last_updated": "Offline"
        }));
        return;
    }

    let calendars = get_config_calendars();
    let mut all_events: Vec<EventItem> = Vec::new();
    let mut cal_names = Vec::new();

    for cal in &calendars {
        cal_names.push(cal.name.clone());
        match ureq::get(&cal.url)
            .timeout(Duration::from_secs(8))
            .call()
        {
            Ok(resp) => {
                if let Ok(text) = resp.into_string() {
                    let mut events = parse_calendar_feed(&text, cal, &now);
                    all_events.append(&mut events);
                }
            }
            Err(e) => {
                eprintln!("Warning: Failed to fetch calendar '{}': {}", cal.name, e);
            }
        }
    }

    // Sort all events by start timestamp
    all_events.sort_by_key(|e| e.start_epoch);

    // Split into today and upcoming
    let today_events: Vec<EventItem> = all_events.iter().filter(|e| e.is_today).cloned().collect();
    let upcoming_events: Vec<EventItem> = all_events
        .iter()
        .filter(|e| !e.is_today && e.start_epoch >= now.timestamp())
        .take(10)
        .cloned()
        .collect();

    // Determine next event (prefer timed upcoming/now event over all-day)
    let next_event = today_events
        .iter()
        .find(|e| !e.is_all_day && (e.is_now || e.starts_in_mins >= 0))
        .or_else(|| today_events.iter().find(|e| e.is_now || e.starts_in_mins >= 0))
        .or_else(|| upcoming_events.first());

    let last_updated = now.format("%I:%M %p").to_string().trim_start_matches('0').to_string();

    let output = json!({
        "status": "ok",
        "offline": false,
        "calendars": cal_names,
        "count": today_events.len(),
        "next_event": next_event,
        "today_events": today_events,
        "upcoming_events": upcoming_events,
        "last_updated": last_updated
    });

    // Write to cache
    if let Ok(content) = serde_json::to_string(&output) {
        let _ = fs::write(CACHE_FILE, content);
    }

    println!("{}", output);
}

#[cfg(test)]
mod tests {
    use super::*;

    fn test_cal() -> CalendarConfig {
        CalendarConfig {
            name: "Test".to_string(),
            url: String::new(),
            color: Some("#ffffff".to_string()),
        }
    }

    fn local_now(y: i32, m: u32, d: u32, h: u32, min: u32) -> DateTime<Local> {
        let ndt = NaiveDate::from_ymd_opt(y, m, d)
            .unwrap()
            .and_hms_opt(h, min, 0)
            .unwrap();
        Local.from_local_datetime(&ndt).earliest().unwrap()
    }

    #[test]
    fn rrule_count_emits_exact_count() {
        let now = local_now(2026, 11, 25, 8, 0);
        let ics = "\
BEGIN:VCALENDAR
BEGIN:VEVENT
UID:count-test
DTSTART:20261125T090000
DTEND:20261125T100000
RRULE:FREQ=DAILY;COUNT=3
SUMMARY:Daily Standup
END:VEVENT
END:VCALENDAR";
        let events = parse_calendar_feed(ics, &test_cal(), &now);
        assert_eq!(events.len(), 3);
        assert_eq!(events[0].date_str, "Today");
        assert_eq!(events[1].date_str, "Tomorrow");
    }

    #[test]
    fn rrule_exdate_and_recurrence_id_override() {
        let now = local_now(2026, 11, 25, 8, 0);
        let ics = "\
BEGIN:VCALENDAR
BEGIN:VEVENT
UID:series-1
DTSTART:20261125T090000
DTEND:20261125T100000
RRULE:FREQ=DAILY;COUNT=4
EXDATE:20261126T090000
SUMMARY:Sync
END:VEVENT
BEGIN:VEVENT
UID:series-1
RECURRENCE-ID:20261127T090000
DTSTART:20261127T110000
DTEND:20261127T120000
SUMMARY:Sync (Moved)
END:VEVENT
END:VCALENDAR";
        let events = parse_calendar_feed(ics, &test_cal(), &now);
        // Days 25, 27 (moved), 28 -> 3 events; day 26 excluded, original day 27 suppressed
        assert_eq!(events.len(), 3);
        assert!(events.iter().any(|e| e.title == "Sync (Moved)"));
        assert_eq!(
            events.iter().filter(|e| e.title == "Sync").count(),
            2
        );
    }

    #[test]
    fn rrule_utc_tzid_parsed_to_local() {
        let now = local_now(2026, 11, 25, 8, 0);
        let dt_utc = parse_ics_prop_date("DTSTART;TZID=UTC:20261125T120000", &now).unwrap();
        let dt_z = parse_ics_prop_date("DTSTART:20261125T120000Z", &now).unwrap();
        assert_eq!(dt_utc.0.timestamp(), dt_z.0.timestamp());
    }
}
