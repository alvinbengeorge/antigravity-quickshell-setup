use serde::{Deserialize, Serialize};
use std::fs::{self, File};
use std::io::{BufRead, BufReader, Write};
use std::thread::sleep;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

const CPU_PREV_FILE: &str = "/tmp/qs_cpu_prev.json";
const NET_PREV_FILE: &str = "/tmp/qs_net_prev.json";

#[derive(Serialize, Deserialize, Debug)]
struct CpuPrev {
    idle: f64,
    total: f64,
}

#[derive(Serialize, Deserialize, Debug)]
struct NetPrev {
    rx: u64,
    tx: u64,
    time: f64,
}

#[derive(Serialize, Debug)]
struct SystemStats {
    cpu: u32,
    cpu_temp: i32,
    gpu0_percent: i32,
    gpu0_mhz: u32,
    mem: u32,
    swap: u32,
    down: String,
    up: String,
    uptime_secs: u64,
    uptime_str: String,
    uptime_full: String,
}

fn read_trimmed(path: &str) -> Option<String> {
    fs::read_to_string(path).ok().map(|s| s.trim().to_string())
}

// 4. CPU package temperature (°C) — supports Intel coretemp, AMD k10temp/zenpower, acpitz fallback
fn compute_cpu_temp() -> i32 {
    let mut fallback: i32 = 0;
    if let Ok(entries) = fs::read_dir("/sys/class/hwmon") {
        for entry in entries.flatten() {
            let p = entry.path();
            let name = fs::read_to_string(p.join("name")).unwrap_or_default();
            let name = name.trim();
            if name == "coretemp" || name == "k10temp" || name == "zenpower" {
                if let Ok(raw) = fs::read_to_string(p.join("temp1_input")) {
                    if let Ok(mc) = raw.trim().parse::<i32>() {
                        if mc > 0 {
                            return (mc as f32 / 1000.0).round() as i32;
                        }
                    }
                }
            } else if name == "acpitz" && fallback == 0 {
                if let Ok(raw) = fs::read_to_string(p.join("temp1_input")) {
                    if let Ok(mc) = raw.trim().parse::<i32>() {
                        if mc > 0 {
                            fallback = (mc as f32 / 1000.0).round() as i32;
                        }
                    }
                }
            }
        }
    }
    fallback
}

// 5. Primary GPU (GPU0) — supports AMD gpu_busy_percent and Intel i915/xe frequency utilization
fn compute_gpu0() -> (i32, u32) {
    if let Ok(entries) = fs::read_dir("/sys/class/drm") {
        let mut cards: Vec<_> = entries
            .flatten()
            .filter_map(|e| {
                let name = e.file_name().to_string_lossy().to_string();
                if name.starts_with("card") && name[4..].chars().all(|c| c.is_ascii_digit()) {
                    Some((name, e.path()))
                } else {
                    None
                }
            })
            .collect();
        cards.sort_by(|a, b| a.0.cmp(&b.0));

        for (_name, path) in cards {
            let busy_path = path.join("device/gpu_busy_percent");
            if let Some(val) = read_trimmed(busy_path.to_str().unwrap_or("")) {
                if let Ok(pct) = val.parse::<i32>() {
                    return (pct.clamp(0, 100), 0);
                }
            }
            let act_path = path.join("gt_act_freq_mhz");
            let cur_path = path.join("gt_cur_freq_mhz");
            let max_path = path.join("gt_max_freq_mhz");
            let cur_str = read_trimmed(act_path.to_str().unwrap_or(""))
                .or_else(|| read_trimmed(cur_path.to_str().unwrap_or("")));
            let max_str = read_trimmed(max_path.to_str().unwrap_or(""));
            if let (Some(cs), Some(ms)) = (cur_str, max_str) {
                if let (Ok(cur), Ok(max)) = (cs.parse::<u32>(), ms.parse::<u32>()) {
                    if max > 0 {
                        let pct = ((cur as f32 / max as f32) * 100.0).round() as i32;
                        return (pct.clamp(0, 100), cur);
                    }
                }
            }
        }
    }
    (-1, 0)
}

fn current_time_secs() -> f64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs_f64())
        .unwrap_or(0.0)
}

fn format_speed(b_s: f64) -> String {
    if b_s < 1024.0 {
        format!("{}B", b_s.round() as u64)
    } else if b_s < 1024.0 * 1024.0 {
        let kb = b_s / 1024.0;
        if kb >= 100.0 {
            format!("{}K", kb.round() as u64)
        } else {
            format!("{:.1}K", kb)
        }
    } else {
        let mb = b_s / (1024.0 * 1024.0);
        format!("{:.1}M", mb)
    }
}

