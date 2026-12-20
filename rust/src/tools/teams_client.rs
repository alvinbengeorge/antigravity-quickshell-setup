//! Native Microsoft Teams Client (`bin/teams_client`)
//! Reads tokens from `~/.config/lazyteams/tokens.env` and communicates directly
//! with Microsoft Teams `chatsvc` and Microsoft Graph APIs via `ureq`.

use chrono::{DateTime, Local};
use regex::Regex;
use serde_json::{json, Value};
use std::collections::HashMap;
use std::env;
use std::fs;
use std::path::PathBuf;
use std::process::Command;
use std::time::Duration;

fn home_dir() -> String {
    env::var("HOME").unwrap_or_else(|_| "/home/alvin".to_string())
}

fn tokens_path() -> PathBuf {
    PathBuf::from(home_dir()).join(".config/lazyteams/tokens.env")
}

fn cache_path() -> PathBuf {
    PathBuf::from(home_dir()).join(".local/state/quickshell/user/teams-cache.json")
}

fn title_cache_path() -> PathBuf {
    PathBuf::from(home_dir()).join(".local/state/quickshell/user/teams-titles.json")
}

fn load_title_cache() -> HashMap<String, String> {
    fs::read_to_string(title_cache_path())
        .ok()
        .and_then(|s| serde_json::from_str::<HashMap<String, String>>(&s).ok())
        .unwrap_or_default()
}

fn save_title_cache(map: &HashMap<String, String>) {
    let p = title_cache_path();
    if let Some(parent) = p.parent() {
        let _ = fs::create_dir_all(parent);
    }
    if let Ok(s) = serde_json::to_string_pretty(map) {
        let _ = fs::write(p, s);
    }
}

fn enrich_titles_from_graph(graph_token: &str, titles: &mut HashMap<String, String>) {
    let agent = ureq::AgentBuilder::new()
        .timeout(Duration::from_secs(5))
        .build();
    let url = "https://graph.microsoft.com/v1.0/me/chats?$top=50&$expand=members";
    let Ok(resp) = agent
        .get(url)
        .set("Authorization", &format!("Bearer {graph_token}"))
        .call()
    else {
        return;
    };
    let Ok(body) = resp.into_json::<Value>() else {
        return;
    };
    if let Some(items) = body.get("value").and_then(|v| v.as_array()) {
        for c in items {
            let id = c.get("id").and_then(|v| v.as_str()).unwrap_or("");
            if id.is_empty() {
                continue;
            }
            let topic = c.get("topic").and_then(|v| v.as_str()).unwrap_or("").trim();
            if !topic.is_empty() {
                titles.insert(id.to_string(), topic.to_string());
                continue;
            }
            if let Some(arr) = c.get("members").and_then(|v| v.as_array()) {
                let all: Vec<String> = arr
                    .iter()
                    .filter_map(|m| m.get("displayName").and_then(|v| v.as_str()))
                    .map(|s| s.to_string())
                    .collect();
                let filtered: Vec<String> = all
                    .iter()
                    .filter(|n| !n.eq_ignore_ascii_case("Alvin George"))
                    .cloned()
                    .collect();
                let chosen = if !filtered.is_empty() { filtered } else { all };
                if !chosen.is_empty() {
                    titles.insert(id.to_string(), chosen.join(", "));
                }
            }
        }
        save_title_cache(titles);
    }
}

fn load_tokens() -> HashMap<String, String> {
    let mut map = HashMap::new();
    let Ok(raw) = fs::read_to_string(tokens_path()) else {
        return map;
    };
    for line in raw.lines() {
        let trimmed = line.trim();
        let rest = trimmed.strip_prefix("export ").unwrap_or(trimmed);
        if let Some((k, v)) = rest.split_once('=') {
            let val = v.trim().trim_matches('\'').trim_matches('"').to_string();
            if !val.is_empty() {
                map.insert(k.trim().to_string(), val);
            }
        }
    }
    map
}

fn strip_html(raw: &str) -> String {
    let br_re = Regex::new(r"(?i)<br\s*/?>|</p>|</div>|</li>|</h[1-6]>|</tr>|</blockquote>").unwrap();
    let li_re = Regex::new(r"(?i)<li[^>]*>").unwrap();
    let tag_re = Regex::new(r"<[^>]*>").unwrap();
    let multi_nl = Regex::new(r"\n{3,}").unwrap();

    let with_nl = br_re.replace_all(raw, "\n");
    let with_li = li_re.replace_all(&with_nl, "\n• ");
    let stripped = tag_re.replace_all(&with_li, "");
    let decoded = stripped
        .replace("&nbsp;", " ")
        .replace("&amp;", "&")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&#39;", "'");

    let lines: Vec<String> = decoded
        .lines()
        .map(|l| l.split_whitespace().collect::<Vec<_>>().join(" "))
        .collect();
    let joined = lines.join("\n").trim().to_string();
    multi_nl.replace_all(&joined, "\n\n").to_string()
}

