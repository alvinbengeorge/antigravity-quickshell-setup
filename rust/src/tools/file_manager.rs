use serde::Serialize;
use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{SystemTime, UNIX_EPOCH};

#[derive(Serialize)]
struct FileEntry {
    name: String,
    path: String,
    is_dir: bool,
    is_symlink: bool,
    size: u64,
    size_str: String,
    ext: String,
    kind: String,
    mtime: u64,
    mtime_str: String,
    git_status: String, // "", "M", "A", "?", "D", "R", "dirty"
    git_add: usize,
    git_del: usize,
}

#[derive(Serialize, Default)]
struct GitSummary {
    is_repo: bool,
    branch: String,
    ahead: usize,
    behind: usize,
    dirty: usize,
    staged: usize,
    modified: usize,
    untracked: usize,
    added: usize,
    deleted: usize,
    last_hash: String,
    last_msg: String,
    last_author: String,
    last_time: String,
}

#[derive(Serialize)]
struct ListResult {
    ok: bool,
    path: String,
    parent: String,
    git_branch: String,
    git_dirty: usize,
    git: GitSummary,
    items: Vec<FileEntry>,
    error: Option<String>,
}

#[derive(Serialize)]
struct PreviewResult {
    ok: bool,
    path: String,
    name: String,
    kind: String, // "image" | "text" | "binary" | "dir"
    size_str: String,
    mtime_str: String,
    ext: String,
    line_count: usize,
    content: String,
    truncated: bool,
    error: Option<String>,
}

fn fetch_git_info(dir: &Path) -> (GitSummary, HashMap<String, (String, usize, usize)>) {
    let mut summary = GitSummary::default();
    let mut map: HashMap<String, (String, usize, usize)> = HashMap::new();

    let root_out = Command::new("git")
        .args(["-C", dir.to_str().unwrap_or("."), "rev-parse", "--show-toplevel"])
        .output();
    let repo_root = match root_out {
        Ok(o) if o.status.success() => String::from_utf8_lossy(&o.stdout).trim().to_string(),
        _ => return (summary, map),
    };
    summary.is_repo = true;

    let rel_prefix = dir
        .strip_prefix(&repo_root)
        .ok()
        .map(|p| p.to_string_lossy().to_string())
        .unwrap_or_default();

    // Branch
    summary.branch = Command::new("git")
        .args(["-C", &repo_root, "branch", "--show-current"])
        .output()
        .ok()
        .filter(|o| o.status.success())
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_default();

    // Ahead / Behind vs upstream
    if let Ok(o) = Command::new("git")
        .args(["-C", &repo_root, "rev-list", "--left-right", "--count", "@{u}...HEAD"])
        .output()
    {
        if o.status.success() {
            let txt = String::from_utf8_lossy(&o.stdout);
            let mut parts = txt.split_whitespace();
            summary.behind = parts.next().and_then(|s| s.parse().ok()).unwrap_or(0);
            summary.ahead = parts.next().and_then(|s| s.parse().ok()).unwrap_or(0);
        }
    }

    // Last commit metadata
    if let Ok(o) = Command::new("git")
        .args(["-C", &repo_root, "log", "-1", "--format=%h%x1f%s%x1f%an%x1f%cr"])
        .output()
    {
        if o.status.success() {
            let txt = String::from_utf8_lossy(&o.stdout);
            let parts: Vec<&str> = txt.trim().split('\x1f').collect();
            if parts.len() >= 4 {
                summary.last_hash = parts[0].to_string();
                summary.last_msg = parts[1].to_string();
                summary.last_author = parts[2].to_string();
                summary.last_time = parts[3].to_string();
            }
        }
    }

    // Per-file status
    if let Ok(o) = Command::new("git")
        .args(["-C", &repo_root, "status", "--porcelain=v1", "-uall"])
        .output()
    {
        if o.status.success() {
            for line in String::from_utf8_lossy(&o.stdout).lines() {
                if line.len() < 4 {
                    continue;
                }
                summary.dirty += 1;
                let bx = line.as_bytes()[0];
                let by = line.as_bytes()[1];
                if bx != b' ' && bx != b'?' {
                    summary.staged += 1;
                }
                if bx == b'?' && by == b'?' {
                    summary.untracked += 1;
                } else if by != b' ' {
                    summary.modified += 1;
                }

                let code_xy = &line[0..2];
                let raw_file = line[3..].trim();
                let file_part = raw_file.split(" -> ").last().unwrap_or(raw_file).trim_matches('"');
                let badge = if code_xy == "??" {
                    "?"
                } else if code_xy.contains('D') {
                    "D"
                } else if code_xy.contains('R') {
                    "R"
                } else if code_xy.contains('A') {
                    "A"
                } else {
                    "M"
                };

                let inside = if rel_prefix.is_empty() {
                    Some(file_part)
                } else {
                    file_part.strip_prefix(&format!("{}/", rel_prefix))
                };
                if let Some(sub) = inside {
                    if let Some((first, _)) = sub.split_once('/') {
                        map.entry(first.to_string()).or_insert_with(|| ("dirty".to_string(), 0, 0));
                    } else {
                        map.insert(sub.to_string(), (badge.to_string(), 0, 0));
                    }
                }
            }
        }
    }

    // Per-file & repo-wide +/- diff line counts
    if let Ok(o) = Command::new("git")
        .args(["-C", &repo_root, "diff", "--numstat", "HEAD"])
        .output()
    {
        if o.status.success() {
            for line in String::from_utf8_lossy(&o.stdout).lines() {
                let cols: Vec<&str> = line.split('\t').collect();
                if cols.len() < 3 {
                    continue;
                }
                let add = cols[0].parse::<usize>().unwrap_or(0);
                let del = cols[1].parse::<usize>().unwrap_or(0);
                summary.added += add;
                summary.deleted += del;

                let file_part = cols[2].trim();
                let inside = if rel_prefix.is_empty() {
                    Some(file_part)
                } else {
                    file_part.strip_prefix(&format!("{}/", rel_prefix))
                };
                if let Some(sub) = inside {
                    if let Some((first, _)) = sub.split_once('/') {
                        let e = map.entry(first.to_string()).or_insert_with(|| ("dirty".to_string(), 0, 0));
                        e.1 += add;
                        e.2 += del;
                    } else {
                        let e = map.entry(sub.to_string()).or_insert_with(|| ("M".to_string(), 0, 0));
                        e.1 += add;
                        e.2 += del;
                    }
                }
            }
        }
    }

    (summary, map)
}