// 1. CPU differential
fn compute_cpu(prev: Option<&CpuPrev>) -> (u32, CpuPrev) {
    let mut idle = 0.0;
    let mut total = 0.0;

    if let Ok(file) = File::open("/proc/stat") {
        let mut reader = BufReader::new(file);
        let mut first_line = String::new();
        if reader.read_line(&mut first_line).is_ok() {
            let mut parts = first_line.split_whitespace();
            if parts.next() == Some("cpu") {
                let fields: Vec<f64> = parts.filter_map(|s| s.parse::<f64>().ok()).collect();
                if fields.len() >= 4 {
                    idle = fields[3] + if fields.len() > 4 { fields[4] } else { 0.0 };
                    total = fields.iter().sum();
                }
            }
        }
    }

    let mut cpu_pct = 0u32;
    if let Some(p) = prev {
        let d_idle = idle - p.idle;
        let d_total = total - p.total;
        if d_total > 0.0 {
            let ratio = 1.0 - (d_idle / d_total);
            cpu_pct = (ratio.clamp(0.0, 1.0) * 100.0).round() as u32;
        }
    }

    (cpu_pct, CpuPrev { idle, total })
}

// 2. RAM and Swap
fn compute_mem_swap() -> (u32, u32) {
    let mut mem_tot = 0u64;
    let mut mem_avail = 0u64;
    let mut swap_tot = 0u64;
    let mut swap_free = 0u64;

    if let Ok(file) = File::open("/proc/meminfo") {
        let reader = BufReader::new(file);
        for line in reader.lines().flatten() {
            if let Some((k, v)) = line.split_once(':') {
                let key = k.trim();
                let val_str = v.trim().split_whitespace().next().unwrap_or("0");
                match key {
                    "MemTotal" => mem_tot = val_str.parse().unwrap_or(0),
                    "MemAvailable" => mem_avail = val_str.parse().unwrap_or(0),
                    "SwapTotal" => swap_tot = val_str.parse().unwrap_or(0),
                    "SwapFree" => swap_free = val_str.parse().unwrap_or(0),
                    _ => {}
                }
            }
        }
    }

    let mem_pct = if mem_tot > 0 {
        let used = mem_tot.saturating_sub(mem_avail);
        ((used as f64 / mem_tot as f64) * 100.0).round() as u32
    } else {
        0
    };

    let swap_pct = if swap_tot > 0 {
        let used = swap_tot.saturating_sub(swap_free);
        ((used as f64 / swap_tot as f64) * 100.0).round() as u32
    } else {
        0
    };

    (mem_pct.min(100), swap_pct.min(100))
}

// 3. Network speed differential
fn compute_net(prev: Option<&NetPrev>, now: f64) -> (String, String, NetPrev) {
    let mut rx_total = 0u64;
    let mut tx_total = 0u64;

    if let Ok(file) = File::open("/proc/net/dev") {
        let reader = BufReader::new(file);
        for (idx, line) in reader.lines().flatten().enumerate() {
            if idx < 2 {
                continue;
            }
            if let Some((iface, stats)) = line.split_once(':') {
                let iface_clean = iface.trim();
                if iface_clean == "lo"
                    || iface_clean.starts_with("docker")
                    || iface_clean.starts_with("br-")
                    || iface_clean.starts_with("veth")
                {
                    continue;
                }
                let cols: Vec<&str> = stats.split_whitespace().collect();
                if cols.len() >= 9 {
                    if let Ok(rx) = cols[0].parse::<u64>() {
                        rx_total += rx;
                    }
                    if let Ok(tx) = cols[8].parse::<u64>() {
                        tx_total += tx;
                    }
                }
            }
        }
    }

    let mut rx_speed = 0.0;
    let mut tx_speed = 0.0;

    if let Some(p) = prev {
        let dt = now - p.time;
        if dt > 0.2 {
            let d_rx = rx_total.saturating_sub(p.rx) as f64;
            let d_tx = tx_total.saturating_sub(p.tx) as f64;
            rx_speed = (d_rx / dt).max(0.0);
            tx_speed = (d_tx / dt).max(0.0);
        }
    }

    (
        format_speed(rx_speed),
        format_speed(tx_speed),
        NetPrev {
            rx: rx_total,
            tx: tx_total,
            time: now,
        },
    )
}