fn fmt_time(iso: &str) -> String {
    if iso.is_empty() {
        return String::new();
    }
    if let Ok(dt) = DateTime::parse_from_rfc3339(iso) {
        return dt.with_timezone(&Local).format("%H:%M").to_string();
    }
    iso.get(11..16).unwrap_or("").to_string()
}

fn url_encode_id(id: &str) -> String {
    id.replace(':', "%3A").replace('@', "%40")
}

fn save_cache(val: &Value) {
    let p = cache_path();
    if let Some(parent) = p.parent() {
        let _ = fs::create_dir_all(parent);
    }
    if let Ok(s) = serde_json::to_string_pretty(val) {
        let _ = fs::write(p, s);
    }
}

fn fetch_chatsvc_status(skype_token: &str, graph_token: Option<&str>) -> Result<Value, String> {
    let agent = ureq::AgentBuilder::new()
        .timeout(Duration::from_secs(6))
        .build();
    let url = "https://teams.microsoft.com/api/chatsvc/amer/v1/users/ME/conversations?view=msnp24Equivalent&pageSize=25";
    let resp = agent
        .get(url)
        .set("Authentication", &format!("skypetoken={skype_token}"))
        .call()
        .map_err(|e| e.to_string())?;
    let body: Value = resp.into_json().map_err(|e| e.to_string())?;

    let mut titles = load_title_cache();
    let needs_title_fetch = body
        .get("conversations")
        .and_then(|v| v.as_array())
        .map(|convs| {
            convs.iter().any(|c| {
                let id = c.get("id").and_then(|v| v.as_str()).unwrap_or("");
                let topic = c
                    .get("threadProperties")
                    .and_then(|t| t.get("topic"))
                    .and_then(|v| v.as_str())
                    .unwrap_or("")
                    .trim();
                !id.is_empty() && !id.starts_with("48:") && topic.is_empty() && !titles.contains_key(id)
            })
        })
        .unwrap_or(false);
    if needs_title_fetch {
        if let Some(gt) = graph_token {
            enrich_titles_from_graph(gt, &mut titles);
        }
    }

    let mut chats = Vec::new();
    let mut unread_total: i64 = 0;

    if let Some(convs) = body.get("conversations").and_then(|v| v.as_array()) {
        for c in convs {
            let id = c.get("id").and_then(|v| v.as_str()).unwrap_or("");
            if id.is_empty() || id.starts_with("48:") {
                continue;
            }
            let tp = c.get("threadProperties").and_then(|v| v.as_object());
            let topic = tp
                .and_then(|t| t.get("topic"))
                .and_then(|v| v.as_str())
                .unwrap_or("")
                .trim()
                .to_string();
            let thread_type = tp
                .and_then(|t| t.get("threadType"))
                .and_then(|v| v.as_str())
                .unwrap_or("chat");
            let lm = c.get("lastMessage").and_then(|v| v.as_object());
            let last_sender = lm
                .and_then(|m| m.get("imdisplayname"))
                .and_then(|v| v.as_str())
                .unwrap_or("")
                .to_string();
            let raw_content = lm
                .and_then(|m| m.get("content"))
                .and_then(|v| v.as_str())
                .unwrap_or("");
            let preview = strip_html(raw_content);
            let time_iso = lm
                .and_then(|m| m.get("composetime"))
                .and_then(|v| v.as_str())
                .unwrap_or("");

            let title = if !topic.is_empty() {
                topic
            } else if let Some(cached_title) = titles.get(id) {
                cached_title.clone()
            } else if !last_sender.is_empty() && !last_sender.eq_ignore_ascii_case("Alvin George") {
                last_sender.clone()
            } else {
                "Direct Chat".to_string()
            };

            let props = c.get("properties").and_then(|v| v.as_object());
            let consumption = props
                .and_then(|p| p.get("consumptionhorizon"))
                .and_then(|v| v.as_str())
                .unwrap_or("");
            let last_id = lm
                .and_then(|m| m.get("id"))
                .and_then(|v| v.as_str())
                .unwrap_or("0")
                .parse::<u64>()
                .unwrap_or(0);
            let read_id = consumption
                .split(';')
                .next()
                .unwrap_or("0")
                .parse::<u64>()
                .unwrap_or(0);
            let is_unread = last_id > 0 && read_id > 0 && last_id > read_id;
            if is_unread {
                unread_total += 1;
            }

            chats.push(json!({
                "id": id,
                "title": title,
                "chatType": thread_type,
                "lastSender": last_sender,
                "lastPreview": preview,
                "lastTime": fmt_time(time_iso),
                "unread": is_unread,
                "isGroup": thread_type != "chat"
            }));
        }
    }

    let out = json!({
        "ok": true,
        "status": "ready",
        "source": "chatsvc",
        "needsRefresh": false,
        "unreadCount": unread_total,
        "chats": chats,
        "lastSync": Local::now().format("%H:%M").to_string()
    });
    save_cache(&out);
    Ok(out)
}