fn cmd_diff(args: &[String]) {
    let path = match args.first() {
        Some(p) => expand_home(p),
        None => return print_action(false, "No path given".to_string()),
    };
    let dir = path.parent().unwrap_or(Path::new("."));
    let out = Command::new("git")
        .args(["-C", dir.to_str().unwrap_or("."), "diff", "HEAD", "--", path.to_str().unwrap_or("")])
        .output();
    match out {
        Ok(o) => {
            let txt = String::from_utf8_lossy(&o.stdout).to_string();
            let capped = if txt.len() > 24576 { &txt[..24576] } else { &txt };
            println!("{}", serde_json::to_string(&PreviewResult {
                ok: true,
                path: path.to_string_lossy().to_string(),
                name: path.file_name().and_then(|s| s.to_str()).unwrap_or("").to_string(),
                kind: "diff".to_string(),
                size_str: format!("{} lines", capped.lines().count()),
                mtime_str: String::new(),
                ext: "diff".to_string(),
                line_count: capped.lines().count(),
                content: capped.to_string(),
                truncated: txt.len() > 24576,
                error: None,
            }).unwrap());
        }
        Err(e) => print_action(false, e.to_string()),
    }
}

#[derive(Serialize)]
struct ActionResult {
    ok: bool,
    message: String,
}

fn format_size(bytes: u64) -> String {
    if bytes < 1024 {
        format!("{} B", bytes)
    } else if bytes < 1024 * 1024 {
        format!("{:.1} KB", bytes as f64 / 1024.0)
    } else if bytes < 1024 * 1024 * 1024 {
        format!("{:.1} MB", bytes as f64 / (1024.0 * 1024.0))
    } else {
        format!("{:.2} GB", bytes as f64 / (1024.0 * 1024.0 * 1024.0))
    }
}