// 4. System Uptime from /proc/uptime
fn compute_uptime() -> (u64, String, String) {
    let mut total_secs = 0u64;
    if let Ok(content) = fs::read_to_string("/proc/uptime") {
        if let Some(first) = content.split_whitespace().next() {
            if let Ok(val) = first.parse::<f64>() {
                total_secs = val as u64;
            }
        }
    }

    let days = total_secs / 86400;
    let hours = (total_secs % 86400) / 3600;
    let mins = (total_secs % 3600) / 60;

    let short = if days > 0 {
        format!("{}d {}h {}m", days, hours, mins)
    } else if hours > 0 {
        format!("{}h {}m", hours, mins)
    } else {
        format!("{}m", mins)
    };

    let mut parts = Vec::new();
    if days > 0 {
        parts.push(format!("{} day{}", days, if days == 1 { "" } else { "s" }));
    }
    if hours > 0 {
        parts.push(format!("{} hour{}", hours, if hours == 1 { "" } else { "s" }));
    }
    if mins > 0 {
        parts.push(format!("{} min{}", mins, if mins == 1 { "" } else { "s" }));
    }
    let full = if parts.is_empty() {
        "less than a minute".to_string()
    } else {
        parts.join(", ")
    };

    (total_secs, short, full)
}

fn run_oneshot() {
    let prev_cpu = fs::read_to_string(CPU_PREV_FILE)
        .ok()
        .and_then(|s| serde_json::from_str::<CpuPrev>(&s).ok());

    let (cpu_pct, new_cpu) = compute_cpu(prev_cpu.as_ref());
    if let Ok(json) = serde_json::to_string(&new_cpu) {
        let _ = fs::write(CPU_PREV_FILE, json);
    }

    let (mem_pct, swap_pct) = compute_mem_swap();

    let prev_net = fs::read_to_string(NET_PREV_FILE)
        .ok()
        .and_then(|s| serde_json::from_str::<NetPrev>(&s).ok());

    let now = current_time_secs();
    let (down, up, new_net) = compute_net(prev_net.as_ref(), now);
    if let Ok(json) = serde_json::to_string(&new_net) {
        let _ = fs::write(NET_PREV_FILE, json);
    }

    let (uptime_secs, uptime_str, uptime_full) = compute_uptime();
    let cpu_temp = compute_cpu_temp();
    let (gpu0_percent, gpu0_mhz) = compute_gpu0();

    let stats = SystemStats {
        cpu: cpu_pct,
        cpu_temp,
        gpu0_percent,
        gpu0_mhz,
        mem: mem_pct,
        swap: swap_pct,
        down,
        up,
        uptime_secs,
        uptime_str,
        uptime_full,
    };

    if let Ok(json) = serde_json::to_string(&stats) {
        println!("{}", json);
    }
}

fn run_stream(interval_ms: u64) {
    // Warm up reading
    let (_, c) = compute_cpu(None);
    let mut prev_cpu = Some(c);

    let now = current_time_secs();
    let (_, _, n) = compute_net(None, now);
    let mut prev_net = Some(n);

    let dur = Duration::from_millis(interval_ms);
    let mut stdout = std::io::stdout().lock();

    loop {
        sleep(dur);

        let (cpu_pct, new_cpu) = compute_cpu(prev_cpu.as_ref());
        prev_cpu = Some(new_cpu);

        let (mem_pct, swap_pct) = compute_mem_swap();

        let t = current_time_secs();
        let (down, up, new_net) = compute_net(prev_net.as_ref(), t);
        prev_net = Some(new_net);

        let (uptime_secs, uptime_str, uptime_full) = compute_uptime();
        let cpu_temp = compute_cpu_temp();
        let (gpu0_percent, gpu0_mhz) = compute_gpu0();

        let stats = SystemStats {
            cpu: cpu_pct,
            cpu_temp,
            gpu0_percent,
            gpu0_mhz,
            mem: mem_pct,
            swap: swap_pct,
            down,
            up,
            uptime_secs,
            uptime_str,
            uptime_full,
        };

        if let Ok(json) = serde_json::to_string(&stats) {
            let _ = writeln!(stdout, "{}", json);
            let _ = stdout.flush();
        }
    }
}

pub fn run(args: &[String]) {
    if !args.is_empty() && (args[0] == "--stream" || args[0] == "-s" || args[0] == "--watch") {
        let ms = args
            .get(1)
            .and_then(|s| s.parse::<u64>().ok())
            .unwrap_or(2500);
        run_stream(ms);
    } else {
        run_oneshot();
    }
}