fn fetch_graph_chats(graph_token: &str) -> Result<Value, String> {
    let agent = ureq::AgentBuilder::new()
        .timeout(Duration::from_secs(6))
        .build();
    let url = "https://graph.microsoft.com/v1.0/me/chats?$top=25&$expand=members";
    let resp = agent
        .get(url)
        .set("Authorization", &format!("Bearer {graph_token}"))
        .call()
        .map_err(|e| e.to_string())?;
    let body: Value = resp.into_json().map_err(|e| e.to_string())?;

    let mut chats = Vec::new();
    if let Some(items) = body.get("value").and_then(|v| v.as_array()) {
        for c in items {
            let id = c.get("id").and_then(|v| v.as_str()).unwrap_or("");
            if id.is_empty() {
                continue;
            }
            let topic = c
                .get("topic")
                .and_then(|v| v.as_str())
                .unwrap_or("")
                .trim()
                .to_string();
            let chat_type = c
                .get("chatType")
                .and_then(|v| v.as_str())
                .unwrap_or("oneOnOne");
            let member_names: Vec<String> = c
                .get("members")
                .and_then(|v| v.as_array())
                .map(|arr| {
                    let all: Vec<String> = arr
                        .iter()
                        .filter_map(|m| m.get("displayName").and_then(|v| v.as_str()))
                        .map(|s| s.to_string())
                        .collect();
                    if all.len() > 1 {
                        let filtered: Vec<String> = all
                            .iter()
                            .filter(|n| !n.eq_ignore_ascii_case("Alvin George"))
                            .cloned()
                            .collect();
                        if !filtered.is_empty() {
                            return filtered;
                        }
                    }
                    all
                })
                .unwrap_or_default();

            let title = if !topic.is_empty() {
                topic
            } else if !member_names.is_empty() {
                member_names.join(", ")
            } else {
                "Teams Chat".to_string()
            };
            let updated = c
                .get("lastUpdatedDateTime")
                .and_then(|v| v.as_str())
                .unwrap_or("");

            chats.push(json!({
                "id": id,
                "title": title,
                "chatType": chat_type,
                "lastSender": "",
                "lastPreview": "Renew session for message previews",
                "lastTime": fmt_time(updated),
                "unread": false,
                "isGroup": chat_type != "oneOnOne"
            }));
        }
    }

    let out = json!({
        "ok": true,
        "status": "graph_only",
        "source": "graph",
        "needsRefresh": true,
        "unreadCount": 0,
        "chats": chats,
        "lastSync": Local::now().format("%H:%M").to_string()
    });
    save_cache(&out);
    Ok(out)
}

fn cmd_status() -> Value {
    let tokens = load_tokens();
    let graph_tok = tokens.get("MS_GRAPH_TOKEN").map(|s| s.as_str());
    if let Some(skype) = tokens.get("TEAMS_WEB_TOKEN") {
        if let Ok(res) = fetch_chatsvc_status(skype, graph_tok) {
            return res;
        }
    }
    if let Some(graph) = tokens.get("MS_GRAPH_TOKEN") {
        if let Ok(res) = fetch_graph_chats(graph) {
            return res;
        }
    }
    if tokens.is_empty() {
        return json!({
            "ok": false,
            "status": "unauthenticated",
            "needsRefresh": true,
            "unreadCount": 0,
            "chats": [],
            "error": "No tokens found in ~/.config/lazyteams/tokens.env"
        });
    }
    json!({
        "ok": false,
        "status": "expired",
        "needsRefresh": true,
        "unreadCount": 0,
        "chats": [],
        "error": "Teams session expired — click Renew Session"
    })
}