fn format_rel_time(mtime: u64) -> String {
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    if now <= mtime {
        return "now".to_string();
    }
    let diff = now - mtime;
    if diff < 60 {
        "just now".to_string()
    } else if diff < 3600 {
        format!("{}m ago", diff / 60)
    } else if diff < 86400 {
        format!("{}h ago", diff / 3600)
    } else if diff < 86400 * 30 {
        format!("{}d ago", diff / 86400)
    } else {
        format!("{}mo ago", diff / (86400 * 30))
    }
}

fn classify_kind(is_dir: bool, ext: &str) -> &'static str {
    if is_dir {
        return "dir";
    }
    match ext {
        "png" | "jpg" | "jpeg" | "webp" | "gif" | "svg" | "bmp" | "ico" | "avif" => "image",
        "mp4" | "mkv" | "webm" | "mov" | "avi" => "video",
        "mp3" | "wav" | "flac" | "ogg" | "m4a" | "opus" => "audio",
        "zip" | "tar" | "gz" | "xz" | "bz2" | "7z" | "rar" | "zst" => "archive",
        "rs" | "qml" | "js" | "ts" | "tsx" | "jsx" | "py" | "go" | "c" | "cpp" | "h" | "hpp"
        | "java" | "kt" | "swift" | "sh" | "bash" | "zsh" | "lua" | "css" | "html" | "json"
        | "toml" | "yaml" | "yml" | "xml" | "sql" | "md" | "txt" | "ini" | "conf" | "log"
        | "frag" | "vert" | "glsl" | "csv" | "env" => "code",
        "pdf" | "doc" | "docx" | "odt" | "ppt" | "pptx" | "xls" | "xlsx" => "doc",
        _ => "file",
    }
}

fn is_image_ext(ext: &str) -> bool {
    matches!(
        ext,
        "png" | "jpg" | "jpeg" | "webp" | "gif" | "svg" | "bmp" | "ico" | "avif"
    )
}

fn expand_home(raw: &str) -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/".to_string());
    if raw.is_empty() || raw == "~" {
        return PathBuf::from(home);
    }
    if let Some(rest) = raw.strip_prefix("~/") {
        return PathBuf::from(home).join(rest);
    }
    PathBuf::from(raw)
}

fn cmd_list(args: &[String]) {
    let mut target = expand_home("");
    let mut show_hidden = false;
    let mut sort_by = "name".to_string();

    let mut i = 0;
    while i < args.len() {
        match args[i].as_str() {
            "--hidden" | "-a" => show_hidden = true,
            "--sort" => {
                if i + 1 < args.len() {
                    sort_by = args[i + 1].to_lowercase();
                    i += 1;
                }
            }
            s if !s.starts_with('-') => target = expand_home(s),
            _ => {}
        }
        i += 1;
    }

    let canon = fs::canonicalize(&target).unwrap_or(target);
    let parent = canon
        .parent()
        .map(|p| p.to_string_lossy().to_string())
        .unwrap_or_else(|| "/".to_string());

    let read = match fs::read_dir(&canon) {
        Ok(r) => r,
        Err(e) => {
            let res = ListResult {
                ok: false,
                path: canon.to_string_lossy().to_string(),
                parent,
                git_branch: String::new(),
                git_dirty: 0,
                git: GitSummary::default(),
                items: vec![],
                error: Some(e.to_string()),
            };
            println!("{}", serde_json::to_string(&res).unwrap());
            return;
        }
    };

    let (git_summary, git_map) = fetch_git_info(&canon);

    let mut items = Vec::new();
    for entry in read.flatten() {
        let name = entry.file_name().to_string_lossy().to_string();
        if !show_hidden && name.starts_with('.') {
            continue;
        }
        let path = entry.path();
        let sym_meta = fs::symlink_metadata(&path).ok();
        let is_symlink = sym_meta
            .as_ref()
            .map(|m| m.file_type().is_symlink())
            .unwrap_or(false);
        let meta = fs::metadata(&path).ok().or(sym_meta);
        let is_dir = meta.as_ref().map(|m| m.is_dir()).unwrap_or(false);
        let size = if is_dir {
            0
        } else {
            meta.as_ref().map(|m| m.len()).unwrap_or(0)
        };
        let mtime = meta
            .as_ref()
            .and_then(|m| m.modified().ok())
            .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
            .map(|d| d.as_secs())
            .unwrap_or(0);
        let ext = path
            .extension()
            .and_then(|e| e.to_str())
            .unwrap_or("")
            .to_lowercase();
        let kind = classify_kind(is_dir, &ext).to_string();

        let (git_status, git_add, git_del) = git_map.get(&name).cloned().unwrap_or_default();

        items.push(FileEntry {
            name,
            path: path.to_string_lossy().to_string(),
            is_dir,
            is_symlink,
            size,
            size_str: if is_dir {
                "DIR".to_string()
            } else {
                format_size(size)
            },
            ext,
            kind,
            mtime,
            mtime_str: format_rel_time(mtime),
            git_status,
            git_add,
            git_del,
        });
    }

    items.sort_by(|a, b| {
        b.is_dir.cmp(&a.is_dir).then_with(|| match sort_by.as_str() {
            "size" => b.size.cmp(&a.size).then_with(|| a.name.to_lowercase().cmp(&b.name.to_lowercase())),
            "mtime" => b.mtime.cmp(&a.mtime).then_with(|| a.name.to_lowercase().cmp(&b.name.to_lowercase())),
            _ => a.name.to_lowercase().cmp(&b.name.to_lowercase()),
        })
    });

    let res = ListResult {
        ok: true,
        path: canon.to_string_lossy().to_string(),
        parent,
        git_branch: git_summary.branch.clone(),
        git_dirty: git_summary.dirty,
        git: git_summary,
        items,
        error: None,
    };
    println!("{}", serde_json::to_string(&res).unwrap());
}