fn cmd_messages(chat_id: &str) -> Value {
    let tokens = load_tokens();
    let Some(skype) = tokens.get("TEAMS_WEB_TOKEN") else {
        return json!({
            "ok": false,
            "needsRefresh": true,
            "messages": [],
            "error": "TEAMS_WEB_TOKEN missing or expired"
        });
    };

    let agent = ureq::AgentBuilder::new()
        .timeout(Duration::from_secs(6))
        .build();
    let encoded = url_encode_id(chat_id);
    let url = format!(
        "https://teams.microsoft.com/api/chatsvc/amer/v1/users/ME/conversations/{encoded}/messages?startTime=0&pageSize=25&view=msnp24Equivalent"
    );
    let resp = match agent
        .get(&url)
        .set("Authentication", &format!("skypetoken={skype}"))
        .call()
    {
        Ok(r) => r,
        Err(e) => {
            return json!({
                "ok": false,
                "needsRefresh": e.to_string().contains("401"),
                "messages": [],
                "error": e.to_string()
            });
        }
    };
    let body: Value = match resp.into_json() {
        Ok(v) => v,
        Err(e) => {
            return json!({ "ok": false, "messages": [], "error": e.to_string() });
        }
    };

    let mut msgs = Vec::new();
    if let Some(arr) = body.get("messages").and_then(|v| v.as_array()) {
        for m in arr.iter().rev() {
            let mtype = m.get("messagetype").and_then(|v| v.as_str()).unwrap_or("");
            if !mtype.starts_with("RichText") && mtype != "Text" {
                continue;
            }
            let content = strip_html(m.get("content").and_then(|v| v.as_str()).unwrap_or(""));
            if content.is_empty() {
                continue;
            }
            let sender = m
                .get("imdisplayname")
                .and_then(|v| v.as_str())
                .unwrap_or("Unknown");
            let time_iso = m.get("composetime").and_then(|v| v.as_str()).unwrap_or("");
            let id = m.get("id").and_then(|v| v.as_str()).unwrap_or("");

            msgs.push(json!({
                "id": id,
                "sender": sender,
                "content": content,
                "time": fmt_time(time_iso)
            }));
        }
    }

    json!({
        "ok": true,
        "messages": msgs
    })
}

fn cmd_send(chat_id: &str, text: &str) -> Value {
    let tokens = load_tokens();
    let Some(skype) = tokens.get("TEAMS_WEB_TOKEN") else {
        return json!({ "ok": false, "error": "TEAMS_WEB_TOKEN missing or expired" });
    };
    let agent = ureq::AgentBuilder::new()
        .timeout(Duration::from_secs(6))
        .build();
    let encoded = url_encode_id(chat_id);
    let url = format!(
        "https://teams.microsoft.com/api/chatsvc/amer/v1/users/ME/conversations/{encoded}/messages"
    );
    let html_content = text.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;").replace('\n', "<br/>");
    let payload = json!({
        "content": html_content,
        "messagetype": "RichText/Html",
        "contenttype": "text"
    });
    match agent
        .post(&url)
        .set("Authentication", &format!("skypetoken={skype}"))
        .send_json(payload)
    {
        Ok(_) => json!({ "ok": true }),
        Err(e) => json!({ "ok": false, "error": e.to_string() }),
    }
}

fn cmd_refresh(show: bool) -> Value {
    let script = PathBuf::from(home_dir())
        .join("Desktop/personal/custom_quickshell/scripts/teams_auth.mjs");
    let mut cmd = Command::new("node");
    cmd.arg(&script);
    if show {
        cmd.arg("--show");
    } else {
        cmd.arg("--headless");
    }
    match cmd.output() {
        Ok(out) => {
            let stdout = String::from_utf8_lossy(&out.stdout).trim().to_string();
            if let Ok(parsed) = serde_json::from_str::<Value>(&stdout) {
                if parsed.get("ok").and_then(|v| v.as_bool()) == Some(true) {
                    return cmd_status();
                }
                return parsed;
            }
            let err = String::from_utf8_lossy(&out.stderr).trim().to_string();
            json!({
                "ok": false,
                "status": "auth_failed",
                "error": if err.is_empty() { "Auth refresh failed".to_string() } else { err }
            })
        }
        Err(e) => json!({ "ok": false, "status": "auth_failed", "error": e.to_string() }),
    }
}

pub fn run(args: &[String]) {
    let sub = args.first().map(|s| s.as_str()).unwrap_or("status");
    let out = match sub {
        "status" => cmd_status(),
        "messages" => {
            let cid = args.get(1).map(|s| s.as_str()).unwrap_or("");
            if cid.is_empty() {
                json!({ "ok": false, "messages": [], "error": "missing chat_id" })
            } else {
                cmd_messages(cid)
            }
        }
        "send" => {
            let cid = args.get(1).map(|s| s.as_str()).unwrap_or("");
            let text = args.get(2..).map(|s| s.join(" ")).unwrap_or_default();
            if cid.is_empty() || text.trim().is_empty() {
                json!({ "ok": false, "error": "missing chat_id or text" })
            } else {
                cmd_send(cid, text.trim())
            }
        }
        "refresh" => cmd_refresh(false),
        "auth" => cmd_refresh(true),
        _ => cmd_status(),
    };
    println!("{}", out);
}