fn cmd_preview(args: &[String]) {
    let err_preview = |p: String, name: String, msg: String| {
        println!("{}", serde_json::to_string(&PreviewResult {
            ok: false, path: p, name, kind: "binary".to_string(),
            size_str: String::new(), mtime_str: String::new(), ext: String::new(),
            line_count: 0, content: String::new(), truncated: false, error: Some(msg),
        }).unwrap());
    };
    let path = match args.first() {
        Some(p) => expand_home(p),
        None => { err_preview(String::new(), String::new(), "No path given".to_string()); return; }
    };
    let name = path.file_name().and_then(|s| s.to_str()).unwrap_or("").to_string();
    let meta = match fs::metadata(&path) {
        Ok(m) => m,
        Err(e) => { err_preview(path.to_string_lossy().to_string(), name, e.to_string()); return; }
    };
    let mtime = meta.modified().ok().and_then(|t| t.duration_since(UNIX_EPOCH).ok()).map(|d| d.as_secs()).unwrap_or(0);
    let mtime_str = format_rel_time(mtime);
    let ext = path.extension().and_then(|e| e.to_str()).unwrap_or("").to_lowercase();

    if meta.is_dir() {
        let count = fs::read_dir(&path).map(|r| r.count()).unwrap_or(0);
        println!("{}", serde_json::to_string(&PreviewResult {
            ok: true, path: path.to_string_lossy().to_string(), name,
            kind: "dir".to_string(), size_str: format!("{} items", count),
            mtime_str, ext: "folder".to_string(), line_count: 0,
            content: String::new(), truncated: false, error: None,
        }).unwrap());
        return;
    }

    let size_str = format_size(meta.len());
    if is_image_ext(&ext) {
        println!("{}", serde_json::to_string(&PreviewResult {
            ok: true, path: path.to_string_lossy().to_string(), name,
            kind: "image".to_string(), size_str, mtime_str, ext, line_count: 0,
            content: String::new(), truncated: false, error: None,
        }).unwrap());
        return;
    }

    let max_bytes = 24576usize;
    let bytes = match fs::read(&path) {
        Ok(b) => b,
        Err(e) => { err_preview(path.to_string_lossy().to_string(), name, e.to_string()); return; }
    };
    let sample = &bytes[..bytes.len().min(max_bytes)];
    if sample.iter().take(1024).any(|&b| b == 0) {
        println!("{}", serde_json::to_string(&PreviewResult {
            ok: true, path: path.to_string_lossy().to_string(), name,
            kind: "binary".to_string(), size_str, mtime_str, ext, line_count: 0,
            content: String::new(), truncated: false, error: None,
        }).unwrap());
        return;
    }
    let content = String::from_utf8_lossy(sample).to_string();
    let line_count = content.lines().count();
    println!("{}", serde_json::to_string(&PreviewResult {
        ok: true, path: path.to_string_lossy().to_string(), name,
        kind: "text".to_string(), size_str, mtime_str, ext, line_count,
        content, truncated: bytes.len() > max_bytes, error: None,
    }).unwrap());
}

fn print_action(ok: bool, msg: String) {
    println!("{}", serde_json::to_string(&ActionResult { ok, message: msg }).unwrap());
}

fn copy_dir_recursive(src: &Path, dst: &Path) -> std::io::Result<()> {
    fs::create_dir_all(dst)?;
    for entry in fs::read_dir(src)? {
        let entry = entry?;
        let ty = entry.file_type()?;
        if ty.is_dir() {
            copy_dir_recursive(&entry.path(), &dst.join(entry.file_name()))?;
        } else {
            fs::copy(entry.path(), dst.join(entry.file_name()))?;
        }
    }
    Ok(())
}

pub fn run(args: &[String]) {
    let sub = args.first().map(|s| s.as_str()).unwrap_or("list");
    let rest = if args.is_empty() { &[] } else { &args[1..] };

    match sub {
        "list" | "ls" => cmd_list(rest),
        "preview" => cmd_preview(rest),
        "diff" => cmd_diff(rest),
        "mkdir" => {
            if rest.len() < 2 {
                return print_action(false, "Usage: mkdir <dir> <name>".to_string());
            }
            let target = expand_home(&rest[0]).join(&rest[1]);
            match fs::create_dir_all(&target) {
                Ok(_) => print_action(true, format!("Created {}", rest[1])),
                Err(e) => print_action(false, e.to_string()),
            }
        }
        "rename" => {
            if rest.len() < 2 {
                return print_action(false, "Usage: rename <path> <new_name>".to_string());
            }
            let src = expand_home(&rest[0]);
            let dst = match src.parent() {
                Some(p) => p.join(&rest[1]),
                None => return print_action(false, "Invalid source path".to_string()),
            };
            match fs::rename(&src, &dst) {
                Ok(_) => print_action(true, format!("Renamed to {}", rest[1])),
                Err(e) => print_action(false, e.to_string()),
            }
        }
        "copy" => {
            if rest.len() < 2 {
                return print_action(false, "Usage: copy <src> <dst_dir>".to_string());
            }
            let src = expand_home(&rest[0]);
            let fname = match src.file_name() {
                Some(n) => n,
                None => return print_action(false, "Invalid source".to_string()),
            };
            let dst = expand_home(&rest[1]).join(fname);
            let res = if src.is_dir() {
                copy_dir_recursive(&src, &dst)
            } else {
                fs::copy(&src, &dst).map(|_| ())
            };
            match res {
                Ok(_) => print_action(true, "Copied".to_string()),
                Err(e) => print_action(false, e.to_string()),
            }
        }
        "move" => {
            if rest.len() < 2 {
                return print_action(false, "Usage: move <src> <dst_dir>".to_string());
            }
            let src = expand_home(&rest[0]);
            let fname = match src.file_name() {
                Some(n) => n,
                None => return print_action(false, "Invalid source".to_string()),
            };
            let dst = expand_home(&rest[1]).join(fname);
            match fs::rename(&src, &dst) {
                Ok(_) => print_action(true, "Moved".to_string()),
                Err(e) => print_action(false, e.to_string()),
            }
        }
        "trash" => {
            if rest.is_empty() {
                return print_action(false, "Usage: trash <path>".to_string());
            }
            let p = expand_home(&rest[0]);
            let status = Command::new("gio").arg("trash").arg(&p).status();
            match status {
                Ok(s) if s.success() => print_action(true, "Moved to Trash".to_string()),
                Ok(_) => print_action(false, "gio trash failed".to_string()),
                Err(e) => print_action(false, e.to_string()),
            }
        }
        "open" => {
            if rest.is_empty() {
                return print_action(false, "Usage: open <path>".to_string());
            }
            let p = expand_home(&rest[0]);
            let res = Command::new("xdg-open").arg(&p).spawn();
            match res {
                Ok(_) => print_action(true, "Opened".to_string()),
                Err(e) => print_action(false, e.to_string()),
            }
        }
        _ => print_action(false, format!("Unknown file_manager subcommand: {}", sub)),
    }
}
